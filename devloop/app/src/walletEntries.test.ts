import { describe, expect, it } from "vitest";
import type { WalletEntry } from "./core";
import { groupEntries } from "./walletEntries";

const charge = (amountUsd: number, sessionId: string | null, extra: Partial<WalletEntry> = {}): WalletEntry => ({
  kind: "charge",
  amountUsd,
  balanceAfterUsd: 0,
  unpaidUsd: 0,
  sessionId,
  usage: "agent_turn",
  createdAt: "2026-11-22T10:00:00Z",
  ...extra,
});

describe("credit history", () => {
  it("one line per agent run, with where it was spent", () => {
    const lines = groupEntries([
      charge(-0.03, "s2", { sessionKind: "fix", projectId: "p1" }),
      charge(-0.07, "s2", { sessionKind: "fix", projectId: "p1" }),
      charge(-0.21, "s1", { sessionKind: "first_build", projectId: "p1" }),
      charge(-0.5, null, { usage: "idea" }),
      { ...charge(10, null), kind: "topup", usage: null },
    ]);
    expect(lines.map((l) => [l.stage, l.what, l.calls, Math.round(l.amountUsd * 100)])).toEqual([
      ["test", "fix", 2, -10],
      ["build", "first_build", 1, -21],
      ["idea", "idea", 1, -50],
      [null, null, 1, 1000],
    ]);
  });

  it("a run split by another entry stays two lines", () => {
    const lines = groupEntries([charge(-0.1, "s1", { sessionKind: "cycle" }), charge(-0.2, "s2", { sessionKind: "cycle" }), charge(-0.1, "s1", { sessionKind: "cycle" })]);
    expect(lines).toHaveLength(3);
  });
});
