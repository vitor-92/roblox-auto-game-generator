import type Anthropic from "@anthropic-ai/sdk";
import { afterEach, describe, expect, it } from "vitest";
import { runAgent } from "./agent.js";
import { migrate, type Db } from "./db.js";
import { checks, gameMetrics, loadRules } from "./gamemetrics.js";
import { summarize } from "./metrics.js";
import { testDb } from "./testdb.js";

const rules = loadRules();

describe("metrics against the decision rules", () => {
  it("grades each number against its minimum and goal", () => {
    const day = (d: string, sums: Record<string, number>) => ({ day: d, sums, maxes: {}, errors: {} });
    const s = summarize(
      [
        day("2026-11-19", { dau: 100, new_players: 100, sessions: 150, session_seconds: 150 * 600, errors: 30 }),
        day("2026-11-20", { dau: 80, new_players: 50, d1_return: 10, sessions: 120, session_seconds: 120 * 600 }),
      ],
      "2026-11-19",
      "2026-11-20",
    );
    const result = checks(s, rules);
    expect(result.enoughData).toBe(270 >= rules.minSessions);
    const by = Object.fromEntries(result.checks.map((c) => [c.metric, c]));
    expect(by.d1_retention).toMatchObject({ value: 0.1, status: 0.1 >= rules.minimum.d1 ? "ok" : "below_minimum" });
    expect(by.d7_retention.status).toBe("no_data");
    expect(by.session_minutes).toMatchObject({ value: 10, status: 10 >= rules.goal.sessionMinutes ? "goal_met" : 10 >= rules.minimum.sessionMinutes ? "ok" : "below_minimum" });
    expect(by.errors_per_session).toMatchObject({ value: 0.111, status: 0.111 > rules.maxErrorsPerSession ? "too_high" : "ok" });
  });
});

let db: Db | undefined;
afterEach(async () => {
  await db?.close();
  db = undefined;
});

describe("game_metrics for the agent", () => {
  it("says why there are no numbers, then gives them once telemetry has data", async () => {
    db = await testDb();
    await migrate(db);
    const [account] = await db.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('m@devloop.test') RETURNING id");
    const project = "e".repeat(32);
    expect(await gameMetrics(db, account.id, null)).toMatchObject({ available: false });
    expect(await gameMetrics(db, account.id, project)).toMatchObject({ available: false, reason: expect.stringContaining("telemetry is off") });
    const [game] = await db.query<{ id: string }>(
      "INSERT INTO telemetry_projects (account_id, project_id, name, token_hash, token_hint) VALUES ($1, $2, 'Fish', 'h', 'abcd') RETURNING id",
      [account.id, project],
    );
    expect(await gameMetrics(db, account.id, project)).toMatchObject({ available: false, reason: expect.stringContaining("no data") });
    const today = new Date().toISOString().slice(0, 10);
    await db.query("INSERT INTO metric_days (telemetry_id, day, sums) VALUES ($1, $2, $3)", [game.id, today, JSON.stringify({ dau: 12, new_players: 12, sessions: 15, session_seconds: 15 * 300 })]);
    const metrics = await gameMetrics(db, account.id, project);
    expect(metrics).toMatchObject({ available: true, totals: { players: 12, sessions: 15, sessionMinutes: 5 }, enoughData: false });
    expect((metrics as { note?: string }).note).toContain("early signals");
  });

  it("the agent can ask for them; the call never reaches the app", async () => {
    const reached: string[] = [];
    const turns = [
      { stop_reason: "tool_use", content: [{ type: "tool_use", id: "m1", name: "game_metrics", input: {} }] },
      { stop_reason: "end_turn", content: [{ type: "text", text: "D1 is 10%." }] },
    ];
    const seen: string[] = [];
    const run = await runAgent({
      task: "analyse the data",
      bridge: { call: async (tool) => (reached.push(tool), { id: "x", ok: true, output: {} }) },
      createMessage: async (params) => {
        for (const m of params.messages) if (Array.isArray(m.content)) for (const b of m.content as unknown as { type: string; content?: string }[]) if (b.type === "tool_result") seen.push(String(b.content));
        const next = turns.shift()!;
        return { id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", usage: { input_tokens: 10, output_tokens: 5, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 }, ...next } as unknown as Anthropic.Beta.BetaMessage;
      },
      metrics: async () => ({ available: true, retention: { d1: 0.1 } }),
    });
    expect(run.outcome).toBe("done");
    expect(reached).toEqual([]);
    expect(seen[0]).toContain('"d1":0.1');
  });
});
