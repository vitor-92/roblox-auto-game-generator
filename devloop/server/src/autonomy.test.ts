import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import type { CreateMessage } from "./agent.js";
import { Auth } from "./auth.js";
import { Autonomy, autonomousTask, failedSteps } from "./autonomy.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { testDb } from "./testdb.js";

type Block = Record<string, unknown>;
const reply = (stop_reason: string, content: Block[]) =>
  ({
    id: "m",
    type: "message",
    role: "assistant",
    model: "claude-opus-5-5",
    stop_reason,
    content,
    usage: { input_tokens: 1000, output_tokens: 100, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 },
  }) as unknown as Anthropic.Beta.BetaMessage;
const done = (text: string) => reply("end_turn", [{ type: "text", text }]);
const PROJECT = "d".repeat(32);

let db: Db;
let server: Server;
afterEach(async () => {
  if (server) await new Promise((r) => server.close(r));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

/** A connected app whose checks fail `failures[i]` steps on the i-th run. */
async function harness(model: CreateMessage, failures: number[] = [0]) {
  db = await testDb();
  await migrate(db);
  const outbox: string[] = [];
  const auth = new Auth(db, "autonomy-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
  const calls: string[] = [];
  let checkRun = 0;
  let commits = 0;
  const bridge = {
    call: async (tool: ToolName, input: Record<string, unknown>): Promise<ToolResult> => {
      calls.push(tool);
      if (tool === "select_project") return input.projectId === PROJECT ? { id: "x", ok: true, output: { name: "Fish" } } : { id: "x", ok: false, error: { code: "unknown_project", message: "no" } };
      if (tool === "run_checks") {
        const failed = failures[Math.min(checkRun++, failures.length - 1)];
        const steps = ["build", "format", "lint", "test"].map((kind, i) => ({ kind, outcome: i < failed ? "failed" : "passed" }));
        return { id: "x", ok: true, output: { passed: failed === 0, steps } };
      }
      if (tool === "git_commit") return { id: "x", ok: true, output: { commit: { id: `c${++commits}`.padEnd(40, "0"), short_id: `c${commits}`, summary: "PilotBlox: cycle" } } };
      return { id: "x", ok: true, output: {} };
    },
  };
  let connected = true;
  const manager = new SessionManager({ db, bridgeFor: () => (connected ? bridge : undefined), createMessage: model, requireRojo: false, spendCapUsd: 100 });
  const autonomy = new Autonomy({ db, manager, usage: manager.usage, bridgeFor: () => (connected ? bridge : undefined) });
  server = createServer(app({ version: "t", db, auth, manager, autonomy }));
  await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  const http = async (method: string, path: string, token?: string, body?: unknown) => {
    const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
    return { status: res.status, body: (await res.json()) as Record<string, any> };
  };
  await http("POST", "/auth/start", undefined, { email: "auto@devloop.test" });
  const me = (await http("POST", "/auth/verify", undefined, { email: "auto@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true })).body;
  const run = async (maxCycles: number, projectId = PROJECT) => {
    const started = await http("POST", "/autonomy", me.accessToken, { projectId, projectName: "Fish", maxCycles });
    if (started.status === 201) await autonomy.settled(started.body.id);
    return started;
  };
  const runs = async () => (await http("GET", "/autonomy", me.accessToken)).body.runs as any[];
  return { http, me, run, runs, calls, autonomy, manager, setConnected: (c: boolean) => (connected = c) };
}

describe("autonomous mode", () => {
  it("helpers: the task names the cycle, and failed steps are counted", () => {
    expect(autonomousTask(2, 3)).toContain("Autonomous cycle 2 of 3");
    expect(failedSteps({ id: "x", ok: true, output: { steps: [{ outcome: "failed" }, { outcome: "passed" }, { outcome: "failed" }] } })).toBe(2);
    expect(failedSteps({ id: "x", ok: false, error: { code: "io", message: "x" } })).toBeNull();
  });

  it("runs three cycles in a row and stops by itself at the limit, each one a commit to undo", async () => {
    const tasks: string[] = [];
    const h = await harness(async (params) => {
      tasks.push(String(params.messages[0].content));
      return done(`Did task ${tasks.length}.`);
    });
    const started = await h.run(3);
    expect(started.status).toBe(201);
    const [summary] = await h.runs();
    expect(summary).toMatchObject({ status: "done", stopReason: "max_cycles", maxCycles: 3, projectName: "Fish" });
    expect(summary.cycles.map((c: any) => [c.seq, c.outcome, c.commit?.shortId, c.summary])).toEqual([
      [1, "done", "c1", "Did task 1."],
      [2, "done", "c2", "Did task 2."],
      [3, "done", "c3", "Did task 3."],
    ]);
    expect(tasks).toEqual([autonomousTask(1, 3), autonomousTask(2, 3), autonomousTask(3, 3)]);
    // The game is opened once, the checks run before and after every cycle.
    expect(h.calls.filter((c) => c === "select_project")).toHaveLength(1);
    expect(h.calls.filter((c) => c === "run_checks")).toHaveLength(4);

    // Every session knows its game, so each game page shows its own history.
    const sessions = (await h.http("GET", "/sessions", h.me.accessToken)).body.sessions as { projectId: string | null }[];
    expect(sessions.map((s) => s.projectId)).toEqual([PROJECT, PROJECT, PROJECT]);
    const manual = await h.http("POST", "/sessions", h.me.accessToken, { task: "small fix", projectId: "f".repeat(32) });
    await h.manager.settled(manual.body.id);
    expect((await h.http("GET", `/sessions/${manual.body.id}`, h.me.accessToken)).body.projectId).toBe("f".repeat(32));
    const odd = await h.http("POST", "/sessions", h.me.accessToken, { task: "another", projectId: "C:/games/x" });
    await h.manager.settled(odd.body.id);
    expect((await h.http("GET", `/sessions/${odd.body.id}`, h.me.accessToken)).body.projectId).toBeNull();
  });

  it("stops when the checks get worse than before the run", async () => {
    const h = await harness(async () => done("ok"), [0, 0, 1]);
    await h.run(5);
    const [summary] = await h.runs();
    expect(summary).toMatchObject({ status: "stopped", stopReason: "checks_worse" });
    expect(summary.cycles).toHaveLength(2);
  });

  it("stops when a cycle does not finish", async () => {
    const h = await harness(async () => reply("max_tokens", []));
    await h.run(3);
    const [summary] = await h.runs();
    expect(summary).toMatchObject({ status: "stopped", stopReason: "cycle_not_done" });
    expect(summary.cycles.map((c: any) => c.outcome)).toEqual(["max_tokens"]);
  });

  it("stops at the daily spending cap, and does not start once it is used up", async () => {
    const h = await harness(async () => done("ok"));
    expect((await h.http("POST", "/limits", h.me.accessToken, { sessionUsd: 0.1, dailyUsd: 0.2, monthlyUsd: 10 })).status).toBe(200);
    const [account] = await db.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'auto@devloop.test'");
    // Spent so far: US$ 0.149 real, 19.37 credits; one cycle (US$ 0.006 real, 0.78 credit) crosses the 20-credit cap.
    await db.query("INSERT INTO usage_events (account_id, kind, model, cost_usd) VALUES ($1, 'idea', 'claude-opus-5-5', 0.149)", [account.id]);
    await h.run(3);
    const [summary] = await h.runs();
    expect(summary).toMatchObject({ status: "stopped", stopReason: "daily_limit" });
    expect(summary.cycles).toHaveLength(1);
    expect(await h.run(3)).toMatchObject({ status: 402, body: { error: "daily_limit" } });
  });

  it("the creator stops it; a game the app does not know is refused", async () => {
    let open: () => void = () => undefined;
    const gate = new Promise<void>((r) => (open = r));
    const h = await harness(async () => {
      await gate;
      return done("ok");
    });
    const started = await h.http("POST", "/autonomy", h.me.accessToken, { projectId: PROJECT, projectName: "Fish", maxCycles: 3 });
    await new Promise((r) => setTimeout(r, 50));
    expect((await h.http("POST", "/autonomy", h.me.accessToken, { projectId: PROJECT, projectName: "Fish", maxCycles: 3 })).body.error).toBe("busy");
    expect((await h.http("POST", `/autonomy/${started.body.id}/stop`, h.me.accessToken)).status).toBe(202);
    open();
    await h.autonomy.settled(started.body.id);
    expect((await h.runs())[0]).toMatchObject({ status: "stopped", stopReason: "stopped_by_creator" });

    await h.run(2, "e".repeat(32));
    expect((await h.runs())[0]).toMatchObject({ status: "stopped", stopReason: "unknown_project" });
    expect((await h.http("POST", "/autonomy", h.me.accessToken, { projectId: PROJECT, projectName: "Fish", maxCycles: 11 })).body.error).toBe("invalid_task");
  });
});
