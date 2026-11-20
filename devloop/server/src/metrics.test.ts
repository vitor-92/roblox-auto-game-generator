import { describe, expect, it } from "vitest";
import { summarize, type MetricDay } from "./metrics.js";

const day = (date: string, sums: Record<string, number>, maxes: Record<string, number> = {}, errors: Record<string, number> = {}): MetricDay => ({ day: date, sums, maxes, errors });

// Synthetic week with known answers.
const DAYS: MetricDay[] = [
  // Before the range: needed for D1 on the 10th and D7 on the 16th.
  day("2026-11-09", { dau: 10, new_players: 10, sessions: 12 }),
  day("2026-11-10", { dau: 14, new_players: 8, d1_return: 4, sessions: 20, session_seconds: 20 * 300, robux: 50, robux_p111: 50 }, { players_max: 6 }),
  day("2026-11-11", { dau: 9, new_players: 5, d1_return: 2, sessions: 10, session_seconds: 10 * 600, errors: 3, errors_v12: 3 }, { players_max: 4 }, { "Fish:12: nil": 3 }),
  day("2026-11-16", { dau: 7, new_players: 2, d7_return: 3, sessions: 7, session_seconds: 7 * 120, robux: 75, robux_p111: 25, robux_p222: 50, errors: 1, errors_v13: 1 }, {}, { "Fish:12: nil": 1 }),
  day("2026-11-17", {
    dau: 6,
    sessions: 6,
    funnel__tutorial__01_start: 6,
    funnel__tutorial__02_first_catch: 3,
    funnel__tutorial__03_sell: 1,
    bait_bought: 4,
    coins_spent_sum: 900,
  }),
];

describe("aggregations", () => {
  const s = summarize(DAYS, "2026-11-10", "2026-11-17");

  it("players, sessions and session length per day", () => {
    expect(s.days.map((d) => [d.day, d.players, d.newPlayers, d.sessions, d.sessionMinutes, d.playersMax])).toEqual([
      ["2026-11-10", 14, 8, 20, 5, 6],
      ["2026-11-11", 9, 5, 10, 10, 4],
      ["2026-11-16", 7, 2, 7, 2, 0],
      ["2026-11-17", 6, 0, 6, null, 0],
    ]);
    // 9 days before the range are not counted.
    expect(s.totals).toEqual({ players: 36, newPlayers: 15, sessions: 43, sessionMinutes: round((6000 + 6000 + 840) / 43 / 60), robux: 125, errors: 4 });
  });

  it("retention D1 and D7 from new players one and seven days before", () => {
    expect(s.days[0].d1).toBe(0.4); // 4 of the 10 new on the 9th
    expect(s.days[1].d1).toBe(0.25); // 2 of the 8 new on the 10th
    expect(s.days[2].d7).toBe(0.3); // 3 of the 10 new on the 9th (seven days before the 16th)
    expect(s.days[2].d1).toBeNull(); // no data on the 15th
    // The 17th had none of the 16th's 2 new players back: a real 0, which counts.
    expect(s.days[3]).toMatchObject({ d1: 0, d7: 0 });
    expect(s.retention).toEqual({ d1: 0.217, d7: 0.15 });
  });

  it("funnel steps in order with conversion from the first step", () => {
    expect(s.funnels).toEqual([
      {
        name: "tutorial",
        steps: [
          { index: 1, step: "start", count: 6, ofFirst: 1 },
          { index: 2, step: "first_catch", count: 3, ofFirst: 0.5 },
          { index: 3, step: "sell", count: 1, ofFirst: 0.167 },
        ],
      },
    ]);
  });

  it("Robux per product, errors per version and the top errors", () => {
    expect(s.robuxByProduct).toEqual([
      { productId: "111", robux: 75 },
      { productId: "222", robux: 50 },
    ]);
    expect(s.errorsByVersion).toEqual([
      { version: "13", errors: 1 },
      { version: "12", errors: 3 },
    ]);
    expect(s.topErrors).toEqual([{ message: "Fish:12: nil", count: 4 }]);
  });

  it("custom events are listed; built-in counters and *_sum totals are not", () => {
    expect(s.events).toEqual([{ name: "bait_bought", count: 4 }]);
  });

  it("an empty range gives zeros and nulls, not errors", () => {
    const empty = summarize([], "2026-11-01", "2026-11-07");
    expect(empty.totals).toEqual({ players: 0, newPlayers: 0, sessions: 0, sessionMinutes: null, robux: 0, errors: 0 });
    expect(empty.retention).toEqual({ d1: null, d7: null });
  });
});

function round(n: number) {
  return Math.round(n * 10) / 10;
}
