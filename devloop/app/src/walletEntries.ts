import type { SessionKind, WalletEntry } from "./core";

/** The step of the journey where credit was spent. */
export type SpendStage = "idea" | "build" | "test" | "launch" | "grow";

/** A line of the history: one entry, or every charge of one agent run added up. */
export type EntryLine = WalletEntry & { calls: number; stage: SpendStage | null; what: SessionKind | "idea" | "image" | null };

const STAGE_OF: Record<SessionKind, SpendStage> = {
  first_build: "build",
  cycle: "build",
  fix: "test",
  launch_prepare: "launch",
  analysis: "grow",
  board_check: "grow",
  showcase_study: "grow",
  card: "grow",
};

function where(entry: WalletEntry): Pick<EntryLine, "stage" | "what"> {
  if (entry.kind !== "charge") return { stage: null, what: null };
  if (entry.usage === "idea") return { stage: "idea", what: "idea" };
  if (entry.usage === "image") return { stage: "launch", what: "image" };
  if (entry.sessionKind) return { stage: STAGE_OF[entry.sessionKind] ?? "build", what: entry.sessionKind };
  return { stage: null, what: null };
}

/**
 * Newest first, as the server sends them. An agent run charges once per AI
 * call; its charges in a row become one line (the newest time, the sum).
 */
export function groupEntries(entries: WalletEntry[]): EntryLine[] {
  const lines: EntryLine[] = [];
  for (const entry of entries) {
    const last = lines[lines.length - 1];
    if (last && entry.kind === "charge" && last.kind === "charge" && entry.sessionId && last.sessionId === entry.sessionId) {
      last.amountUsd += entry.amountUsd;
      last.unpaidUsd += entry.unpaidUsd;
      last.calls += 1;
      continue;
    }
    lines.push({ ...entry, calls: 1, ...where(entry) });
  }
  return lines;
}
