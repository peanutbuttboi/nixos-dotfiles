/**
 * Permission Gate Extension
 *
 * Gates dangerous bash commands and sensitive file access — active only in
 * NON-sandboxed sessions. When running inside the `pib` bubblewrap sandbox
 * (PI_SANDBOX=1), the extension is inert.
 *
 * - Dangerous commands (sudo, rm -rf, mkfs, curl|sh, …) → prompt via ctx.ui
 * - Sensitive paths (.env, ~/.ssh, ~/.aws, /etc writes, …) → prompt via ctx.ui
 * - Any other tool not declared read-only → prompt (fail-closed, covers MCP/extension tools)
 * - codemode scripts → prompt, so the orchestration script can be reviewed first
 * - Interactive dialog is a bottom-anchored inline prompt: pick allow / always /
 *   deny from a list using pi's select keybindings (tui.select.up/down/confirm/
 *   cancel, so a configured ctrl+n/ctrl+p works), the detail wraps and scrolls,
 *   and the collapse key (default ctrl+]) fully hides it (leaving a footer
 *   "approval pending" hint) so the session scrolls normally, then brings it
 *   back. Configurable via gate-rules.json "collapseKey" ("off" disables hiding)
 * - "Always this session" remembers a rule for the session only (never persisted)
 * - Optional overrides: ~/.pi/agent/gate-rules.json
 *   allow/deny also match tool names; safeTools/gateTools tune the tool gate
 *
 * This is a convenience guard, not a security boundary — use pib for isolation.
 */

import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { isKeyRelease, isKeyRepeat, Key, matchesKey, truncateToWidth, visibleWidth, wrapTextWithAnsi, type OverlayHandle, type TuiMouseEvent } from "@earendil-works/pi-tui";
import { homedir } from "node:os";
import { readFileSync } from "node:fs";
import { join, resolve, sep } from "node:path";

// ---------------------------------------------------------------------------
// Rule types
// ---------------------------------------------------------------------------

type CommandRule = {
	id: string;
	reason: string;
	regex: RegExp;
};

type PathRule = {
	id: string;
	reason: string;
	regex: RegExp;
	/** which tools this rule applies to; default: all of read/write/edit */
	tools?: Array<"read" | "write" | "edit">;
};

// ---------------------------------------------------------------------------
// Built-in rules
// ---------------------------------------------------------------------------

const builtInCommandRules: CommandRule[] = [
	{ id: "sudo", reason: "privileged escalation (sudo/su/doas)", regex: /\b(?:sudo|doas)\b|\bsu\s+-?\s*\w/ },
	{
		id: "rm-recursive",
		reason: "recursive remove (rm -r/-rf)",
		regex: /\brm\b[^;&]*?(?:\s-(?:[a-eg-z]*r[a-eg-z]*f?|[a-eg-z]*f[a-eg-z]*r[a-eg-z]*)\s|\s--recursive\b)/,
	},
	{ id: "rm-suspect-path", reason: "rm targeting .. or an absolute system path", regex: /\brm\b[^;&]*?(?:\.\.|(?:\s|\/)\/(?:etc|usr|boot|bin|sbin|lib|home)\b)/ },
	{ id: "mkfs", reason: "filesystem creation/destruction (mkfs)", regex: /\bmkfs\S*/ },
	{ id: "dd-device", reason: "dd writing to a device", regex: /\bdd\b[^;&]*\bof=\/dev\// },
	{ id: "disk-partition", reason: "partition table modification (fdisk/parted)", regex: /\b(?:fdisk|sfdisk|cfdisk|parted|partprobe)\b/ },
	{ id: "chmod-777", reason: "world-writable permission change", regex: /\b(?:chmod|chown)\b[^;&]*\s777\b/ },
	{
		id: "chmod-system-recursive",
		reason: "recursive permission change on a system path",
		regex: /\b(?:chmod|chown)\b[^;&]*?(?:\s-R\b|--recursive\b)[^;&]*?\s\/(?:etc|usr|boot|bin|sbin|lib)\b/,
	},
	{ id: "power", reason: "shutdown/reboot of the system", regex: /\b(?:shutdown|reboot|poweroff|halt)\b|\binit\s+[06]\b/ },
	{ id: "systemctl", reason: "stopping/disabling system units", regex: /\bsystemctl\b\s+(?:stop|disable|mask)\b/ },
	{ id: "curl-sh", reason: "remote script piped into a shell", regex: /\b(?:curl|wget)\b[^;&]*\|\s*(?:sudo\s+)?(?:ba|z|da|k)?sh\b/ },
	{
		id: "redirect-system",
		reason: "redirection into a system path",
		regex: /(?:>{1,2}|tee\s+(?:-a\s+)?)\s*\/(?:etc|boot|dev)\//,
	},
	{ id: "kill", reason: "process termination (kill/killall/pkill)", regex: /\b(?:kill|killall|pkill)\b/ },
	{ id: "git-force-push", reason: "force push (rewrites remote history)", regex: /\bgit\b[^;&]*\spush\b[^;&]*\s(?:--force\b|-f\b)/ },
	{ id: "docker-prune", reason: "destructive docker cleanup", regex: /\bdocker\b\s+(?:system\s+)?prune\b/ },
	{ id: "npm-publish", reason: "publishing a package to a registry", regex: /\b(?:npm|pnpm|yarn)\s+publish\b/ },
];

const builtInPathRules: PathRule[] = [
	// Secret/credential material — gated for read, write, and edit
	{ id: "path-dotenv", reason: "dotenv/secret file", regex: /(?:^|\/)\.env(?:\..+)?$/ },
	{ id: "path-secret-name", reason: "file with secret/credential in its name", regex: /(?:^|\/)[^/]*(?:secret|credential|password|token)[^/]*$/i },
	{ id: "path-ssh", reason: "SSH key/config material", regex: /\/\.ssh\/[^/]+$/ },
	{ id: "path-pem-key", reason: "certificate/private key material", regex: /\.(?:pem|key|p12|pfx|keystore)$/ },
	{ id: "path-aws", reason: "AWS credentials", regex: /\/\.aws\// },
	{ id: "path-gnupg", reason: "GPG keyring", regex: /\/\.gnupg\// },
	{ id: "path-netrc", reason: "network credentials", regex: /\/\.netrc$/ },
	{ id: "path-git-credentials", reason: "git credential store", regex: /\/\.git-credentials$/ },
	{ id: "path-docker-config", reason: "docker registry credentials", regex: /\/\.docker\/config\.json$/ },
	// System areas — gated for write/edit only
	{ id: "path-etc", reason: "system configuration (/etc)", regex: /^\/etc\//, tools: ["write", "edit"] },
	{ id: "path-boot", reason: "boot files (/boot)", regex: /^\/boot\//, tools: ["write", "edit"] },
	{ id: "path-dev", reason: "device files (/dev)", regex: /^\/dev\//, tools: ["write", "edit"] },
	{ id: "path-proc-sys", reason: "kernel tunables (/proc/sys)", regex: /^\/proc\/sys\//, tools: ["write", "edit"] },
];

// ---------------------------------------------------------------------------
// Config file overrides (~/.pi/agent/gate-rules.json)
// ---------------------------------------------------------------------------

type GateConfig = {
	allow?: string[];
	deny?: string[];
	extraDangerous?: string[];
	extraPaths?: string[];
	safeTools?: string[];
	gateTools?: string[];
	collapseKey?: string;
};

/**
 * Glob → RegExp. `anchored` gives path semantics: fully anchored, `*` and `?`
 * never cross `/`. Non-anchored gives command/permission semantics: matches as
 * a prefix, allows trailing args, `*` crosses spaces ("git push --force"
 * matches "git push --force origin main").
 */
function globToRegex(pattern: string, anchored = false): RegExp {
	// Single-pass tokenizer: "**" → any (crossing /), "*" → any within one
	// segment (anchored) or one whitespace-delimited token (command mode).
	let src = "";
	for (let i = 0; i < pattern.length; i++) {
		const c = pattern[i];
		if (c === "*" && pattern[i + 1] === "*") {
			src += "(.*)";
			i++;
		} else if (c === "*") {
			src += anchored ? "([^/]*)" : "([^\\\\s]*)";
		} else if (c === "?") {
			src += anchored ? "([^/])" : "([^\\\\s])";
		} else {
			src += c.replace(/[.+^${}()|[\]\\]/g, "\\$&");
		}
	}
	return anchored ? new RegExp(`^${src}$`) : new RegExp(`^${src}(?:[\\\\s]|$)`);
}

function loadGateConfig(): { config: GateConfig; warning?: string } {
	const file = join(homedir(), ".pi", "agent", "gate-rules.json");
	let raw: string;
	try {
		raw = readFileSync(file, "utf8");
	} catch (err) {
		if ((err as NodeJS.ErrnoException).code !== "ENOENT") {
			return { config: {}, warning: `gate-rules.json unreadable, using built-in rules only: ${(err as Error).message}` };
		}
		return { config: {} };
	}
	try {
		return { config: JSON.parse(raw) as GateConfig };
	} catch (err) {
		return { config: {}, warning: `gate-rules.json is malformed, using built-in rules only: ${(err as Error).message}` };
	}
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/** Split a compound command into segments so `echo ok && sudo x` is caught. */
function commandSegments(command: string): string[] {
	return command.split(/(?:&&|\|\||;|\n)/g).map((s) => s.trim()).filter(Boolean);
}

/**
 * Remove output-discarding redirections before rule matching.
 *
 * `> /dev/null`, `2>/dev/null`, `&>>/dev/null`, and `tee /dev/null` do not
 * mutate the filesystem, so they must not trip the redirect-system rule. Only
 * the redirection token is removed — any other command in the segment (e.g.
 * `sudo rm -rf / > /dev/null`) is still matched normally.
 */
function stripDiscardedRedirects(segment: string): string {
	return segment
		.replace(/(?:\d?&?>>?|&>>?)\s*\/dev\/null(?=[\s;&|]|$)/g, "")
		.replace(/\btee\s+(?:-a\s+)?\/dev\/null(?=[\s;&|]|$)/g, "");
}


function expandTilde(pathStr: string): string {
	if (pathStr === "~") return homedir();
	if (pathStr.startsWith("~/")) return join(homedir(), pathStr.slice(2));
	return pathStr;
}

function resolveTarget(rawPath: string, cwd: string): string {
	return resolve(cwd, expandTilde(rawPath.trim()));
}

/** Matched substring of a rule regex, trimmed; undefined when empty. */
function matchText(regex: RegExp, text: string): string | undefined {
	const hit = regex.exec(text)?.[0]?.trim();
	return hit ? hit : undefined;
}

function isInsideDir(target: string, dir: string): boolean {
	const norm = resolve(dir);
	return target === norm || target.startsWith(norm + sep);
}

/** Tool hints as reported by `pi.getAllTools()` (MCP tool annotations). */
type ToolAnnotations = {
	readOnlyHint?: boolean;
	destructiveHint?: boolean;
	idempotentHint?: boolean;
	openWorldHint?: boolean;
};

/**
 * Tools that need no generic tool gate: read-only built-ins plus tools with no
 * host side effects (UI prompts, planning, tool discovery, network reads).
 * `read`/`write`/`edit` are handled by the path rules instead, `bash` and
 * `powershell` by the command rules, and `codemode` by its own rule.
 */
const DEFAULT_SAFE_TOOLS: readonly string[] = [
	"grep",
	"find",
	"ls",
	"ask_user_question",
	"plan_mode_question",
	"plan_mode_complete",
	"tool_search",
	"web_search",
	"web_fetch",
];

/**
 * Fail-closed classification for tools without dedicated handling.
 *
 * A tool is gated unless its author declared it read-only or it is on the safe
 * list. `gateTools` forces gating; `safeTools` and `readOnlyHint` win over the
 * destructive/open-world hints because those are unverified hints. Returns a
 * human-readable reason, or null when the call may proceed.
 */
function genericToolGateReason(
	toolName: string,
	annotations: ToolAnnotations | undefined,
	safeTools: ReadonlySet<string>,
	gateTools: ReadonlySet<string>,
): string | null {
	if (gateTools.has(toolName)) return "explicitly gated in gate-rules.json";
	if (annotations?.readOnlyHint === true) return null;
	if (safeTools.has(toolName)) return null;
	if (annotations?.destructiveHint === true) return "declared destructive";
	if (annotations?.openWorldHint === true) return "declared open-world";
	return "not declared read-only";
}

type GateChoice = "allow" | "always" | "deny";

/** Tool-detail lines shown at once in the interactive dialog. */
const GATE_VIEWPORT_LINES = 10;

/**
 * Interactive confirmation dialog.
 *
 * Rendered as a bottom-anchored, full-width overlay so it reads like the normal
 * inline prompt rather than a floating popup. Long tool calls (big bash
 * commands, codemode scripts) get a wrapped, scrollable body (keys or mouse
 * wheel). Navigation uses the injected pi keybindings (tui.select.*), so a
 * configured next/previous key works here too.
 *
 * The collapse key (ctrl+] by default) fully hides the overlay via
 * `OverlayHandle.setHidden(true)` so the session transcript can be read and
 * scrolled normally. pi-tui does not deliver input to a hidden overlay, so the
 * same key is also captured at the raw terminal level with
 * `ctx.ui.onTerminalInput` to bring it back. The collapse key is checked before
 * Esc, so if it is configured as ctrl+[ (the same byte as Esc on terminals
 * without the Kitty protocol) it hides rather than denies there.
 */
function promptGate(
	ctx: ExtensionContext,
	title: string,
	detail: string,
	collapseKey: string,
	highlight?: string,
): Promise<GateChoice | undefined> {
	const handleRef: { current?: OverlayHandle } = {};
	let toggle: (() => void) | undefined;

	const isCollapseKey = (data: string): boolean => {
		if (collapseKey === "off") return false;
		try {
			return matchesKey(data, collapseKey as Parameters<typeof matchesKey>[1]);
		} catch {
			return false;
		}
	};

	// Raw listener: fires even while the overlay is hidden, which is the only
	// way the collapse key can be handled again to reopen it.
	const removeListener =
		collapseKey !== "off" && typeof ctx.ui.onTerminalInput === "function"
			? ctx.ui.onTerminalInput((data) => {
					const handle = handleRef.current;
					if (!handle) return undefined;
					// Leave the key to a different overlay that is on top.
					if (!handle.isHidden() && !handle.isFocused()) return undefined;
					if (!isCollapseKey(data)) return undefined;
					// Kitty reports press/repeat/release; toggle on press only.
					if (isKeyRelease(data) || isKeyRepeat(data)) return { consume: true };
					toggle?.();
					return { consume: true };
				})
			: undefined;

	return ctx.ui.custom<GateChoice | undefined>(
		(tui, theme, keybindings, done) => {
			let collapsed = false;
			let scrollTop = 0;
			let cached: string[] | undefined;
			let bodyCache: string[] | undefined;
			let bodyCacheWidth = -1;

			const choiceValues: GateChoice[] = ["allow", "always", "deny"];
			const choiceLabels = ["Allow once", "Always this session", "Deny"];
			let selected = 0;


			const refresh = () => {
				cached = undefined;
				tui.requestRender();
			};

			const setCollapsed = (next: boolean) => {
				collapsed = next;
				// Only fully hide when the raw listener can reopen it.
				if (removeListener) handleRef.current?.setHidden(next);
				// Persistent footer hint so a hidden prompt is not invisible.
				ctx.ui.setStatus(
					"permission-gate",
					next && collapseKey !== "off" ? `\uf071 gate: approval pending — ${collapseKey} to show` : undefined,
				);
				refresh();
			};
			toggle = () => setCollapsed(!collapsed);

			// Red-highlight the token(s) that tripped the rule (e.g. "rm -rf").
			const bodyText =
				highlight && highlight.length > 0 && detail.includes(highlight)
					? detail.split(highlight).join(theme.fg("error", highlight))
					: detail;

			const bodyLines = (inner: number): string[] => {
				if (bodyCache && bodyCacheWidth === inner) return bodyCache;
				bodyCacheWidth = inner;
				bodyCache = bodyText
					.split("\n")
					.flatMap((line) => (line.length > 0 ? wrapTextWithAnsi(line, inner) : [""]));
				return bodyCache;
			};

			const handleInput = (data: string) => {
				if (isCollapseKey(data)) {
					setCollapsed(!collapsed);
					return;
				}
				if (keybindings.matches(data, "tui.select.cancel")) return done("deny");
				if (keybindings.matches(data, "tui.select.up")) {
					selected = Math.max(0, selected - 1);
					refresh();
					return;
				}
				if (keybindings.matches(data, "tui.select.down")) {
					selected = Math.min(choiceValues.length - 1, selected + 1);
					refresh();
					return;
				}
				if (keybindings.matches(data, "tui.select.pageUp")) {
					scrollTop = Math.max(0, scrollTop - GATE_VIEWPORT_LINES);
					refresh();
					return;
				}
				if (keybindings.matches(data, "tui.select.pageDown")) {
					scrollTop += GATE_VIEWPORT_LINES;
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
				if (keybindings.matches(data, "tui.select.confirm")) return done(choiceValues[selected] ?? "deny");
				// Accelerators over the selection list.
				if (matchesKey(data, "y") || matchesKey(data, "1")) return done("allow");
				if (matchesKey(data, "a") || matchesKey(data, "2")) return done("always");
				if (matchesKey(data, "n") || matchesKey(data, "3") || matchesKey(data, "q")) return done("deny");
			};

			const handleMouse = (event: TuiMouseEvent): { handled: boolean } | undefined => {
				if (event.type !== "wheel") return undefined;
				const delta = event.wheelDelta ?? 0;
				const maxTop = Math.max(0, (bodyCache?.length ?? 0) - GATE_VIEWPORT_LINES);
				// wheelDelta is in logical lines (negative = up), already accelerated
				// by the TUI according to the fullscreenWheelScrollLines setting.
				if (maxTop > 0 && delta !== 0) {
					scrollTop = Math.min(maxTop, Math.max(0, scrollTop + delta));
					refresh();
				}
				return { handled: true };
			};

			const render = (width: number): string[] => {
				if (cached) return cached;
				const w = Math.max(16, width);
				const line = (text: string) => truncateToWidth(text, w, "…", true);
				const border = (s: string) => theme.fg("border", s);
				const lines: string[] = [];

				if (collapsed) {
					// Fallback shown only when the overlay cannot stay hidden.
					lines.push(border("─".repeat(w)));
					lines.push(
						line(
							theme.fg(
								"dim",
								`gate hidden${collapseKey === "off" ? "" : ` — ${collapseKey} to show`} · reopen to choose allow / always / deny`,
							),
						),
					);
					cached = lines;
					return lines;
				}

				// Top rule with a short label, like the built-in inline dialogs.
				const label = " \uf071 permission gate ";
				const labelWidth = visibleWidth(label);
				const leftLen = Math.max(0, Math.floor((w - labelWidth) / 2));
				lines.push(
					border("─".repeat(leftLen)) +
						theme.fg("warning", label) +
						border("─".repeat(Math.max(0, w - labelWidth - leftLen))),
				);

				// Reason stays visible; the detail below it scrolls.
				for (const titleLine of wrapTextWithAnsi(title, w)) {
					lines.push(line(theme.fg("warning", titleLine)));
				}
				lines.push("");

				const body = bodyLines(w);
				const maxTop = Math.max(0, body.length - GATE_VIEWPORT_LINES);
				if (scrollTop > maxTop) scrollTop = maxTop;
				for (const bodyLine of body.slice(scrollTop, scrollTop + GATE_VIEWPORT_LINES)) {
					lines.push(line(theme.fg("text", bodyLine)));
				}

				const from = body.length === 0 ? 0 : scrollTop + 1;
				const to = Math.min(body.length, scrollTop + GATE_VIEWPORT_LINES);
				lines.push(
					line(theme.fg("dim", body.length > GATE_VIEWPORT_LINES ? `lines ${from}-${to} of ${body.length}` : "")),
				);
				lines.push("");
				for (let i = 0; i < choiceLabels.length; i++) {
					const label = `${i + 1}. ${choiceLabels[i]}`;
					lines.push(line(i === selected ? theme.fg("accent", `> ${label}`) : theme.fg("text", `  ${label}`)));
				}
				const moveKeys = [
					...new Set([...keybindings.getKeys("tui.select.up"), ...keybindings.getKeys("tui.select.down")]),
				];
				const pageKeys = [
					...new Set([...keybindings.getKeys("tui.select.pageUp"), ...keybindings.getKeys("tui.select.pageDown")]),
				];
				lines.push(
					line(
						theme.fg(
							"dim",
							`${moveKeys.join("/")} choose   ${keybindings.getKeys("tui.select.confirm").join("/")} confirm   ${keybindings.getKeys("tui.select.cancel").join("/")} cancel`,
						),
					),
				);
				lines.push(
					line(
						theme.fg("dim", `${pageKeys.join("/")} scroll detail   home/end jump`) +
							(collapseKey === "off" ? "" : theme.fg("dim", `   ${collapseKey} hide`)),
					),
				);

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
	).finally(() => {
		removeListener?.();
		handleRef.current = undefined;
		ctx.ui.setStatus("permission-gate", undefined);
	});
}

export default function permissionGate(pi: ExtensionAPI) {
	// Inert inside the pib bubblewrap sandbox.
	if (process.env.PI_SANDBOX) return;

	const { config, warning } = loadGateConfig();

	const pendingNotices: string[] = [];
	if (warning) pendingNotices.push(warning);

	const toCommandRegex = (p: string) => {
		try {
			return globToRegex(p);
		} catch {
			pendingNotices.push(`gate-rules.json: invalid pattern "${p}" ignored`);
			return null;
		}
	};
	const toPathRegex = (p: string) => {
		try {
			return globToRegex(p, true);
		} catch {
			pendingNotices.push(`gate-rules.json: invalid pattern "${p}" ignored`);
			return null;
		}
	};

	const allowRegexes = (config.allow ?? []).map(toCommandRegex).filter((r): r is RegExp => r !== null);
	const denyCommandRegexes = (config.deny ?? []).map(toCommandRegex).filter((r): r is RegExp => r !== null);
	const denyPathRegexes = (config.deny ?? [])
		.map((p) => toPathRegex(p.replace(/^~(?=\/|$)/, homedir())))
		.filter((r): r is RegExp => r !== null);
	const extraCommandRules: CommandRule[] = (config.extraDangerous ?? []).map((p) => {
		const r = toCommandRegex(p);
		return { id: `extra:${p}`, reason: `custom dangerous-command rule (${p})`, regex: r ?? /$^/ };
	});
	const extraPathRules: PathRule[] = (config.extraPaths ?? []).map((p) => {
		const r = toPathRegex(p.replace(/^~(?=\/|$)/, homedir()));
		return { id: `path-extra:${p}`, reason: `custom sensitive-path rule (${p})`, regex: r ?? /$^/ };
	});

	const commandRules = [...builtInCommandRules, ...extraCommandRules];
	const pathRules = [...builtInPathRules, ...extraPathRules];

	// Tool-gate configuration: extra exemptions and explicit force-gates.
	const safeTools = new Set<string>();
	for (const name of [...DEFAULT_SAFE_TOOLS, ...(config.safeTools ?? [])]) {
		if (typeof name === "string" && name.trim()) safeTools.add(name.trim());
	}
	const gateTools = new Set<string>();
	for (const name of config.gateTools ?? []) {
		if (typeof name === "string" && name.trim()) gateTools.add(name.trim());
	}

	// Collapse key for the interactive dialog; "off" disables hiding.
	const collapseKey =
		typeof config.collapseKey === "string" && config.collapseKey.trim()
			? config.collapseKey.trim().toLowerCase()
			: "ctrl+]";


	// "Always this session" memory: rule ids approved for the rest of the session.
	const sessionAllowed = new Set<string>();

	const isAllowed = (text: string) => allowRegexes.some((re) => re.test(text));
	const isCommandDenied = (text: string) => denyCommandRegexes.some((re) => re.test(text));
	const isPathDenied = (target: string) => denyPathRegexes.some((re) => re.test(target));

	const ask = async (
		ctx: ExtensionContext,
		title: string,
		detail: string,
		ruleId: string,
		highlight?: string,
	): Promise<{ block: boolean; reason?: string }> => {
		if (!ctx.hasUI) {
			return { block: true, reason: "Blocked by permission gate (non-interactive); run inside pib or approve interactively" };
		}
		if (sessionAllowed.has(ruleId)) return { block: false };

		let choice: GateChoice;
		if (ctx.mode === "tui") {
			// Full scrollable dialog; collapse with the collapse key to read the transcript.
			choice = (await promptGate(ctx, title, detail, collapseKey, highlight)) ?? "deny";
		} else {
			// RPC forwards select/confirm, but not custom components.
			const shown = detail.length > 2000 ? `${detail.slice(0, 2000)}\n… (truncated)` : detail;
			const selected = await ctx.ui.select(
				`\uf071 ${title}\n\n  ${shown}\n\nAllow?`,
				["Allow once", "Always this session", "Deny"],
			);
			choice = selected === "Allow once" ? "allow" : selected === "Always this session" ? "always" : "deny";
		}

		if (choice === "always") {
			sessionAllowed.add(ruleId);
			return { block: false };
		}
		if (choice === "allow") return { block: false };
		return { block: true, reason: "Denied by user via permission gate" };
	};

	pi.on("session_start", async (_event, ctx) => {
		while (pendingNotices.length) {
			ctx.ui.notify(`permission-gate: ${pendingNotices.shift()}`, "warning");
		}
		ctx.ui.setWidget("permission-gate", ["\uf132 gate: on (unsandboxed session)"]);
	});

	pi.on("session_shutdown", async () => {
		sessionAllowed.clear();
	});

	pi.on("tool_call", async (event, ctx) => {
		const toolName = event.toolName;

		// Absolute config overrides. allow/deny match tool names here and also
		// commands/paths in the tool-specific branches below.
		if (isCommandDenied(toolName)) {
			return { block: true, reason: `Denied by gate-rules.json deny list: ${toolName}` };
		}
		if (isAllowed(toolName)) return undefined;

		// ---- shell (bash / powershell) ---------------------------------------
		if (toolName === "bash" || toolName === "powershell") {
			const command = (event.input as { command?: unknown }).command;
			if (typeof command !== "string") return undefined;

			if (isCommandDenied(command)) {
				return { block: true, reason: `Denied by gate-rules.json deny list: ${command}` };
			}
			if (isAllowed(command)) return undefined;

			for (const segment of commandSegments(command)) {
				const gateText = stripDiscardedRedirects(segment);
				const rule = commandRules.find((r) => r.regex.test(gateText));
				if (!rule) continue;
				return ask(
					ctx,
					`Dangerous ${toolName} command — ${rule.reason}`,
					command,
					`${toolName}:${rule.id}`,
					matchText(rule.regex, gateText),
				);
			}
			return undefined;
		}

		// ---- read / write / edit ---------------------------------------------
		if (toolName === "read" || toolName === "write" || toolName === "edit") {
			const rawPath = (event.input as { path?: string }).path;
			if (!rawPath) return undefined;
			const target = resolveTarget(rawPath, ctx.cwd);

			if (isPathDenied(target)) {
				return { block: true, reason: `Denied by gate-rules.json deny list: ${rawPath}` };
			}
			if (isAllowed(rawPath) || isAllowed(target)) return undefined;

			// Secret/sensitive patterns
			for (const rule of pathRules) {
				if (rule.tools && !rule.tools.includes(toolName)) continue;
				if (!rule.regex.test(target)) continue;
				return ask(
					ctx,
					`Sensitive file ${toolName === "read" ? "read" : "modification"} — ${rule.reason}`,
					target,
					rule.id,
					matchText(rule.regex, target),
				);
			}

			// Writes/edits outside the project directory
			if (toolName !== "read" && !isInsideDir(target, ctx.cwd)) {
				return ask(ctx, "Write outside the project directory", target, "outside-cwd", target);
			}
			return undefined;
		}

		// ---- codemode: review the script before it runs ----------------------
		if (toolName === "codemode") {
			// Prompt only when there is a UI to review the script. Without UI the
			// script's nested tool calls are still gated individually, so letting
			// it run is not a bypass (the deny list above still blocks it).
			if (!ctx.hasUI || safeTools.has(toolName)) return undefined;
			const code = (event.input as { code?: unknown }).code;
			return ask(
				ctx,
				"Scripted tool orchestration (codemode)",
				typeof code === "string" ? code : "(no script)",
				"tool:codemode",
			);
		}

		// ---- every other tool: annotation-based, fail-closed -----------------
		const annotations = pi.getAllTools().find((t) => t.name === toolName)?.annotations;
		const reason = genericToolGateReason(toolName, annotations, safeTools, gateTools);
		if (reason) {
			const hints = [
				annotations?.readOnlyHint === true ? "read-only" : null,
				annotations?.destructiveHint === true ? "destructive" : null,
				annotations?.openWorldHint === true ? "open-world" : null,
			]
				.filter(Boolean)
				.join(", ");
			return ask(
				ctx,
				`Tool call — ${reason}`,
				hints ? `${toolName} (${hints})` : toolName,
				`tool:${toolName}`,
			);
		}
		return undefined;
	});
}
