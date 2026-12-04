// The agent loop (F0.4 prototype). It runs only on our server: the prompt
// and the loop never reach the app. Tool calls go to the creator's app
// through the bridge; the Rust core executes them in the project folder.
import type Anthropic from "@anthropic-ai/sdk";
import { findSounds } from "./sounds.js";
import { AppUnavailable, type ToolBridge, type ToolName, type ToolResult } from "./bridge.js";
import { BLOCKED_TOOL_MESSAGE, confidentialNote, serverDetector, SessionGuard, stringsOf, WITHHELD_REPLY } from "./guard.js";
import { MemoryStore, type RunSnapshot, type SessionStatus, type SessionStore } from "./sessions.js";

type MessageParam = Anthropic.Beta.BetaMessageParam;
type Message = Anthropic.Beta.BetaMessage;
type CreateParams = Anthropic.Beta.Messages.MessageCreateParamsNonStreaming;

/** One model call. Injected so tests run without an API key. */
export type CreateMessage = (params: CreateParams) => Promise<Message>;
/** The same call, streamed: `onText` gets each piece of text as the model writes it. */
export type StreamMessage = (params: CreateParams, onText: (delta: string) => void) => Promise<Message>;

export const DEFAULT_MODEL = "claude-opus-5-5";

// Remote tools: exactly the operations the app accepts (core file tools and the
// app's checks and git status). `git_commit` is not here: the session commits
// at the end of a cycle, the model never does.
// `strict` keeps inputs schema-valid; the core validates them again anyway.
export const TOOLS: Anthropic.Beta.BetaTool[] = [
  {
    name: "game_metrics",
    description:
      "The game's numbers from PilotBlox telemetry for the last 14 days: players, new players, sessions and their length, day-1 and day-7 retention, funnels, Robux by product, errors by version and the most common errors, with each one compared to the minimum and the goal. Use it before choosing a task and cite the numbers. Says when the game has no telemetry yet.",
    strict: true,
    input_schema: { type: "object", properties: {}, required: [], additionalProperties: false },
  },
  {
    name: "find_sound",
    description:
      "Searches Roblox's Creator Store for free sound effects (pickups, splashes, hits, wins, buttons, ambience). Returns up to 8 with their asset id, title, length in seconds and creator, best first. Use it for every sound the game plays instead of leaving a sound id at 0, then put the id in the game as rbxassetid://<id>.",
    strict: true,
    input_schema: {
      type: "object",
      properties: { query: { type: "string", description: "What the sound is, in two or three words, like 'coin pickup' or 'water splash'." } },
      required: ["query"],
      additionalProperties: false,
    },
  },
  {
    name: "decline_request",
    description:
      "Use only when the creator's request is not about this Roblox game (for example a website, homework, an essay, or code for another program). PilotBlox works only on Roblox games. Give the reason in one short sentence, then tell the creator, without doing the request.",
    strict: true,
    input_schema: {
      type: "object",
      properties: { reason: { type: "string", description: "Why the request is outside this Roblox game." } },
      required: ["reason"],
      additionalProperties: false,
    },
  },
  {
    name: "read_file",
    description:
      "Read a UTF-8 text file from the game project. `path` is relative to the project root, with forward slashes (for example `src/server/Main.server.luau`).",
    strict: true,
    input_schema: {
      type: "object",
      properties: { path: { type: "string", description: "Path relative to the project root." } },
      required: ["path"],
      additionalProperties: false,
    },
  },
  {
    name: "edit_file",
    description:
      "Replace text in a project file. `old_text` must match the file exactly, including whitespace, and occur once unless `replace_all` is true. Read the file first.",
    strict: true,
    input_schema: {
      type: "object",
      properties: {
        path: { type: "string", description: "Path relative to the project root." },
        old_text: { type: "string", description: "Exact text to replace." },
        new_text: { type: "string", description: "Replacement text." },
        replace_all: { type: "boolean", description: "Replace every occurrence instead of exactly one." },
      },
      required: ["path", "old_text", "new_text", "replace_all"],
      additionalProperties: false,
    },
  },
  {
    name: "list_dir",
    description: "List a folder of the project: names, file or folder, and file sizes. Use an empty path for the project root.",
    strict: true,
    input_schema: {
      type: "object",
      properties: { path: { type: "string", description: "Folder relative to the project root; empty for the root." } },
      required: ["path"],
      additionalProperties: false,
    },
  },
  {
    name: "search_text",
    description: "Find lines that contain a piece of text (plain text, case sensitive) in the project's files. Build output and hidden folders are skipped.",
    strict: true,
    input_schema: {
      type: "object",
      properties: {
        query: { type: "string", description: "Text to look for." },
        path: { type: "string", description: "Folder to search in; empty for the whole project." },
        max_results: { type: "integer", description: "At most this many lines (1 to 500)." },
      },
      required: ["query", "path", "max_results"],
      additionalProperties: false,
    },
  },
  {
    name: "write_file",
    description: "Create a file, or replace a file's whole content. Prefer edit_file for small changes to existing files.",
    strict: true,
    input_schema: {
      type: "object",
      properties: {
        path: { type: "string", description: "Path relative to the project root." },
        content: { type: "string", description: "The complete new content." },
      },
      required: ["path", "content"],
      additionalProperties: false,
    },
  },
  {
    name: "delete_file",
    description: "Delete one file of the project (never a folder).",
    strict: true,
    input_schema: {
      type: "object",
      properties: { path: { type: "string", description: "Path relative to the project root." } },
      required: ["path"],
      additionalProperties: false,
    },
  },
  {
    name: "run_checks",
    description: "Build the place, check formatting, lint and run the project's tests on the creator's computer. Returns each step's outcome and problems.",
    strict: true,
    input_schema: { type: "object", properties: {}, required: [], additionalProperties: false },
  },
  {
    name: "studio_state",
    description: "Roblox Studio on the creator's computer (Windows): which Studio windows are open and the play state of this game's. Use before testing in Studio; if it is not open, say so and rely on run_checks.",
    strict: true,
    input_schema: { type: "object", properties: {}, required: [], additionalProperties: false },
  },
  {
    name: "studio_play",
    description: "Start or stop a play test of this game in the creator's open Roblox Studio (the project is synced to it). Start, wait for the game to load, read studio_output, then stop.",
    strict: true,
    input_schema: { type: "object", properties: { action: { type: "string", enum: ["start", "stop"] } }, required: ["action"], additionalProperties: false },
  },
  {
    name: "studio_output",
    description: "The end of Roblox Studio's output log for this game (prints, warnings and errors from the last play test).",
    strict: true,
    input_schema: { type: "object", properties: {}, required: [], additionalProperties: false },
  },
  {
    name: "showcase_take",
    description:
      "Record one take of a TikTok scene of this game in the creator's open Roblox Studio, with the project's pilotblox/showcase.luau and pilotblox/stage.server.luau (a fresh play test each call, stopped after). Returns the markers that fired with their time in the take, whether the payoff (a marker with a hook) fired, what was measured during the take (share of time the subject was on screen and near the middle, longest time hidden, seconds the avatar was stuck against something) with the problems that fail it, a critique of the recorded frames (score 1 to 5, notes, what it saw, whether the hook's promise shows), errors from Studio's output, whether this take passes the clips' bar (passes, barProblems) and where the scene's proof stands (proof: approved, unproven or rejected, over the last 3 takes of the current files). An empty scene only lists the driver's scenes. Takes up to a minute.",
    strict: true,
    input_schema: {
      type: "object",
      properties: { scene: { type: "string", description: "The scene's id, or empty to list the scenes." } },
      required: ["scene"],
      additionalProperties: false,
    },
  },
  {
    name: "cloud_test",
    description:
      "Run a Luau test script of the project on Roblox's servers (works without Studio, on any computer). Waits for the creator's approval on screen, publishes a SAVED version (never live) and runs the script against it with the place's DataModel; the game's own scripts do not start and physics does not run. Returns whether it passed, the returned values and the log. The script must only require modules and check them, print results, and never read or write DataStores. Up to 5 minutes.",
    strict: true,
    input_schema: {
      type: "object",
      properties: {
        script: { type: "string", description: "Path of the test script in the project, e.g. tests/cloud.luau." },
        reason: { type: "string", description: "One sentence for the creator: what this run checks." },
      },
      required: ["script", "reason"],
      additionalProperties: false,
    },
  },
  {
    name: "git_status",
    description: "Files changed since the last saved change, and the last entries of the project's history.",
    strict: true,
    input_schema: { type: "object", properties: {}, required: [], additionalProperties: false },
  },
  {
    name: "publish_place",
    description: "Build and publish the game to Roblox. The creator must approve on screen; a decline or no answer comes back as an error. Use live only when the creator asked for players to get the change.",
    strict: true,
    input_schema: {
      type: "object",
      properties: {
        live: { type: "boolean", description: "true for players to get it now; false for a saved (private) version." },
        reason: { type: "string", description: "One or two sentences for the creator: what changed and why publish now." },
      },
      required: ["live", "reason"],
      additionalProperties: false,
    },
  },
  {
    name: "create_products",
    description: "Create the developer products listed in the project's products.json that do not exist yet (matched by name). The creator must approve the list on screen.",
    strict: true,
    input_schema: {
      type: "object",
      properties: { reason: { type: "string", description: "Why these products, for the creator." } },
      required: ["reason"],
      additionalProperties: false,
    },
  },
];

/**
 * Reading by line range (off by default). Measured on 2026-11-21: half the
 * cost on a task in small files, but on a task in a 2 400-line file the agent
 * read in many small pieces and took 17 to 20 turns instead of 12, at the
 * turn limit, once cut off. `readRanges` turns it on for more tests.
 */
const RANGE_READ: Anthropic.Beta.BetaTool = {
  name: "read_file",
  description:
    "Read a UTF-8 text file from the game project. `path` is relative to the project root, with forward slashes (for example `src/server/Main.server.luau`). The reply has the content and `total_lines`. To read part of a file, set `start_line` (1 is the first line) and `line_count`; `line_count` 0 reads to the end. A range is at least 150 lines, widened around the lines asked for. A file too long for one reply comes back in parts, and the reply says where to continue.",
  strict: true,
  input_schema: {
    type: "object",
    properties: {
      path: { type: "string", description: "Path relative to the project root." },
      start_line: { type: "integer", description: "First line to read, from 1. Use 1 for the whole file." },
      line_count: { type: "integer", description: "How many lines to read; 0 reads to the end of the file." },
    },
    required: ["path", "start_line", "line_count"],
    additionalProperties: false,
  },
};
export const RANGE_TOOLS: Anthropic.Beta.BetaTool[] = TOOLS.map((tool) => (tool.name === "read_file" ? RANGE_READ : tool));
const RANGE_HINT =
  "Read small files whole. In a large file, find the place with search_text first, then read a generous range around it (a few hundred lines): enough to understand the code you change and what calls it, in one read rather than many small ones.";

/** Tools that wait for the creator's click in the app: up to 15 minutes. */
export const APPROVAL_TOOLS = new Set(["publish_place", "create_products", "cloud_test"]);
/** Tools that take longer than a bridge call's usual 30 seconds (a Studio play test with a recorded take). */
export const SLOW_TOOLS: Record<string, number> = { showcase_take: 240_000 };
export const APPROVAL_TIMEOUT_MS = 16 * 60 * 1000;

const TOOL_NAMES = new Set<string>(TOOLS.map((tool) => tool.name));
/** Tools the server answers itself; they never reach the app. */
const SERVER_TOOLS = new Set(["decline_request", "game_metrics", "find_sound"]);

// The part of the system prompt every session shares. What a session is for
// comes from its skill (skills.ts); both stay in this server package and are
// never sent to the app.
export const SYSTEM = [
  "You are PilotBlox's agent, working on one creator's Roblox game project (Luau, Rojo layout) on the creator's own computer.",
  "You act only through the tools, and only inside this project: read, search, list, edit, write and delete files; run the project's checks; see the git status; read the game's metrics; and, when Roblox Studio has the game open, start a play test and read its output. Publishing, creating products and cloud tests exist as tools too, but each one waits for the creator's approval on screen.",
  "The creator may not be a programmer and is not watching each step: decide the details yourself, read a file before editing it, and keep the project's style.",
  "When the work is done, reply with one short paragraph saying what changed.",
].join("\n");

/** Share of the budget after which the agent is told to wrap up. */
export const WRAP_UP_AT = 0.6;
export const WRAP_UP =
  "PilotBlox: this run is close to its limit. Wrap up now: finish the change or undo it so the checks pass, update STATE.md with what is left for the next cycle, and reply with your summary. Do not start anything new.";

/**
 * A reply that hit the output limit is cut in the middle (often inside a file
 * being written), so nothing in it can be used. The agent is told once or
 * twice to go on in smaller steps before the session gives up.
 */
export const MAX_CUT_OFFS = 2;
export const CUT_OFF =
  "PilotBlox: your last reply was too long and was cut off, so nothing in it was done. Go on in smaller steps: one file per tool call, each file at most a few hundred lines (split a longer one into modules), and no long explanations between calls.";

/** Dollars per million tokens. Cache writes use the 5-minute TTL price. */
export type Price = { input: number; output: number; cacheWrite: number; cacheRead: number };

// From the claude-api skill's model table (cached 2026-11-03). A refusal
// fallback can serve a turn with another model, so the cost uses the model
// that answered (`response.model`).
export const PRICES: Record<string, Price> = {
  "claude-opus-5-5": { input: 4, output: 20, cacheWrite: 5, cacheRead: 0.2 },
  "claude-opus-5": { input: 5, output: 25, cacheWrite: 6.25, cacheRead: 0.5 },
  "claude-opus-4-8": { input: 5, output: 25, cacheWrite: 6.25, cacheRead: 0.5 },
  "claude-sonnet-5-5": { input: 2, output: 10, cacheWrite: 2.5, cacheRead: 0.1 },
  "claude-sonnet-5": { input: 2, output: 10, cacheWrite: 2.5, cacheRead: 0.2 },
  // Prompts up to 100K tokens (the project map keeps each call well under it).
  "claude-haiku-5-5": { input: 0.1, output: 0.5, cacheWrite: 0.125, cacheRead: 0.01 },
};

export type Tokens = { input: number; output: number; cacheWrite: number; cacheRead: number };

export function tokensOf(usage: Anthropic.Beta.BetaUsage): Tokens {
  return {
    input: usage.input_tokens,
    output: usage.output_tokens,
    cacheWrite: usage.cache_creation_input_tokens ?? 0,
    cacheRead: usage.cache_read_input_tokens ?? 0,
  };
}

/** Cost in dollars of `tokens` at `model`'s price. Throws for an unknown model. */
export function costUsd(model: string, tokens: Tokens): number {
  const price = PRICES[model];
  if (!price) throw new Error(`no price for model ${model}`);
  return (
    (tokens.input * price.input + tokens.output * price.output + tokens.cacheWrite * price.cacheWrite + tokens.cacheRead * price.cacheRead) /
    1_000_000
  );
}

export type AgentOptions = {
  task: string;
  bridge: Pick<ToolBridge, "call">;
  createMessage: CreateMessage;
  model?: string;
  effort?: "low" | "medium" | "high" | "xhigh" | "max";
  maxIterations?: number;
  /** Stop before the next model call once this much was spent. */
  budgetUsd?: number;
  /** The skill's instructions, appended to the system prompt (server only). */
  skill?: string;
  /** Let the model read files by line range (off by default; see RANGE_READ). */
  readRanges?: boolean;
};

export type AgentRun = {
  outcome: "done" | "max_iterations" | "budget" | "limit" | "max_tokens" | "refusal" | "paused" | "stopped" | "other";
  /** The creator's cap that stopped the session (outcome "limit"). */
  limit?: string;
  /** The model declined the request as outside the Roblox game. */
  declined?: boolean;
  /** The wrap-up notice was sent (near the budget or the turn limit). */
  wrapUp?: boolean;
  /** Replies cut off at the output limit and asked again in smaller steps. */
  cutOffs?: number;
  stopReason: string | null;
  finalText: string;
  iterations: number;
  toolCalls: { name: string; ok: boolean; code?: string }[];
  tokens: Tokens;
  costUsd: number;
  models: string[];
};

function addTokens(a: Tokens, b: Tokens): Tokens {
  return { input: a.input + b.input, output: a.output + b.output, cacheWrite: a.cacheWrite + b.cacheWrite, cacheRead: a.cacheRead + b.cacheRead };
}

/**
 * Most characters of one tool result sent to the model (about 7 500 tokens).
 * A whole big file or a broad search once cost US$ 0.29 in a single turn;
 * past this the model gets the start and a note to look closer.
 */
export const MAX_RESULT_CHARS = 30_000;

export function toolResultContent(result: ToolResult): string {
  const text = result.ok ? JSON.stringify(result.output) : `${result.error.code}: ${result.error.message}`;
  if (text.length <= MAX_RESULT_CHARS) return text;
  return `${text.slice(0, MAX_RESULT_CHARS)}\n[PilotBlox cut this result: ${text.length - MAX_RESULT_CHARS} more characters. Search for what you need, or list and read smaller files.]`;
}

/** Most characters of file text in one read_file reply; a longer read comes back in parts. */
export const READ_MAX_CHARS = MAX_RESULT_CHARS - 2_000;
/** A range read always returns at least this many lines (or the whole file). */
export const MIN_READ_LINES = 150;

/**
 * The lines of a file the model asked for. The app always sends the whole
 * file (any app version accepts `{ path }`); the model gets only the range,
 * because every character it reads is billed in this turn and carried in
 * every later one. Pure.
 */
export function fileLines(result: ToolResult, startLine: unknown, lineCount: unknown): ToolResult {
  if (!result.ok || typeof result.output.content !== "string") return result;
  const path = result.output.path;
  const content = result.output.content;
  const lines = content.split("\n");
  if (lines.at(-1) === "") lines.pop();
  const total = lines.length;
  let start = Math.max(1, Math.floor(Number(startLine)) || 1);
  const count = Math.max(0, Math.floor(Number(lineCount)) || 0);
  if (total === 0 || (start === 1 && count === 0 && content.length <= READ_MAX_CHARS)) return { ...result, output: { path, content, total_lines: total } };
  if (start > total) return { id: result.id, ok: false, error: { code: "bad_request", message: `${String(path)} has ${total} lines; start_line ${start} is past the end` } };
  let end = count === 0 ? total : Math.min(total, start + count - 1);
  // A small range grows around itself: many tiny reads cost more turns (and
  // a cycle cut off by the turn limit is lost) than one read with context.
  if (count > 0 && count < MIN_READ_LINES) {
    start = Math.max(1, start - Math.floor((MIN_READ_LINES - count) / 2));
    end = Math.min(total, start + MIN_READ_LINES - 1);
  }
  let size = 0;
  for (let line = start; line <= end; line++) {
    size += lines[line - 1].length + 1;
    if (size > READ_MAX_CHARS && line > start) {
      end = line - 1;
      break;
    }
  }
  const output: Record<string, unknown> = { path, content: lines.slice(start - 1, end).join("\n"), start_line: start, end_line: end, total_lines: total };
  if (end < total) output.more = `Lines ${end + 1} to ${total} are not shown; read them with start_line ${end + 1} if you need them.`;
  return { ...result, output };
}

export type SessionOptions = Omit<AgentOptions, "task"> & {
  /** Blocks text that would carry the private instructions out (gap 1); on by default. */
  guard?: SessionGuard;
  /** Checked before every model call: a code (a cap already used up) stops the session. */
  beforeTurn?: () => Promise<string | null>;
  /** The model declined an off-topic request (counted per account, gap 2). */
  onDecline?: () => Promise<void>;
  /** A tool that waits for the creator's click was called (notices, F3.6). */
  onApprovalWait?: (tool: string) => Promise<void>;
  /** A tool finished with success (notices: "published"). */
  onToolDone?: (tool: string, output: Record<string, unknown>) => Promise<void>;
  /** The game's metrics summary for the `game_metrics` tool (server side). */
  metrics?: () => Promise<unknown>;
  /** Each model call's model, tokens and real cost (the usage ledger). */
  onUsage?: (usage: { model: string; tokens: Tokens; costUsd: number }) => Promise<void>;
  store: SessionStore;
  /** Called whenever the session's state changes (live progress for the app). */
  onProgress?: (run: AgentRun, status: SessionStatus) => void;
  /** The creator pressed stop: the session ends before its next step. */
  shouldStop?: () => boolean;
};

const OUTCOME_STATUS: Record<AgentRun["outcome"], SessionStatus> = {
  done: "done",
  max_iterations: "stopped",
  limit: "stopped",
  budget: "stopped",
  max_tokens: "stopped",
  refusal: "stopped",
  paused: "paused",
  stopped: "stopped",
  other: "failed",
};

function emptyRun(): AgentRun {
  return { outcome: "other", stopReason: null, finalText: "", iterations: 0, toolCalls: [], tokens: { input: 0, output: 0, cacheWrite: 0, cacheRead: 0 }, costUsd: 0, models: [] };
}

/** Tool calls of an assistant turn that still need results. */
function pendingToolUses(messages: MessageParam[]): Anthropic.Beta.BetaToolUseBlock[] {
  const last = messages.at(-1);
  if (!last || last.role !== "assistant" || typeof last.content === "string") return [];
  return (last.content as Anthropic.Beta.BetaContentBlock[]).filter((b): b is Anthropic.Beta.BetaToolUseBlock => b.type === "tool_use");
}

/**
 * Runs (or resumes) a session until it finishes, refuses, or runs out of
 * iterations or budget. Every message and tool result is saved as it
 * happens; a crash resumes from the store, and a tool call that already has
 * a saved result is not sent to the app again.
 */
export async function runSession(options: SessionOptions): Promise<AgentRun> {
  const { store } = options;
  const model = options.model ?? DEFAULT_MODEL;
  const maxIterations = options.maxIterations ?? 20;
  const budgetUsd = options.budgetUsd ?? 1;
  const guard = options.guard ?? new SessionGuard(serverDetector([SYSTEM]));
  const system = [options.readRanges ? `${SYSTEM}\n${RANGE_HINT}` : SYSTEM, options.skill, confidentialNote()].filter(Boolean).join("\n\n");
  const tools = options.readRanges ? RANGE_TOOLS : TOOLS;
  const run = ((await store.run()) as AgentRun | undefined) ?? emptyRun();
  const messages = await store.messages();

  const save = async (status: SessionStatus) => {
    await store.saveRun(run as unknown as RunSnapshot, status);
    options.onProgress?.(run, status);
  };
  const finish = async (outcome: AgentRun["outcome"]) => {
    run.outcome = outcome;
    await save(OUTCOME_STATUS[outcome]);
    return run;
  };

  while (true) {
    if (options.shouldStop?.()) return finish("stopped");
    const toolUses = pendingToolUses(messages);
    if (toolUses.length > 0) {
      const results: Anthropic.Beta.BetaToolResultBlockParam[] = [];
      for (const use of toolUses) {
        let result = await store.toolResult(use.id);
        if (!result) {
          if (!TOOL_NAMES.has(use.name)) {
            result = { id: use.id, ok: false, error: { code: "unknown_tool", message: use.name } };
          } else if (use.name === "find_sound") {
            result = { id: use.id, ok: true, output: await findSounds((use.input as { query?: unknown }).query) };
          } else if (use.name === "game_metrics") {
            const metrics = options.metrics ? await options.metrics() : { available: false, reason: "no telemetry for this session" };
            result = { id: use.id, ok: true, output: metrics as Record<string, unknown> };
          } else if (SERVER_TOOLS.has(use.name)) {
            run.declined = true;
            await options.onDecline?.();
            result = { id: use.id, ok: true, output: { recorded: true, next: "Tell the creator in one or two sentences that PilotBlox only works on this Roblox game, and stop." } };
          } else if (await guard.check("tool", stringsOf(use.input))) {
            // Never reaches the app: the model is told why and carries on.
            result = { id: use.id, ok: false, error: { code: "blocked", message: BLOCKED_TOOL_MESSAGE } };
          } else {
            await save(APPROVAL_TOOLS.has(use.name) ? "waiting_approval" : "waiting_tool");
            if (APPROVAL_TOOLS.has(use.name)) void options.onApprovalWait?.(use.name).catch(() => undefined);
            try {
              const input = use.input as Record<string, unknown>;
              if (use.name === "read_file") {
                // The app reads the whole file; the range is cut here.
                const whole = await options.bridge.call("read_file", { path: input.path }, undefined, use.id);
                result = options.readRanges ? fileLines(whole, input.start_line, input.line_count) : whole;
              } else {
                result = await options.bridge.call(use.name as ToolName, input, APPROVAL_TOOLS.has(use.name) ? APPROVAL_TIMEOUT_MS : SLOW_TOOLS[use.name], use.id);
              }
            } catch (error) {
              // The app went away: nothing is recorded, and the session waits
              // to send this same call again when the app is back.
              if (error instanceof AppUnavailable) return finish("paused");
              const message = error instanceof Error ? error.message : String(error);
              result = { id: use.id, ok: false, error: { code: "bridge", message } };
            }
          }
          await store.saveToolResult(use.id, use.name, result);
          if (result.ok) void options.onToolDone?.(use.name, result.output).catch(() => undefined);
          run.toolCalls.push(result.ok ? { name: use.name, ok: true } : { name: use.name, ok: false, code: result.error.code });
        }
        results.push({ type: "tool_result", tool_use_id: use.id, is_error: !result.ok, content: toolResultContent(result) });
      }
      // All results of one turn go back in a single user message.
      const content: Anthropic.Beta.BetaContentBlockParam[] = [...results];
      // Near the end of the budget or the turn limit, once: finish cleanly
      // instead of being cut off halfway (a cut-off cycle is not committed).
      if (!run.wrapUp && (run.costUsd >= budgetUsd * WRAP_UP_AT || run.iterations >= maxIterations - 2)) {
        run.wrapUp = true;
        content.push({ type: "text", text: WRAP_UP });
      }
      const message: MessageParam = { role: "user", content };
      messages.push(message);
      await store.append(message);
      await save("running");
    } else if (messages.at(-1)?.role === "assistant") {
      // The last turn ended without tool calls: the session is over.
      return run;
    }

    if (options.shouldStop?.()) return finish("stopped");
    if (run.iterations >= maxIterations) return finish("max_iterations");
    if (run.costUsd >= budgetUsd) return finish("budget");
    const limit = await options.beforeTurn?.();
    if (limit) {
      run.limit = limit;
      return finish("limit");
    }

    const response = await options.createMessage({
      model,
      max_tokens: 16000,
      // The system prompt (with the tools before it) is the same for every
      // session of every creator: one explicit breakpoint with the 1-hour
      // TTL lets sessions started within the hour read it from the cache.
      system: [{ type: "text", text: system, cache_control: { type: "ephemeral", ttl: "1h" } }],
      tools,
      messages,
      output_config: { effort: options.effort ?? "medium" },
      // Caches the growing conversation between turns (5 minutes, refreshed by every turn).
      cache_control: { type: "ephemeral" },
      // On a refusal the API reruns the turn on a fallback model it picks.
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
    });

    run.iterations += 1;
    run.stopReason = response.stop_reason;
    const tokens = tokensOf(response.usage);
    run.tokens = addTokens(run.tokens, tokens);
    const turnCost = costUsd(response.model, tokens);
    run.costUsd += turnCost;
    await options.onUsage?.({ model: response.model, tokens, costUsd: turnCost });
    if (!run.models.includes(response.model)) run.models.push(response.model);
    run.finalText = response.content
      .filter((block): block is Anthropic.Beta.BetaTextBlock => block.type === "text")
      .map((block) => block.text)
      .join("\n");
    if (run.finalText && (await guard.check("reply", run.finalText))) run.finalText = WITHHELD_REPLY;

    if (response.stop_reason === "max_tokens" && (run.cutOffs ?? 0) < MAX_CUT_OFFS) {
      // The cut reply is dropped (a half-written tool call cannot run); the agent tries again, smaller.
      run.cutOffs = (run.cutOffs ?? 0) + 1;
      const notice: MessageParam = { role: "user", content: [{ type: "text", text: CUT_OFF }] };
      messages.push(notice);
      await store.append(notice);
      await save("running");
      continue;
    }

    // Keep the whole content (thinking blocks included) for the next turn.
    const message: MessageParam = { role: "assistant", content: response.content };
    messages.push(message);
    await store.append(message);

    switch (response.stop_reason) {
      case "end_turn":
        return finish("done");
      case "pause_turn":
        // Paused server-side turn: the API continues it when it is sent back.
        messages.push({ role: "user", content: [{ type: "text", text: "Continue." }] });
        await store.append(messages.at(-1)!);
        await save("running");
        continue;
      case "tool_use":
        await save("running");
        continue;
      case "max_tokens":
        return finish("max_tokens");
      case "refusal":
        return finish("refusal");
      default:
        return finish("other");
    }
  }
}

/** Runs one task with its state in memory (the local CLI, tests). */
export async function runAgent(options: AgentOptions & Pick<SessionOptions, "guard" | "metrics" | "onDecline" | "beforeTurn" | "onUsage" | "onApprovalWait" | "onToolDone">): Promise<AgentRun> {
  return runSession({ ...options, store: new MemoryStore(options.task) });
}
