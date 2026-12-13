/**
 * Ask User Question Extension
 *
 * Registers `ask_user_question`: a structured questionnaire dialog. Modeled on
 * the permission-gate extension's style (single file, bottom-anchored inline
 * overlay, pi keybindings, ctrl+] hide, mouse-wheel scroll), with the rpiv
 * feature set minus i18n, events, the RPC reconciler, and the config file.
 *
 * Features:
 * - 1-4 questions, tabbed, with a Submit/review tab (multi-question only)
 * - Single- and multi-select questions (space/enter toggles, `Next` commits)
 * - Optional per-option `preview` panes (side-by-side when wide, stacked when not)
 * - Appended `Type something.` row with a multiline draft; Ctrl+U clear,
 *   Ctrl+G external editor, Shift+Enter newline
 * - Per-question notes (`n`) and a global note (`n` on Submit)
 * - Sticky heading/footer, scrolling body, overflow indicator, adaptive hints
 * - Rich result envelope and validation error codes
 * - Removed from the model's tool list in non-interactive runs
 *
 * Chrome uses nerd-font icons (no emoji).
 */

import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { SettingsManager } from "@earendil-works/pi-coding-agent";
import {
	Editor,
	type EditorTheme,
	isKeyRelease,
	isKeyRepeat,
	Key,
	matchesKey,
	truncateToWidth,
	visibleWidth,
	wrapTextWithAnsi,
	type OverlayHandle,
	type TUI,
	type TuiMouseEvent,
} from "@earendil-works/pi-tui";
import { Type } from "typebox";

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

const TOOL_NAME = "ask_user_question";
const MAX_QUESTIONS = 4;
const MIN_OPTIONS = 2;
const MAX_OPTIONS = 4;
const MAX_HEADER = 16;
const MAX_LABEL = 60;
const CUSTOM_LABEL = "Type something.";
const NEXT_LABEL = "Next";
const RESERVED_LABELS = ["Other", CUSTOM_LABEL, NEXT_LABEL];
const COLLAPSE_KEY = "ctrl+]";
/** Body lines shown at once (sticky header/footer live outside this window). */
const VIEWPORT_LINES = 12;
/** Minimum width for a side-by-side option/preview layout. */
const PREVIEW_SIDE_BY_SIDE_MIN = 100;

/** Nerd-font icons (Font Awesome ranges) — no emoji. */
const ICON = {
	question: "\uf059",
	warning: "\uf071",
	check: "\uf00c",
	square: "\uf096",
	checkSquare: "\uf046",
	pencil: "\uf040",
	note: "\uf249",
	next: "\uf054",
} as const;

// ---------------------------------------------------------------------------
// Schema and types
// ---------------------------------------------------------------------------

const OptionSchema = Type.Object({
	label: Type.String({
		maxLength: MAX_LABEL,
		description: "MAX 60 CHARACTERS. Short display label the user will select (1-5 words).",
	}),
	description: Type.Optional(
		Type.String({ description: "One-line explanation of what the choice means or costs." }),
	),
	preview: Type.Optional(
		Type.String({
			description:
				"Optional preview content (mockup, code, diagram, config) shown beside the option. Single-select questions only.",
		}),
	),
});

const QuestionSchema = Type.Object({
	question: Type.String({
		description: 'The complete question to ask, ending with "?". Example: "Which library should we use?"',
	}),
	header: Type.Optional(
		Type.String({ maxLength: MAX_HEADER, description: "MAX 16 CHARACTERS. Short tab/chip label, e.g. \"Library\"." }),
	),
	options: Type.Array(OptionSchema, {
		minItems: MIN_OPTIONS,
		maxItems: MAX_OPTIONS,
		description:
			'2-4 mutually exclusive choices. Do NOT author "Other", "Type something." or "Next" — those rows are appended automatically.',
	}),
	multiSelect: Type.Optional(
		Type.Boolean({ default: false, description: "Allow selecting multiple options instead of one." }),
	),
});

const QuestionParams = Type.Object({
	questions: Type.Array(QuestionSchema, {
		minItems: 1,
		maxItems: MAX_QUESTIONS,
		description: "Questions to ask (1-4). They arrive in one tabbed dialog.",
	}),
});

type OptionData = { label: string; description?: string; preview?: string };
type QuestionData = { question: string; header?: string; options: OptionData[]; multiSelect?: boolean };
type AnswerData = {
	questionIndex: number;
	question: string;
	kind: "option" | "custom" | "multi";
	answer: string | null;
	selected?: string[];
	notes?: string;
	preview?: string;
};
type QuestionnaireResult = {
	answers: AnswerData[];
	cancelled: boolean;
	globalNote?: string;
	error?: string;
};

// ---------------------------------------------------------------------------
// Validation and result envelope
// ---------------------------------------------------------------------------

/** Returns an error code, or undefined when the input is valid. */
function validate(input: QuestionData[]): string | undefined {
	if (input.length === 0) return "no_questions";
	if (input.length > MAX_QUESTIONS) return "too_many_questions";
	const seenQuestions = new Set<string>();
	for (const q of input) {
		if (seenQuestions.has(q.question)) return "duplicate_question";
		seenQuestions.add(q.question);
		if (!q.options || q.options.length < MIN_OPTIONS) return "empty_options";
		const seenLabels = new Set<string>();
		for (const o of q.options) {
			if (RESERVED_LABELS.includes(o.label)) return "reserved_label";
			if (seenLabels.has(o.label)) return "duplicate_option_label";
			seenLabels.add(o.label);
		}
	}
	return undefined;
}

function errorResult(error: string): QuestionnaireResult {
	return { answers: [], cancelled: true, error };
}

/** Prose the model reads: answers with previews/notes, or the canonical decline. */
function envelope(result: QuestionnaireResult): string {
	if (result.cancelled) return "User declined to answer questions";
	const parts: string[] = [];
	for (const a of result.answers) {
		if (a.kind === "multi") {
			if (a.selected && a.selected.length > 0) parts.push(`"${a.question}"="${a.selected.join(", ")}"`);
		} else if (a.answer) {
			parts.push(`"${a.question}"="${a.answer}"`);
		}
		if (a.preview) parts.push(`selected preview: ${a.preview}`);
		if (a.notes) parts.push(`user notes: ${a.notes}`);
	}
	if (result.globalNote) parts.push(`global note: ${result.globalNote}`);
	if (parts.length === 0) return "User declined to answer questions";
	return `User has answered your questions: ${parts.join(". ")}. You can now continue with the user's answers in mind.`;
}

// ---------------------------------------------------------------------------
// External editor (Ctrl+G)
// ---------------------------------------------------------------------------

function runExternalEditor(command: string, file: string): Promise<void> {
	const [editor, ...args] = command.split(" ");
	if (!editor) return Promise.reject(new Error("External editor command is empty"));
	return new Promise((resolve, reject) => {
		const child = spawn(editor, [...args, file], { stdio: "inherit", shell: process.platform === "win32" });
		child.once("error", reject);
		child.once("close", (code, signal) => {
			if (code === 0) resolve();
			else reject(new Error(`External editor exited with ${signal ? `signal ${signal}` : `exit code ${code ?? "unknown"}`}`));
		});
	});
}

async function editWithExternalEditor(tui: TUI, command: string, value: string): Promise<string | undefined> {
	const dir = mkdtempSync(join(tmpdir(), "pi-ask-user-"));
	const file = join(dir, "answer.md");
	let stopped = false;
	try {
		writeFileSync(file, value, "utf8");
		tui.stop();
		stopped = true;
		process.stdout.write(`Launching external editor: ${command}\nPi will resume when the editor exits.\n`);
		await runExternalEditor(command, file);
		return readFileSync(file, "utf8").replace(/\r?\n$/, "");
	} finally {
		try {
			rmSync(dir, { recursive: true, force: true });
		} catch {
			// best effort
		}
		if (stopped) {
			tui.start();
			tui.requestRender(true);
		}
	}
}

// ---------------------------------------------------------------------------
// Dialog
// ---------------------------------------------------------------------------

type Row = { kind: "option" | "custom" | "next"; index: number };
type QState = { selected: number; multi: Set<number>; custom: string; note: string };

function padLine(text: string, width: number): string {
	return truncateToWidth(text, width, "…", true);
}

/** Merge two rendered columns into full-width lines. */
function mergeColumns(left: string[], right: string[], leftWidth: number, gap: number): string[] {
	const out: string[] = [];
	const height = Math.max(left.length, right.length);
	for (let i = 0; i < height; i++) {
		out.push(padLine(left[i] ?? "", leftWidth) + " ".repeat(gap) + (right[i] ?? ""));
	}
	return out;
}

function promptQuestionnaire(
	ctx: ExtensionContext,
	questions: QuestionData[],
): Promise<QuestionnaireResult | undefined> {
	const handleRef: { current?: OverlayHandle } = {};
	let toggle: (() => void) | undefined;

	const removeListener =
		typeof ctx.ui.onTerminalInput === "function"
			? ctx.ui.onTerminalInput((data) => {
					const handle = handleRef.current;
					if (!handle) return undefined;
					if (!handle.isHidden() && !handle.isFocused()) return undefined;
					if (!matchesKey(data, COLLAPSE_KEY)) return undefined;
					if (isKeyRelease(data) || isKeyRepeat(data)) return { consume: true };
					toggle?.();
					return { consume: true };
				})
			: undefined;

	return ctx.ui
		.custom<QuestionnaireResult | undefined>(
			(tui, theme, keybindings, done) => {
				const n = questions.length;
				const hasSubmit = n > 1;
				const submitTab = n;
				const totalTabs = hasSubmit ? n + 1 : n;

				let tab = 0;
				let submitSelected = 0;
				let collapsed = false;
				let scrollTop = 0;
				let globalNote = "";
				let mode: "select" | "edit" = "select";
				let editKind: "custom" | "note" | "globalNote" = "custom";
				let editQ = 0;
				let cached: string[] | undefined;
				let bodyHeight = 0;

				const states: QState[] = questions.map(() => ({
					selected: 0,
					multi: new Set<number>(),
					custom: "",
					note: "",
				}));
				const answers: Array<AnswerData | undefined> = questions.map(() => undefined);

				const editorTheme: EditorTheme = {
					borderColor: (s) => theme.fg("accent", s),
					selectList: {
						selectedPrefix: (t) => theme.fg("accent", t),
						selectedText: (t) => theme.fg("accent", t),
						description: (t) => theme.fg("muted", t),
						scrollInfo: (t) => theme.fg("dim", t),
						noMatch: (t) => theme.fg("warning", t),
					},
				};
				const editor = new Editor(tui, editorTheme);

				const refresh = () => {
					cached = undefined;
					tui.requestRender();
				};

				const setCollapsed = (next: boolean) => {
					collapsed = next;
					if (removeListener) handleRef.current?.setHidden(next);
					ctx.ui.setStatus(
						"ask-user-question",
						next ? `${ICON.question} question pending — ${COLLAPSE_KEY} to show` : undefined,
					);
					refresh();
				};
				toggle = () => setCollapsed(!collapsed);

				const rowsFor = (qi: number): Row[] => {
					const q = questions[qi]!;
					const rows: Row[] = q.options.map((_, i) => ({ kind: "option", index: i }));
					rows.push({ kind: "custom", index: -1 });
					if (q.multiSelect) rows.push({ kind: "next", index: -1 });
					return rows;
				};

				const openEditor = (kind: "custom" | "note" | "globalNote", qi: number, prefill: string) => {
					editKind = kind;
					editQ = qi;
					mode = "edit";
					editor.focused = true;
					editor.setText(prefill);
					refresh();
				};

				const closeEditor = () => {
					if (editKind === "custom") states[editQ]!.custom = editor.getText();
					else if (editKind === "note") states[editQ]!.note = editor.getText();
					else globalNote = editor.getText();
					mode = "select";
					editor.focused = false;
					refresh();
				};

				editor.onSubmit = (text) => {
					if (editKind === "custom") {
						const value = text.trim();
						if (!value) {
							closeEditor();
							return;
						}
						states[editQ]!.custom = value;
						mode = "select";
						editor.focused = false;
						commit(editQ, { kind: "custom", answer: value });
					} else {
						if (editKind === "note") states[editQ]!.note = text;
						else globalNote = text;
						mode = "select";
						editor.focused = false;
						refresh();
					}
				};

				const finish = () => {
					const collected: AnswerData[] = [];
					for (let i = 0; i < questions.length; i++) {
						const a = answers[i];
						if (!a) continue;
						const note = a.notes ?? (states[i]!.note.trim() || undefined);
						collected.push({ ...a, notes: note });
					}
					done({ answers: collected, cancelled: false, globalNote: globalNote.trim() || undefined });
				};

				const cancel = () =>
					done({ answers: [], cancelled: true, globalNote: globalNote.trim() || undefined });

				const commit = (qi: number, answer: Partial<AnswerData> & { kind: AnswerData["kind"] }) => {
					const note = states[qi]!.note.trim() || undefined;
					answers[qi] = {
						questionIndex: qi,
						question: questions[qi]!.question,
						kind: answer.kind,
						answer: answer.answer ?? null,
						selected: answer.selected,
						preview: answer.preview,
						notes: note,
					};
					if (n === 1) {
						finish();
						return;
					}
					tab = qi + 1 < n ? qi + 1 : submitTab;
					scrollTop = 0;
					submitSelected = 0;
					refresh();
				};

				const toggleMulti = (qi: number, optionIndex: number) => {
					const set = states[qi]!.multi;
					if (set.has(optionIndex)) set.delete(optionIndex);
					else set.add(optionIndex);
					refresh();
				};

				const confirmMulti = (qi: number) => {
					const q = questions[qi]!;
					const selected = [...states[qi]!.multi].sort((a, b) => a - b).map((i) => q.options[i]!.label);
					commit(qi, { kind: "multi", answer: null, selected });
				};

				const activateRow = (qi: number, row: Row | undefined) => {
					if (!row) return;
					const q = questions[qi]!;
					if (row.kind === "custom") openEditor("custom", qi, states[qi]!.custom);
					else if (row.kind === "next") confirmMulti(qi);
					else if (q.multiSelect) toggleMulti(qi, row.index);
					else {
						const opt = q.options[row.index]!;
						commit(qi, { kind: "option", answer: opt.label, preview: opt.preview });
					}
				};

				// ---- input ---------------------------------------------------
				const handleInput = (data: string) => {
					if (matchesKey(data, COLLAPSE_KEY)) {
						setCollapsed(!collapsed);
						return;
					}
					if (mode === "edit") {
						if (matchesKey(data, Key.escape)) {
							closeEditor();
							return;
						}
						if (matchesKey(data, "ctrl+u")) {
							editor.setText("");
							refresh();
							return;
						}
						if (keybindings.matches(data, "app.editor.external" as Parameters<typeof keybindings.matches>[1])) {
							void openExternalEditor();
							return;
						}
						editor.handleInput(data);
						refresh();
						return;
					}

					if (keybindings.matches(data, "tui.select.cancel")) {
						cancel();
						return;
					}
					if (hasSubmit && (matchesKey(data, Key.tab) || matchesKey(data, "shift+tab") || matchesKey(data, Key.right) || matchesKey(data, Key.left))) {
						const delta = matchesKey(data, "shift+tab") || matchesKey(data, Key.left) ? -1 : 1;
						tab = (tab + delta + totalTabs) % totalTabs;
						submitSelected = 0;
						scrollTop = 0;
						refresh();
						return;
					}

					const onSubmitTab = tab === submitTab;
					if (onSubmitTab) {
						if (keybindings.matches(data, "tui.select.up") || keybindings.matches(data, "tui.select.down")) {
							submitSelected = submitSelected === 0 ? 1 : 0;
							refresh();
							return;
						}
						if (matchesKey(data, "n")) {
							openEditor("globalNote", 0, globalNote);
							return;
						}
						if (keybindings.matches(data, "tui.select.confirm")) {
							if (submitSelected === 0) finish();
							else cancel();
							return;
						}
						return;
					}

					const q = questions[tab]!;
					const rows = rowsFor(tab);
					const st = states[tab]!;
					if (keybindings.matches(data, "tui.select.up")) {
						st.selected = (st.selected - 1 + rows.length) % rows.length;
						refresh();
						return;
					}
					if (keybindings.matches(data, "tui.select.down")) {
						st.selected = (st.selected + 1) % rows.length;
						refresh();
						return;
					}
					if (keybindings.matches(data, "tui.select.pageUp")) {
						scrollTop = Math.max(0, scrollTop - VIEWPORT_LINES);
						refresh();
						return;
					}
					if (keybindings.matches(data, "tui.select.pageDown")) {
						scrollTop += VIEWPORT_LINES;
						refresh();
						return;
					}
					if (matchesKey(data, Key.home)) {
						scrollTop = 0;
						refresh();
						return;
					}
					if (matchesKey(data, Key.end)) {
						scrollTop = Number.MAX_SAFE_INTEGER;
						refresh();
						return;
					}
					if (matchesKey(data, "n")) {
						openEditor("note", tab, st.note);
						return;
					}
					if (matchesKey(data, "space") && q.multiSelect) {
						const row = rows[st.selected];
						if (row?.kind === "option") toggleMulti(tab, row.index);
						return;
					}
					if (keybindings.matches(data, "tui.select.confirm")) {
						activateRow(tab, rows[st.selected]);
						return;
					}
					for (let i = 0; i < rows.length && i < 9; i++) {
						if (matchesKey(data, String(i + 1) as Parameters<typeof matchesKey>[1])) {
							st.selected = i;
							activateRow(tab, rows[i]);
							return;
						}
					}
				};

				const openExternalEditor = async () => {
					try {
						const command = SettingsManager.create(ctx.cwd, undefined, {
							projectTrusted: ctx.isProjectTrusted(),
						}).getExternalEditorCommand();
						if (!command) throw new Error("No external editor command is configured");
						const value = await editWithExternalEditor(tui, command, editor.getText());
						if (value !== undefined) {
							editor.setText(value);
							refresh();
						}
					} catch (error) {
						ctx.ui.notify(`External editor failed: ${error instanceof Error ? error.message : String(error)}`, "error");
					}
				};

				const handleMouse = (event: TuiMouseEvent): { handled: boolean } | undefined => {
					if (event.type !== "wheel") return undefined;
					const delta = event.wheelDelta ?? 0;
					const maxTop = Math.max(0, bodyHeight - VIEWPORT_LINES);
					if (maxTop > 0 && delta !== 0) {
						scrollTop = Math.min(maxTop, Math.max(0, scrollTop + delta));
						refresh();
					}
					return { handled: true };
				};

				// ---- rendering -----------------------------------------------
				const renderRows = (qi: number, rows: Row[], width: number): string[] => {
					const q = questions[qi]!;
					const st = states[qi]!;
					const out: string[] = [];
					rows.forEach((row, i) => {
						if (row.kind === "next") out.push("");
						const selected = i === st.selected;
						const cursor = selected ? theme.fg("accent", "> ") : "  ";
						let label: string;
						if (row.kind === "option") {
							const opt = q.options[row.index]!;
							const box = q.multiSelect ? `${st.multi.has(row.index) ? ICON.checkSquare : ICON.square} ` : "";
							label = `${box}${row.index + 1}. ${opt.label}`;
						} else if (row.kind === "custom") {
							const draft = st.custom ? `: ${st.custom}` : "";
							label = `${ICON.pencil} ${CUSTOM_LABEL}${draft}`;
						} else {
							label = `${ICON.next} ${NEXT_LABEL}`;
						}
						out.push(padLine(selected ? theme.fg("accent", cursor + label) : theme.fg("text", cursor + label), width));
						const desc = row.kind === "option" ? q.options[row.index]!.description : undefined;
						if (desc) {
							for (const dl of wrapTextWithAnsi(desc, Math.max(1, width - 4))) {
								out.push(padLine(theme.fg("muted", `    ${dl}`), width));
							}
						}
					});
					return out;
				};

				const renderPreview = (preview: string, width: number): string[] => {
					// No borders — the preview is plain monospace content.
					const out: string[] = [];
					for (const raw of preview.split("\n")) {
						const wrapped = raw.length > 0 ? wrapTextWithAnsi(raw, Math.max(1, width)) : [""];
						for (const l of wrapped) out.push(padLine(l, width));
					}
					return out;
				};

				const renderQuestionBody = (qi: number, width: number): string[] => {
					const q = questions[qi]!;
					const rows = rowsFor(qi);
					const focused = rows[states[qi]!.selected];
					const preview = focused?.kind === "option" ? q.options[focused.index]!.preview : undefined;
					const sideBySide = q.multiSelect !== true && q.options.some((o) => o.preview) && width >= PREVIEW_SIDE_BY_SIDE_MIN;
					if (sideBySide) {
						const leftWidth = Math.max(24, Math.floor(width * 0.42));
						const rightWidth = Math.max(16, width - leftWidth - 1);
						return mergeColumns(renderRows(qi, rows, leftWidth), renderPreview(preview ?? "", rightWidth), leftWidth, 1);
					}
					const out = renderRows(qi, rows, width);
					if (preview) {
						out.push("");
						out.push(...renderPreview(preview, width));
					}
					return out;
				};

				const renderSubmitBody = (width: number): string[] => {
					const out: string[] = [];
					for (let i = 0; i < questions.length; i++) {
						const q = questions[i]!;
						const a = answers[i];
						const mark = a ? theme.fg("success", ICON.check) : theme.fg("error", ICON.square);
						const value = a ? (a.kind === "multi" ? (a.selected ?? []).join(", ") : a.answer ?? "") : theme.fg("dim", "unanswered");
						out.push(padLine(`${mark} ${q.header || `Q${i + 1}`}: ${value}`, width));
						const note = a?.notes;
						if (note) out.push(padLine(theme.fg("muted", `    ${ICON.note} ${note}`), width));
					}
					if (globalNote.trim()) out.push(padLine(theme.fg("muted", `${ICON.note} global: ${globalNote.trim()}`), width));
					out.push("");
					out.push(padLine(submitSelected === 0 ? theme.fg("accent", "> Submit answers") : theme.fg("text", "  Submit answers"), width));
					out.push(padLine(submitSelected === 1 ? theme.fg("accent", "> Cancel") : theme.fg("text", "  Cancel"), width));
					return out;
				};

				const render = (width: number): string[] => {
					if (cached) return cached;
					const w = Math.max(16, width);
					const border = (s: string) => theme.fg("border", s);
					const lines: string[] = [];

					if (collapsed) {
						lines.push(border("─".repeat(w)));
						lines.push(padLine(theme.fg("dim", `question hidden — ${COLLAPSE_KEY} to show`), w));
						cached = lines;
						return lines;
					}

					// Sticky header: tabs + current question (or Submit title).
					if (hasSubmit) {
						const tabs = questions.map((q, i) => {
							const label = `${answers[i] ? ICON.check : String(i + 1)} ${q.header || `Q${i + 1}`}`;
							return i === tab ? theme.fg("accent", `[${label}]`) : theme.fg("dim", ` ${label} `);
						});
						tabs.push(tab === submitTab ? theme.fg("accent", "[Submit]") : theme.fg("dim", " Submit "));
						lines.push(padLine(tabs.join(" "), w));
					}
					lines.push(border("─".repeat(w)));
					if (tab === submitTab) {
						lines.push(padLine(theme.fg("warning", `${ICON.check} Review your answers`), w));
					} else {
						const q = questions[tab]!;
						const chip = q.header ? `${q.header}: ` : "";
						for (const l of wrapTextWithAnsi(chip + q.question, w)) {
							lines.push(padLine(theme.fg("warning", l), w));
						}
						const note = states[tab]!.note.trim();
						if (note) lines.push(padLine(theme.fg("muted", `${ICON.note} note: ${note}`), w));
					}
					lines.push("");

					// Inline editor (custom answer / note / global note). Editor lines are
					// pushed verbatim so the hardware-cursor CURSOR_MARKER survives.
					if (mode === "edit") {
						const label =
							editKind === "custom"
								? `${ICON.pencil} ${CUSTOM_LABEL}`
								: editKind === "note"
									? `${ICON.note} Note`
									: `${ICON.note} Global note`;
						lines.push(padLine(theme.fg("muted", label), w));
						for (const l of editor.render(w)) lines.push(l);
						let hints = `${keybindings.getKeys("tui.input.newLine").join("/")} newline   esc close`;
						if (editKind === "custom") hints += "   ctrl+u clear   ctrl+g editor";
						lines.push(padLine(theme.fg("dim", hints), w));
						cached = lines;
						return lines;
					}

					// Scrolling body.
					const body = tab === submitTab ? renderSubmitBody(w) : renderQuestionBody(tab, w);
					bodyHeight = body.length;
					const maxTop = Math.max(0, body.length - VIEWPORT_LINES);
					const st = tab === submitTab ? { selected: 0 } : states[tab]!;
					if (tab !== submitTab) {
						// Keep the focused row visible.
						const rows = rowsFor(tab);
						const ranges: Array<[number, number]> = [];
						let idx = 0;
						rows.forEach((row) => {
							const start = idx;
							if (row.kind === "next") idx += 1;
							if (row.kind === "next") idx += 1;
							idx += 1;
							const desc = row.kind === "option" ? questions[tab]!.options[row.index]!.description : undefined;
							if (desc) idx += wrapTextWithAnsi(desc, Math.max(1, w - 4)).length;
							ranges.push([start, idx]);
						});
						const range = ranges[(st as QState).selected];
						if (range) {
							if (range[0] < scrollTop) scrollTop = range[0];
							if (range[1] > scrollTop + VIEWPORT_LINES) scrollTop = range[1] - VIEWPORT_LINES;
						}
					}
					scrollTop = Math.min(maxTop, Math.max(0, scrollTop));
					if (!collapsed) {
						const indicator = `${scrollTop > 0 ? "↑" : ""}${scrollTop < maxTop ? "↓" : ""}`;
						if (indicator === "↑↓") lines.push(padLine(theme.fg("dim", "↕"), w));
					}
					for (const l of body.slice(scrollTop, scrollTop + VIEWPORT_LINES)) lines.push(padLine(l, w));

					// Sticky footer: adaptive hints.
					const moveKeys = [
						...new Set([...keybindings.getKeys("tui.select.up"), ...keybindings.getKeys("tui.select.down")]),
					].join("/");
					const confirmKeys = [
						...new Set([...keybindings.getKeys("tui.select.confirm"), ...keybindings.getKeys("tui.input.submit")]),
					].join("/");
					const cancelKeys = keybindings.getKeys("tui.select.cancel").join("/");
					let hints: string;
					if (tab === submitTab) {
						hints = `${moveKeys} choose   ${confirmKeys} submit   ${cancelKeys} cancel   n note`;
					} else {
						hints = `${moveKeys} choose   ${confirmKeys} ${questions[tab]!.multiSelect ? "toggle" : "select"}`;
						if (questions[tab]!.multiSelect) hints += `   space toggle   ${confirmKeys} on ${NEXT_LABEL} commits`;
						hints += `   n note   ${cancelKeys} cancel`;
						if (hasSubmit) hints += "   tab switch";
					}
					hints += `   ${COLLAPSE_KEY} hide`;
					lines.push(padLine(theme.fg("dim", hints), w));

					cached = lines;
					return lines;
				};

				return {
					render,
					handleInput,
					handleMouse,
					invalidate: () => {
						cached = undefined;
					},
				};
			},
			{
				overlay: true,
				overlayOptions: {
					anchor: "bottom-center",
					width: "100%",
					maxHeight: "100%",
					margin: { left: 0, right: 0, bottom: 0 },
				},
				onHandle: (handle) => {
					handleRef.current = handle;
				},
			},
		)
		.finally(() => {
			removeListener?.();
			handleRef.current = undefined;
			ctx.ui.setStatus("ask-user-question", undefined);
		});
}

// ---------------------------------------------------------------------------
// Extension
// ---------------------------------------------------------------------------

export default function askUserQuestion(pi: ExtensionAPI) {
	pi.registerTool({
		name: TOOL_NAME,
		label: "Ask User Question",
		description:
			"Ask the user up to 4 structured questions in one tabbed dialog and return their choices as structured data. Each question takes 2-4 options with short labels, an optional one-line description, and an optional `preview` (mockup/code/diagram) shown beside single-select options. A \"Type something.\" free-text row is appended to every question; multi-select questions get a \"Next\" commit row. Put your recommended option first and append \"(Recommended)\" to its label.",
		parameters: QuestionParams,
		executionMode: "sequential",
		promptGuidelines: [
			"Use ask_user_question when a real decision is ambiguous instead of guessing.",
			"Batch related questions into a single ask_user_question call (1-4 questions).",
			"Put the recommended option first and suffix its label with \"(Recommended)\".",
			"Use multiSelect only when choices are not mutually exclusive.",
		],

		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			const questions: QuestionData[] = params.questions.map((q) => ({
				question: q.question.trim(),
				header: q.header?.trim() || undefined,
				multiSelect: q.multiSelect === true,
				options: q.options.map((o) => ({
					label: o.label.trim(),
					description: o.description?.trim() || undefined,
					preview: o.preview,
				})),
			}));

			const invalid = validate(questions);
			if (invalid) {
				return {
					content: [{ type: "text" as const, text: `Cannot ask: invalid input (${invalid}).` }],
					details: errorResult(invalid),
				};
			}
			if (!ctx.hasUI) {
				return {
					content: [{ type: "text" as const, text: "Cannot ask: no interactive UI is available in this run." }],
					details: errorResult("no_ui"),
				};
			}

			let result: QuestionnaireResult | undefined;
			if (ctx.mode === "tui") {
				result = await promptQuestionnaire(ctx, questions);
			} else {
				// RPC hosts forward select/input but cannot render custom components.
				result = await nativeFallback(ctx, questions);
			}

			if (!result) return { content: [{ type: "text" as const, text: "User declined to answer questions" }], details: { answers: [], cancelled: true } };
			return {
				content: [{ type: "text" as const, text: envelope(result) }],
				details: result,
			};
		},
	});

	// Feature 32: in non-interactive runs, drop the tool rather than fail calls.
	pi.on("session_start", async (_event, ctx) => {
		if (ctx.hasUI) return;
		const active = pi.getActiveTools();
		if (active.includes(TOOL_NAME)) pi.setActiveTools(active.filter((t) => t !== TOOL_NAME));
	});
}

/** Native select/input walkthrough for hosts without custom components. */
async function nativeFallback(ctx: ExtensionContext, questions: QuestionData[]): Promise<QuestionnaireResult | undefined> {
	const answers: AnswerData[] = [];
	for (let i = 0; i < questions.length; i++) {
		const q = questions[i]!;
		const labels = q.options.map((o) => o.label);
		const choice = await ctx.ui.select(q.question, [...labels, CUSTOM_LABEL]);
		if (choice === undefined) return { answers: [], cancelled: true };
		if (choice === CUSTOM_LABEL) {
			const typed = await ctx.ui.input(q.question, "Type your answer");
			if (typed && typed.trim()) {
				answers.push({ questionIndex: i, question: q.question, kind: "custom", answer: typed.trim() });
			}
		} else {
			answers.push({ questionIndex: i, question: q.question, kind: "option", answer: choice, index: labels.indexOf(choice) + 1 } as AnswerData);
		}
	}
	return { answers, cancelled: false };
}
