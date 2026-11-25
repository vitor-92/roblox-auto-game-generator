// Runs on the creator's own Claude account (decision 13, reopened 2026-11-22).
//
// The app runs the official `claude` program the creator installed and signed
// in to, in the game's folder. Claude Code gets the instructions from here and
// PilotBlox's tools through a local MCP server in the app; the model's usage
// comes out of the creator's own Claude plan, so no credit is charged. This
// server still owns the session: it checks the plan, hands out the
// instructions, records the progress the app reports, answers the tools only
// it can answer (metrics, decline) and commits the run at the end.
import { SYSTEM, TOOLS, type AgentRun } from "./agent.js";
import { loadSkill, MAX_ITERATIONS, type SessionKind } from "./skills.js";

/** Which of the creator's AI programs runs the agent. */
export type OwnProvider = "claude" | "codex";

export function ownProvider(raw: unknown): OwnProvider {
  return raw === "codex" ? "codex" : "claude";
}

/** Tells the model how this mode differs from a server run. */
export const OWN_NOTE = [
  "This run uses the creator's own Claude account, through Claude Code on the creator's computer.",
  "Your tools are PilotBlox's, listed with the prefix `mcp__pilotblox__` (so `read_file` here is `mcp__pilotblox__read_file`); there are no others, so do not look for a shell or other file tools.",
].join("\n");

/** The same for Codex: its local folder is an empty scratch folder, so only the pilotblox tools reach the game. */
export const OWN_NOTE_CODEX = [
  "This run uses the creator's own ChatGPT account, through Codex on the creator's computer.",
  "The game project is reached only through the tools of the `pilotblox` MCP server (read_file, write_file, edit_file, list_dir, search_text, run_checks and the others listed). Codex's local working folder is an empty scratch folder, and its read-only sandbox does not apply to the pilotblox tools: `write_file` and `edit_file` change the real project.",
  "Never use apply_patch, a shell or any other built-in tool; they do not reach the project.",
].join("\n");

/**
 * Turns allowed per kind of run: four times the server's. Claude Code counts
 * its own bookkeeping as turns, and the turns come out of the creator's plan,
 * not our credits; a roadmap step like a shop took more than twice as many.
 */
export function ownMaxTurns(kind: SessionKind): number {
  return MAX_ITERATIONS[kind] * 4;
}

/** What Claude Code is told for one run: the shared rules, this mode's note and the run's skill. */
export function ownSystem(kind: SessionKind, provider: OwnProvider = "claude"): string {
  return [SYSTEM, provider === "codex" ? OWN_NOTE_CODEX : OWN_NOTE, loadSkill(kind)].join("\n\n");
}

export type OwnTool = { name: string; description: string; inputSchema: unknown };

/** The tools the app's MCP server offers, from the same list the server's agent uses. */
export function ownTools(): OwnTool[] {
  return TOOLS.map((tool) => ({ name: tool.name, description: tool.description ?? "", inputSchema: tool.input_schema }));
}

const TOOL_NAMES = new Set(TOOLS.map((tool) => tool.name));
/** Tools this server answers itself for a run on the creator's account. */
export const OWN_SERVER_TOOLS = new Set(["game_metrics", "decline_request", "find_sound"]);

export const MAX_REPORTED_CALLS = 500;
export const MAX_FINAL_TEXT = 8_000;

export type OwnReport = {
  iterations: number;
  toolCalls: { name: string; ok: boolean; code?: string; path?: string }[];
  finalText: string;
};

const short = (value: unknown, max: number) => (typeof value === "string" ? value.slice(0, max) : undefined);

/** The progress the app reports, checked and capped: it comes from the creator's computer. */
export function parseOwnReport(body: unknown): OwnReport {
  const b = (body && typeof body === "object" ? body : {}) as Record<string, unknown>;
  const iterations = Number.isInteger(b.iterations) && (b.iterations as number) >= 0 ? Math.min(b.iterations as number, 10_000) : 0;
  const calls = Array.isArray(b.toolCalls) ? b.toolCalls.slice(0, MAX_REPORTED_CALLS) : [];
  const toolCalls = calls.flatMap((raw) => {
    if (!raw || typeof raw !== "object") return [];
    const c = raw as Record<string, unknown>;
    const name = typeof c.name === "string" ? c.name.replace(/^mcp__pilotblox__/, "") : "";
    if (!TOOL_NAMES.has(name)) return [];
    const call: OwnReport["toolCalls"][number] = { name, ok: c.ok === true };
    const code = short(c.code, 40);
    if (!call.ok && code && /^[a-z_]+$/.test(code)) call.code = code;
    const path = short(c.path, 200);
    if (path) call.path = path;
    return [call];
  });
  return { iterations, toolCalls, finalText: short(b.finalText, MAX_FINAL_TEXT) ?? "" };
}

export const OWN_OUTCOMES = ["done", "failed", "stopped", "claude_limit", "codex_limit", "max_turns"] as const;
export type OwnOutcome = (typeof OWN_OUTCOMES)[number];

/** How the run ended, as the app saw it. */
export function parseOwnOutcome(raw: unknown): OwnOutcome {
  return OWN_OUTCOMES.includes(raw as OwnOutcome) ? (raw as OwnOutcome) : "failed";
}

/** The run snapshot and session status for an ending. */
export function ownEnding(outcome: OwnOutcome): { status: "done" | "failed" | "stopped"; run: Pick<AgentRun, "outcome"> & { limit?: string } } {
  switch (outcome) {
    case "done":
      return { status: "done", run: { outcome: "done" } };
    case "stopped":
      return { status: "stopped", run: { outcome: "stopped" } };
    case "claude_limit":
    case "codex_limit":
      return { status: "stopped", run: { outcome: "limit", limit: outcome } };
    case "max_turns":
      return { status: "stopped", run: { outcome: "max_iterations" } };
    default:
      return { status: "failed", run: { outcome: "other" } };
  }
}

/** An own-account run that has not reported for this long is treated as gone (app closed or crashed). */
export const OWN_SILENT_MS = 5 * 60 * 1000;
/** Stop on an own-account run silent this long ends it at once: its app is gone and would never hear the stop. */
export const OWN_STOP_SILENT_MS = 60 * 1000;
