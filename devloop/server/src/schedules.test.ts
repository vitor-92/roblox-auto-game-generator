import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { CATCH_UP_MINUTES, isDue, localTime, SCHEDULED_TASKS, Scheduler, ScheduleStore, validateSchedule } from "./schedules.js";
import { testDb } from "./testdb.js";

const nightly = { weekday: null, hour: 2, minute: 30, timezone: "America/Sao_Paulo", enabled: true };
// 02:30 in São Paulo (UTC-3) is 05:30 UTC.
const at = (iso: string) => new Date(iso);

describe("when a schedule is due", () => {
  it("reads the creator's clock, not the server's", () => {
    expect(localTime(at("2026-11-20T05:30:00Z"), "America/Sao_Paulo")).toEqual({ date: "2026-11-20", minutes: 150, weekday: 5 });
    expect(localTime(at("2026-11-20T01:00:00Z"), "Asia/Shanghai")).toMatchObject({ date: "2026-11-20", minutes: 9 * 60 });
  });

  it("runs once a day, from its time to the catch-up window", () => {
    expect(isDue(nightly, at("2026-11-20T05:29:00Z"), null)).toBe(false);
    expect(isDue(nightly, at("2026-11-20T05:30:00Z"), null)).toBe(true);
    expect(isDue(nightly, at("2026-11-20T07:00:00Z"), null)).toBe(true);
    expect(isDue(nightly, new Date(at("2026-11-20T05:30:00Z").getTime() + (CATCH_UP_MINUTES + 1) * 60_000), null)).toBe(false);
    // Already came due today (started or missed): not again until tomorrow.
    expect(isDue(nightly, at("2026-11-20T06:00:00Z"), at("2026-11-20T05:31:00Z"))).toBe(false);
    expect(isDue(nightly, at("2026-11-21T05:31:00Z"), at("2026-11-20T05:31:00Z"))).toBe(true);
    expect(isDue({ ...nightly, enabled: false }, at("2026-11-20T05:30:00Z"), null)).toBe(false);
  });

  it("a weekly analysis only on its weekday", () => {
    const monday = { ...nightly, weekday: 1, hour: 9, minute: 0 };
    expect(isDue(monday, at("2026-11-23T12:00:00Z"), null)).toBe(true); // Monday 09:00 in São Paulo
    expect(isDue(monday, at("2026-11-24T12:00:00Z"), null)).toBe(false);
  });

  it("validates what the app sends", () => {
    const ok = { projectId: "a".repeat(32), projectName: "Bait Buddy", kind: "cycle", hour: 2, minute: 30, timezone: "America/Sao_Paulo" };
    expect(validateSchedule(ok)).toEqual({ ...ok, weekday: null, enabled: true });
    expect(validateSchedule({ ...ok, projectId: "C:\\games\\x" })).toMatch(/projectId/);
    expect(validateSchedule({ ...ok, hour: 24 })).toMatch(/time of day/);
    expect(validateSchedule({ ...ok, timezone: "Mars/Olympus" })).toMatch(/timezone/);
    expect(validateSchedule({ ...ok, kind: "analysis" })).toMatch(/weekday/);
    expect(validateSchedule({ ...ok, weekday: 3 })).toMatch(/every day/);
    expect(validateSchedule({ ...ok, kind: "analysis", weekday: 1 })).toMatchObject({ kind: "analysis", weekday: 1 });
  });
});

let db: Db;
let server: Server;
afterEach(async () => {
  // The pure tests open neither.
  if (server) await new Promise((done) => server.close(done));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

describe("scheduler", () => {
  it("starts a session in the right game, records missed runs, and the creator sees both", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "schedule-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const connected = new Set<string>();
    const calls: string[] = [];
    const bridge = {
      call: async (tool: ToolName, input: Record<string, unknown>): Promise<ToolResult> => {
        calls.push(`${tool} ${JSON.stringify(input)}`);
        if (tool === "select_project" && input.projectId !== "b".repeat(32)) return { id: "x", ok: false, error: { code: "unknown_project", message: "no such project here" } };
        return { id: "x", ok: true, output: {} };
      },
    };
    const tasks: string[] = [];
    const manager = new SessionManager({
      db,
      bridgeFor: (deviceId) => (connected.has(deviceId) ? bridge : undefined),
      createMessage: async (params) => {
        tasks.push(String(params.messages[0].content));
        return { id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason: "end_turn", content: [{ type: "text", text: "done" }], usage: { input_tokens: 10, output_tokens: 1, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } } as unknown as Anthropic.Beta.BetaMessage;
      },
      requireRojo: false, spendCapUsd: 10,
    });
    server = createServer(app({ version: "t", db, auth, manager }));
    await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const http = async (method: string, path: string, token?: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    await http("POST", "/auth/start", undefined, { email: "night@devloop.test" });
    const me = (await http("POST", "/auth/verify", undefined, { email: "night@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true })).body;

    const base_ = { projectName: "Bait Buddy", kind: "cycle", hour: 2, minute: 30, timezone: "America/Sao_Paulo" };
    expect((await http("POST", "/schedules", me.accessToken, { ...base_, projectId: "nope" })).body.error).toBe("invalid_schedule");
    const good = (await http("POST", "/schedules", me.accessToken, { ...base_, projectId: "b".repeat(32) })).body.id;
    const gone = (await http("POST", "/schedules", me.accessToken, { ...base_, projectName: "Old game", projectId: "c".repeat(32) })).body.id;
    const analysis = (await http("POST", "/schedules", me.accessToken, { ...base_, projectId: "b".repeat(32), kind: "analysis", weekday: 1, hour: 9, minute: 0 })).body.id;

    let now = at("2026-11-20T05:35:00Z"); // Friday 02:35 in São Paulo
    const store = new ScheduleStore(db);
    const scheduler = new Scheduler({ store, manager, bridgeFor: (deviceId) => (connected.has(deviceId) ? bridge : undefined), now: () => now });

    // The computer is off: both nightly schedules are missed, the Monday one is not due.
    const first = await scheduler.tick();
    expect(first).toHaveLength(2);
    expect(first).toContainEqual({ id: good, status: "missed", code: "app_not_connected" });
    expect(first).toContainEqual({ id: gone, status: "missed", code: "app_not_connected" });
    expect(await scheduler.tick()).toEqual([]);

    // Next night the app is open: the right game is opened and a session starts; the deleted game is refused by the app.
    connected.add(me.deviceId);
    now = at("2026-11-21T05:40:00Z");
    const results = await scheduler.tick();
    expect(results).toContainEqual({ id: good, status: "started", code: null });
    expect(results).toContainEqual({ id: gone, status: "refused", code: "unknown_project" });
    expect(calls.filter((c) => c.startsWith("select_project"))).toHaveLength(2);
    const listed = (await http("GET", "/schedules", me.accessToken)).body.schedules as { id: string; lastRun: { status: string; sessionId: string | null } }[];
    const started = listed.find((s) => s.id === good)!.lastRun;
    expect(started.status).toBe("started");
    await manager.settled(started.sessionId!);
    expect(tasks[0]).toBe(SCHEDULED_TASKS.cycle);
    // The weekly analysis asks for its own kind of session, with its own instructions.
    expect(SCHEDULED_TASKS.analysis).not.toMatch(/STATE\.md|report/);
    expect(listed.find((s) => s.id === analysis)!.lastRun).toBeNull();
    expect(JSON.stringify(listed)).not.toContain("accountId");

    expect((await http("DELETE", `/schedules/${gone}`, me.accessToken)).status).toBe(200);
    expect((await http("GET", "/schedules", me.accessToken)).body.schedules).toHaveLength(2);
  });
});
