// Skills: the product's working instructions, kept only on the server
// (`server/skills/*.md`). Each session has a kind, the kind picks the skill,
// and the skill is never sent to the app or stored in the session's messages.
// The app sends only the kind and the creator's own words.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

export const SKILLS_DIR = resolve(import.meta.dirname, "../skills");
const KNOWLEDGE_DIR = resolve(import.meta.dirname, "../knowledge");

/** What a session is for. `cycle` is the default and the only kind old app versions send. */
export const SESSION_KINDS = ["cycle", "first_build", "launch_prepare", "analysis", "fix", "board_check", "card", "showcase_study"] as const;
export type SessionKind = (typeof SESSION_KINDS)[number];

/** Each kind's own instructions, and whether it writes game code (and so gets the craft notes). */
const PARTS: Record<SessionKind, { file: string; craft: boolean }> = {
  cycle: { file: "cycle.md", craft: true },
  first_build: { file: "first-build.md", craft: true },
  launch_prepare: { file: "launch-prepare.md", craft: false },
  analysis: { file: "analysis.md", craft: false },
  fix: { file: "fix.md", craft: true },
  // The improvement board (Grow): a check that fills the backlog, and one card done at a time.
  board_check: { file: "board-check.md", craft: true },
  card: { file: "card.md", craft: true },
  // The scenes PilotBlox records for TikTok clips (pilotblox/showcase.luau and stage.server.luau).
  showcase_study: { file: "showcase-study.md", craft: true },
};

/**
 * Model calls one session may make. A first build writes a plan and several
 * files, one per call, so it gets more room; the session's budget still caps
 * what it costs.
 */
export const MAX_ITERATIONS: Record<SessionKind, number> = { cycle: 20, first_build: 40, launch_prepare: 20, analysis: 12, fix: 20, board_check: 20, card: 25, showcase_study: 40 };

/** The kind a request names; anything else (or nothing) is a plain work cycle. */
export function sessionKind(raw: unknown): SessionKind {
  return (SESSION_KINDS as readonly unknown[]).includes(raw) ? (raw as SessionKind) : "cycle";
}

const cache = new Map<string, string>();

/** The instructions of one kind of session: its own skill, the rules of every run, then the craft notes. */
export function loadSkill(kind: SessionKind = "cycle", dir = SKILLS_DIR): string {
  const key = `${dir}:${kind}`;
  const cached = cache.get(key);
  if (cached) return cached;
  const part = PARTS[kind];
  const texts = [readFileSync(resolve(dir, part.file), "utf8"), readFileSync(resolve(dir, "base.md"), "utf8")];
  if (part.craft) texts.push(readFileSync(resolve(KNOWLEDGE_DIR, "ROBLOX_CRAFT.md"), "utf8"));
  const text = texts.map((t) => t.trim()).join("\n\n");
  cache.set(key, text);
  return text;
}

/** Market notes older than this are stale: ideas would be aimed at last month's Roblox. */
export const MARKET_MAX_AGE_DAYS = 30;

/** When the market notes behind the ideas were last updated (their `updated:` line), and whether that is too long ago. */
export function marketAge(now = new Date(), dir = KNOWLEDGE_DIR): { updated: string | null; days: number | null; stale: boolean } {
  const updated = /^updated:\s*(\d{4}-\d{2}-\d{2})\s*$/m.exec(readFileSync(resolve(dir, "MARKET.md"), "utf8"))?.[1] ?? null;
  if (!updated) return { updated: null, days: null, stale: true };
  const days = Math.floor((now.getTime() - Date.parse(`${updated}T00:00:00Z`)) / 86_400_000);
  return { updated, days, stale: days > MARKET_MAX_AGE_DAYS };
}

/** The commit message for a finished cycle: the task's first line, then the agent's summary. */
export function commitMessage(task: string, summary: string): string {
  const firstLine = task.split("\n")[0].trim();
  const title = firstLine.length > 72 ? `${firstLine.slice(0, 69)}...` : firstLine;
  const body = summary.trim().slice(0, 1500);
  return body ? `PilotBlox: ${title}\n\n${body}` : `PilotBlox: ${title}`;
}
