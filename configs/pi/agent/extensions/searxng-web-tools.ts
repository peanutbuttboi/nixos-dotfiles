/**
 * web-tools (SearXNG only) — Pi extension
 *
 * A slim replacement for @juicesharp/rpiv-web-tools:
 *   - `web_search` backed by a self-hosted SearXNG instance
 *   - `web_fetch` (generic HTML → text, provider-independent)
 *
 * Config: `SEARXNG_URL` env var, default http://localhost:8090.
 * No config file, no slash command, no other providers, no interceptors.
 */

import { mkdtemp, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import {
	DEFAULT_MAX_BYTES,
	DEFAULT_MAX_LINES,
	formatSize,
	type TruncationResult,
	truncateHead,
} from "@earendil-works/pi-coding-agent";
import { Text } from "@earendil-works/pi-tui";
import { Type } from "typebox";

// ---------------------------------------------------------------------------
// SearXNG search backend
// ---------------------------------------------------------------------------

const DEFAULT_SEARXNG_URL = "http://localhost:8090";
const SEARCH_PATH = "/search";
const MIN_RESULTS = 1;
const MAX_RESULTS = 10;
const DEFAULT_RESULTS = 5;

interface SearchResult {
	title: string;
	url: string;
	snippet: string;
}

/** Resolve + validate the instance URL (env at call time, so no reload needed). */
function searxngBaseUrl(): string {
	const raw = process.env.SEARXNG_URL?.trim() || DEFAULT_SEARXNG_URL;
	let parsed: URL;
	try {
		parsed = new URL(raw);
	} catch {
		throw new Error(`SEARXNG_URL is not a valid URL: ${raw}`);
	}
	if (parsed.protocol !== "http:" && parsed.protocol !== "https:") {
		throw new Error(`SEARXNG_URL must use http:// or https:// (got ${parsed.protocol}//)`);
	}
	return raw.replace(/\/+$/, "");
}

async function searchSearxng(
	query: string,
	maxResults: number,
	signal?: AbortSignal,
): Promise<SearchResult[]> {
	// The SearXNG API only supports `pageno`, not `count`, so fetch one page
	// and slice client-side (https://docs.searxng.org/dev/search_api.html).
	const url = new URL(`${searxngBaseUrl()}${SEARCH_PATH}`);
	url.searchParams.set("q", query);
	url.searchParams.set("format", "json");
	url.searchParams.set("safesearch", "0");

	const res = await fetch(url, { headers: { Accept: "application/json" }, signal });
	if (!res.ok) {
		const hint =
			res.status === 401
				? " (reverse proxy rejected the request; check its auth)"
				: res.status === 403
					? " (JSON output may be disabled; enable 'json' under search.formats in settings.yml)"
					: "";
		throw new Error(`SearXNG search failed (${res.status})${hint}: ${await res.text()}`);
	}

	const raw = (await res.json()) as {
		results?: Array<{ title?: string; url?: string; content?: string }>;
	};
	return (raw.results ?? []).slice(0, maxResults).map((r) => ({
		title: r.title ?? "",
		url: r.url ?? "",
		snippet: r.content ?? "",
	}));
}

// ---------------------------------------------------------------------------
// Generic HTML fetch
// ---------------------------------------------------------------------------

const USER_AGENT = "Mozilla/5.0 (compatible; pi-web-tools/1.0)";
const ACCEPT_HEADER = "text/html,application/xhtml+xml,application/xml;q=0.9,text/plain;q=0.8,*/*;q=0.5";
const BINARY_PREFIXES = ["image/", "video/", "audio/"];
const SUPPORTED_PROTOCOLS = new Set(["http:", "https:"]);

interface FetchDetails {
	url: string;
	title?: string;
	contentType?: string;
	truncation?: TruncationResult;
	fullOutputPath?: string;
}

function isPrivateOrLoopbackHostname(hostname: string): boolean {
	const h = hostname.toLowerCase().replace(/^\[|\]$/g, "");
	if (h === "localhost" || h.endsWith(".localhost")) return true;
	if (h === "::1" || h === "::" || h.startsWith("fe80:") || h.startsWith("fc") || h.startsWith("fd")) return true;
	const v4 = h.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
	if (!v4) return false;
	const [a, b] = [Number(v4[1]), Number(v4[2])];
	if (a === 0 || a === 127 || a === 10) return true;
	if (a === 169 && b === 254) return true;
	if (a === 172 && b >= 16 && b <= 31) return true;
	if (a === 192 && b === 168) return true;
	return false;
}

function parseAndAssertHttpUrl(raw: string): URL {
	let parsed: URL;
	try {
		parsed = new URL(raw);
	} catch {
		throw new Error(`Invalid URL: ${raw}`);
	}
	if (!SUPPORTED_PROTOCOLS.has(parsed.protocol)) {
		throw new Error(`Unsupported URL protocol: ${parsed.protocol}. Only http and https are supported.`);
	}
	if (isPrivateOrLoopbackHostname(parsed.hostname)) {
		throw new Error(`Refusing to fetch private/loopback address: ${parsed.hostname}`);
	}
	return parsed;
}

const BOILERPLATE_TAGS = ["script", "style", "noscript", "svg", "template", "form", "nav", "aside", "iframe", "button", "dialog"];

function decodeEntities(text: string): string {
	return text
		.replace(/&amp;/g, "&")
		.replace(/&lt;/g, "<")
		.replace(/&gt;/g, ">")
		.replace(/&quot;/g, '"')
		.replace(/&#39;/g, "'")
		.replace(/&nbsp;/g, " ")
		.replace(/&#(\d+);/g, (_, code) => String.fromCharCode(Number(code)));
}

function removeElements(html: string, tag: string): string {
	return html.replace(new RegExp(`<${tag}\\b[^>]*>[\\s\\S]*?<\\/${tag}\\s*>`, "gi"), " ");
}

function visibleLength(html: string): number {
	return html.replace(/<[^>]+>/g, "").length;
}

/** Largest top-level `<tag>…</tag>` region, depth-aware so nesting doesn't truncate it. */
function largestRegion(html: string, tag: string): string | undefined {
	const tokenRe = new RegExp(`<${tag}\\b[^>]*>|<\\/${tag}\\s*>`, "gi");
	let depth = 0;
	let start = -1;
	let best = "";
	let match: RegExpExecArray | null;
	while ((match = tokenRe.exec(html)) !== null) {
		if (match[0][1] === "/") {
			if (depth > 0) {
				depth--;
				if (depth === 0 && start >= 0) {
					const content = html.slice(start, match.index);
					if (visibleLength(content) > visibleLength(best)) best = content;
					start = -1;
				}
			}
		} else if (depth++ === 0) {
			start = tokenRe.lastIndex;
		}
	}
	return best || undefined;
}

/**
 * Prefer the page's article/main content so nav, sidebars and footers drop out.
 * `inArticle` keeps `<header>` (often the article title) while a bare body
 * fallback strips it.
 */
function mainRegion(html: string): { html: string; inArticle: boolean } {
	const article = largestRegion(html, "article");
	if (article) return { html: article, inArticle: true };
	const main = largestRegion(html, "main");
	if (main) return { html: main, inArticle: true };
	const body = html.match(/<body\b[^>]*>([\s\S]*?)<\/body>/i);
	return { html: body ? body[1] : html, inArticle: false };
}

function htmlToText(html: string): string {
	const { html: region, inArticle } = mainRegion(html);
	let text = region;
	for (const tag of BOILERPLATE_TAGS) text = removeElements(text, tag);
	if (!inArticle) {
		for (const tag of ["header", "footer"]) text = removeElements(text, tag);
	}
	return decodeEntities(
		text
			.replace(/<\/(p|div|h[1-6]|li|tr|br|blockquote|pre|section|article|header|footer|details|summary|figure|figcaption|td|th)>/gi, "\n")
			.replace(/<br\s*\/?>/gi, "\n")
			.replace(/<[^>]+>/g, " "),
	)
		.replace(/[ \t]+/g, " ")
		.replace(/\n{3,}/g, "\n\n")
		.trim();
}

function extractTitle(html: string): string | undefined {
	const match = html.match(/<title[^>]*>([\s\S]*?)<\/title>/i);
	return match?.[1].replace(/<[^>]+>/g, "").trim() || undefined;
}

async function fetchUrl(url: string, raw: boolean, signal?: AbortSignal) {
	const res = await fetch(url, {
		signal,
		redirect: "follow",
		headers: { "User-Agent": USER_AGENT, Accept: ACCEPT_HEADER },
	});
	if (!res.ok) throw new Error(`HTTP ${res.status} ${res.statusText} for ${url}`);

	const contentType = res.headers.get("content-type") ?? "";
	if (BINARY_PREFIXES.some((prefix) => contentType.includes(prefix))) {
		throw new Error(`Unsupported content type: ${contentType}. web_fetch supports text pages only.`);
	}

	const body = await res.text();
	const isHtml = contentType.includes("text/html");
	return {
		text: raw || !isHtml ? body : htmlToText(body),
		title: isHtml ? extractTitle(body) : undefined,
		contentType: contentType || undefined,
	};
}

// ---------------------------------------------------------------------------
// Extension
// ---------------------------------------------------------------------------

export default function registerWebTools(pi: ExtensionAPI): void {
	// -- web_search -----------------------------------------------------------

	pi.registerTool({
		name: "web_search",
		label: "Web Search",
		description:
			"Search the web via a self-hosted SearXNG instance. Returns a list of results with titles, URLs, and snippets. Use when you need current information not in your training data.",
		promptSnippet: "Search the web via SearXNG",
		promptGuidelines: [
			"Use web_search for information beyond your training data — recent events, current library versions, live API documentation.",
			'Use the current year from "Current date:" in your context when searching for recent information or documentation.',
			'After answering using search results, include a "Sources:" section listing relevant URLs as markdown hyperlinks: [Title](URL). Never skip this.',
		],
		annotations: { readOnlyHint: true, openWorldHint: true },
		parameters: Type.Object({
			query: Type.String({ description: "The search query. Be specific and use natural language." }),
			max_results: Type.Optional(
				Type.Number({
					description: `Maximum number of results to return (${MIN_RESULTS}-${MAX_RESULTS}). Default: ${DEFAULT_RESULTS}.`,
					default: DEFAULT_RESULTS,
					minimum: MIN_RESULTS,
					maximum: MAX_RESULTS,
				}),
			),
		}),

		async execute(_toolCallId, params, signal, onUpdate) {
			const maxResults = Math.min(Math.max(params.max_results ?? DEFAULT_RESULTS, MIN_RESULTS), MAX_RESULTS);

			onUpdate?.({
				content: [{ type: "text", text: `Searching SearXNG for: "${params.query}"...` }],
				details: { query: params.query, resultCount: 0 },
			});

			const results = await searchSearxng(params.query, maxResults, signal);
			if (results.length === 0) {
				return {
					content: [{ type: "text" as const, text: `No results found for "${params.query}".` }],
					details: { query: params.query, resultCount: 0 },
				};
			}

			let text = `**Search results for "${params.query}":**\n\n`;
			results.forEach((r, i) => {
				text += `${i + 1}. **${r.title}**\n   ${r.url}\n   ${r.snippet}\n\n`;
			});

			return {
				content: [{ type: "text" as const, text: text.trimEnd() }],
				details: { query: params.query, resultCount: results.length, results },
			};
		},

		renderCall(args, theme) {
			return new Text(
				theme.fg("toolTitle", theme.bold("WebSearch ")) + theme.fg("accent", `"${args.query}"`),
				0,
				0,
			);
		},

		renderResult(result, { expanded, isPartial }, theme) {
			if (isPartial) return new Text(theme.fg("warning", "Searching..."), 0, 0);
			const details = result.details as { resultCount?: number; results?: SearchResult[] };
			const count = details?.resultCount ?? 0;
			let text = theme.fg("success", `✓ ${count} result${count !== 1 ? "s" : ""}`);
			if (expanded && details?.results) {
				for (const r of details.results.slice(0, 5)) text += `\n  ${theme.fg("dim", `• ${r.title}`)}`;
				if (details.results.length > 5) {
					text += `\n  ${theme.fg("dim", `... and ${details.results.length - 5} more`)}`;
				}
			}
			return new Text(text, 0, 0);
		},
	});

	// -- web_fetch ------------------------------------------------------------

	pi.registerTool({
		name: "web_fetch",
		label: "Web Fetch",
		description:
			"Fetch the content of a specific URL. Returns text content for HTML pages (tags stripped), raw text for plain text or JSON. Supports http and https only. Content is truncated to avoid overwhelming the context window.",
		promptSnippet: "Fetch and read content from a specific URL",
		promptGuidelines: [
			"Use web_fetch to read the full content of a specific URL — documentation pages, blog posts, API references found via web_search.",
			"web_fetch is complementary to web_search: search finds URLs, fetch reads them.",
			'After answering using fetched content, include a "Sources:" section with a markdown hyperlink to the fetched URL.',
			"Large responses are truncated and spilled to a temp file — the temp path is reported in the result details.",
		],
		annotations: { readOnlyHint: true, openWorldHint: true },
		parameters: Type.Object({
			url: Type.String({ description: "The URL to fetch. Must be http or https." }),
			raw: Type.Optional(
				Type.Boolean({
					description: "If true, return the raw HTML instead of extracted text. Default: false.",
					default: false,
				}),
			),
		}),

		async execute(_toolCallId, params, signal, onUpdate) {
			const { url, raw = false } = params;
			parseAndAssertHttpUrl(url);

			onUpdate?.({
				content: [{ type: "text", text: `Fetching: ${url}...` }],
				details: { url } as FetchDetails,
			});

			const { text: bodyText, title, contentType } = await fetchUrl(url, raw, signal);
			const truncation = truncateHead(bodyText, {
				maxLines: DEFAULT_MAX_LINES,
				maxBytes: DEFAULT_MAX_BYTES,
			});

			const details: FetchDetails = { url, title, contentType };
			let output = truncation.content;

			if (truncation.truncated) {
				const dir = await mkdtemp(join(tmpdir(), "pi-fetch-"));
				const tempFile = join(dir, "content.txt");
				await writeFile(tempFile, bodyText, "utf8");
				details.truncation = truncation;
				details.fullOutputPath = tempFile;
				const omittedLines = truncation.totalLines - truncation.outputLines;
				const omittedBytes = truncation.totalBytes - truncation.outputBytes;
				output +=
					`\n\n[Content truncated: showing ${truncation.outputLines} of ${truncation.totalLines} lines` +
					` (${formatSize(truncation.outputBytes)} of ${formatSize(truncation.totalBytes)}).` +
					` ${omittedLines} lines (${formatSize(omittedBytes)}) omitted.` +
					` Full content saved to: ${tempFile}]`;
			}

			const header = [`**Fetched:** ${url}`];
			if (title) header.push(`**Title:** ${title}`);
			if (contentType) header.push(`**Content-Type:** ${contentType}`);

			return {
				content: [{ type: "text" as const, text: `${header.join("\n")}\n\n${output}` }],
				details,
			};
		},

		renderCall(args, theme) {
			return new Text(theme.fg("toolTitle", theme.bold("WebFetch ")) + theme.fg("accent", args.url), 0, 0);
		},

		renderResult(result, { expanded, isPartial }, theme) {
			if (isPartial) return new Text(theme.fg("warning", "Fetching..."), 0, 0);
			const details = result.details as FetchDetails | undefined;
			let text = theme.fg("success", "✓ Fetched");
			if (details?.title) text += theme.fg("muted", `: ${details.title}`);
			if (details?.truncation?.truncated) text += theme.fg("warning", " (truncated)");
			if (expanded) {
				const content = result.content[0];
				if (content?.type === "text") {
					for (const line of content.text.split("\n").slice(0, 15)) {
						text += `\n  ${theme.fg("dim", line)}`;
					}
				}
			}
			return new Text(text, 0, 0);
		},
	});
}
