import { afterEach, describe, expect, it } from "vitest";
import { Notifier } from "./alerts.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { summarize } from "./metrics.js";
import { testDb } from "./testdb.js";
import { judgeVersion, LiveWatch } from "./watch.js";

const v = (version: number, sessions: number, errors: number, minutes: number | null) => ({ version, sessions, errors, sessionMinutes: minutes, errorsPerSession: sessions ? Math.round((errors / sessions) * 1000) / 1000 : null });

describe("judging a new version", () => {
  it("waits for players, then compares errors and session length with the version before", () => {
    expect(judgeVersion(v(24, 5, 5, 3), v(23, 200, 2, 10)).verdict).toBe("wait");
    expect(judgeVersion(v(24, 50, 1, 10), undefined)).toMatchObject({ verdict: "ok", reason: expect.stringContaining("no previous") });
    expect(judgeVersion(v(24, 50, 10, 10), v(23, 200, 4, 10))).toMatchObject({ verdict: "worse", reason: "errors per session went from 0.02 to 0.2" });
    expect(judgeVersion(v(24, 50, 1, 5), v(23, 200, 4, 10))).toMatchObject({ verdict: "worse", reason: expect.stringContaining("shorter") });
    expect(judgeVersion(v(24, 50, 2, 9.5), v(23, 200, 4, 10)).verdict).toBe("ok");
  });

  it("per-version numbers come from the kit's counters", () => {
    const s = summarize([{ day: "2026-11-20", sums: { sessions_v24: 40, session_seconds_v24: 40 * 300, errors_v24: 8, sessions_v23: 100, errors_v23: 1 }, maxes: {}, errors: {} }], "2026-11-20", "2026-11-20");
    expect(s.versions).toEqual([
      { version: 24, sessions: 40, sessionMinutes: 5, errors: 8, errorsPerSession: 0.2 },
      { version: 23, sessions: 100, sessionMinutes: null, errors: 1, errorsPerSession: 0.01 },
    ]);
    expect(s.events).toEqual([]);
  });
});

let db: Db | undefined;
afterEach(async () => {
  await db?.close();
  db = undefined;
});

describe("live watch", () => {
  it("rolls back a worse version through the app, notices the creator, and handles a refusal", async () => {
    db = await testDb();
    await migrate(db);
    const [account] = await db.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('w@devloop.test') RETURNING id");
    const [device] = await db.query<{ id: string }>("INSERT INTO devices (account_id, name, refresh_hash) VALUES ($1, 'PC', 'x') RETURNING id", [account.id]);
    const project = "c".repeat(32);
    const [game] = await db.query<{ id: string }>("INSERT INTO telemetry_projects (account_id, project_id, name, token_hash, token_hint) VALUES ($1, $2, 'Fish', 'h', 'abcd') RETURNING id", [account.id, project]);
    const calls: { tool: ToolName; input: Record<string, unknown> }[] = [];
    let answer: ToolResult = { id: "x", ok: true, output: { version_number: 26, live: true } };
    const bridge = { call: async (tool: ToolName, input: Record<string, unknown>) => (calls.push({ tool, input }), answer) };
    const notifier = new Notifier(db);
    let now = new Date("2026-11-20T12:00:00Z");
    const watch = new LiveWatch({ db, notifier, bridgeFor: () => bridge, now: () => now });

    // Version 23 was live before; 24 goes live and gets worse.
    await watch.start(account.id, device.id, project, 23);
    await db.query("UPDATE live_watches SET status = 'ok'");
    await watch.start(account.id, device.id, project, 24);
    expect(await watch.tick()).toEqual([]); // no data yet: keeps watching
    await db.query("INSERT INTO metric_days (telemetry_id, day, sums) VALUES ($1, '2026-11-20', $2)", [game.id, JSON.stringify({ sessions_v23: 200, errors_v23: 2, sessions_v24: 40, errors_v24: 12 })]);
    now = new Date("2026-11-20T13:00:00Z");
    expect(await watch.tick()).toEqual([{ id: expect.any(String), status: "rolled_back", reason: "errors per session went from 0.01 to 0.3" }]);
    expect(calls).toEqual([{ tool: "rollback_live", input: { projectId: project, version: 23, reason: "errors per session went from 0.01 to 0.3" } }]);
    const notices = await notifier.list(account.id);
    expect(notices.notifications[0]).toMatchObject({ kind: "rolled_back", params: { game: "Fish", version: 24, previous: 23 } });
    expect(await watch.tick()).toEqual([]); // judged once

    // Next time the creator declines the rollback in the app.
    answer = { id: "x", ok: false, error: { code: "declined", message: "no" } };
    await watch.start(account.id, device.id, project, 25);
    await db.query("UPDATE metric_days SET sums = sums || $2::jsonb WHERE telemetry_id = $1", [game.id, JSON.stringify({ sessions_v25: 30, errors_v25: 9 })]);
    const failed = await watch.tick();
    expect(failed[0]).toMatchObject({ status: "rollback_failed" });
    expect((await notifier.list(account.id)).notifications[0]).toMatchObject({ kind: "version_worse" });

    // A version that stays fine stops being watched when the window ends.
    answer = { id: "x", ok: true, output: {} };
    await watch.start(account.id, device.id, project, 27);
    now = new Date("2026-11-20T17:00:00Z");
    const done = await watch.tick();
    expect(done).toEqual([{ id: expect.any(String), status: "ok", reason: expect.stringContaining("fewer than") }]);
  });
});
