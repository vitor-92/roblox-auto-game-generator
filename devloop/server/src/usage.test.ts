import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import type { CreateMessage } from "./agent.js";
import { Auth } from "./auth.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { ModelQueue } from "./queue.js";
import { testDb } from "./testdb.js";
import { DEFAULT_LIMITS, Usage, validateLimits } from "./usage.js";

type Block = Record<string, unknown>;
const reply = (stop_reason: string, content: Block[], input_tokens = 1000) =>
  ({
    id: "m",
    type: "message",
    role: "assistant",
    model: "claude-opus-5-5",
    stop_reason,
    content,
    usage: { input_tokens, output_tokens: 100, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 },
  }) as unknown as Anthropic.Beta.BetaMessage;
const listTurn = (i: number, input?: number) => reply("tool_use", [{ type: "tool_use", id: `t${i}`, name: "list_dir", input: { path: "." } }], input);
// 1000 input + 100 output tokens at Opus 5.5 prices.
const TURN_USD = (1000 * 4 + 100 * 20) / 1_000_000;

describe("limits", () => {
  it("validates ranges and order, rounding to cents", () => {
    expect(validateLimits({ sessionUsd: 0.5, dailyUsd: 2, monthlyUsd: 20 })).toEqual({ sessionUsd: 0.5, dailyUsd: 2, monthlyUsd: 20 });
    expect(validateLimits({ sessionUsd: 0.333, dailyUsd: 2.005, monthlyUsd: 20 })).toEqual({ sessionUsd: 0.33, dailyUsd: 2.01, monthlyUsd: 20 });
    expect(validateLimits({ sessionUsd: 0.01, dailyUsd: 2, monthlyUsd: 20 })).toMatch(/sessionUsd must be between/);
    expect(validateLimits({ sessionUsd: 3, dailyUsd: 2, monthlyUsd: 20 })).toMatch(/session limit cannot be above the daily/);
    expect(validateLimits({ sessionUsd: 0.5, dailyUsd: 30, monthlyUsd: 20 })).toMatch(/daily limit cannot be above the monthly/);
    expect(validateLimits({ sessionUsd: "1", dailyUsd: 2, monthlyUsd: 20 })).toMatch(/sessionUsd/);
    expect(validateLimits(null)).toMatch(/send/);
  });
});

let db: Db;
let server: Server | undefined;
afterEach(async () => {
  if (server) await new Promise((done) => server!.close(done));
  server = undefined;
  // The first tests open no database.
  if (db) await db.close();
  db = undefined as unknown as Db;
});

describe("usage ledger", () => {
  it("adds today and this month in UTC, and names the cap that is used up", async () => {
    db = await testDb();
    await migrate(db);
    const [account] = await db.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('u@devloop.test') RETURNING id");
    const usage = new Usage(db);
    const tokens = { input: 1, output: 1, cacheWrite: 0, cacheRead: 0 };
    expect(await usage.limits(account.id)).toEqual(DEFAULT_LIMITS);
    await usage.record(account.id, { kind: "idea", model: "claude-opus-5-5", tokens, costUsd: 0.5 });
    const now = new Date();
    const yesterday = new Date(now.getTime() - 86_400_000);
    const lastMonth = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - 1, 15));
    const insert = (at: Date, cost: number) =>
      db.query("INSERT INTO usage_events (account_id, kind, model, cost_usd, created_at) VALUES ($1, 'agent_turn', 'claude-opus-5-5', $2, $3)", [account.id, cost, at.toISOString()]);
    await insert(yesterday, 1);
    await insert(lastMonth, 100);
    const spent = await usage.spent(account.id);
    // Spent is a price: the real cost with the margin (x1.3).
    expect(spent.todayUsd).toBeCloseTo(0.65);
    // Yesterday counts in this month unless today is the 1st (UTC).
    expect(spent.monthUsd).toBeCloseTo(now.getUTCDate() === 1 ? 0.65 : 1.95);
    expect(await usage.blocker(account.id)).toBeNull();
    await usage.setLimits(account.id, { sessionUsd: 0.1, dailyUsd: 0.5, monthlyUsd: 20 });
    expect(await usage.blocker(account.id)).toBe("daily_limit");
    await usage.setLimits(account.id, { sessionUsd: 0.1, dailyUsd: 1, monthlyUsd: 1 });
    expect(await usage.blocker(account.id)).toBe(now.getUTCDate() === 1 ? null : "monthly_limit");
  });
});

/** A server whose model plays `script` (shared by every session). */
async function harness(options: { script: CreateMessage; queue?: ModelQueue; maxSessionsPerAccount?: number }) {
  db = await testDb();
  await migrate(db);
  const outbox: string[] = [];
  const auth = new Auth(db, "usage-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
  const connected = new Set<string>();
  const bridge = { call: async (_tool: ToolName, _input: Record<string, unknown>): Promise<ToolResult> => ({ id: "x", ok: true, output: {} }) };
  const manager = new SessionManager({
    db,
    bridgeFor: (deviceId) => (connected.has(deviceId) ? bridge : undefined),
    createMessage: (params) => options.script(params),
    requireRojo: false, spendCapUsd: 100,
    queue: options.queue,
    maxSessionsPerAccount: options.maxSessionsPerAccount,
  });
  server = createServer(app({ version: "t", db, auth, manager }));
  await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  const http = async (method: string, path: string, token?: string, body?: unknown) => {
    const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
    return { status: res.status, body: (await res.json()) as Record<string, any> };
  };
  const signIn = async (email: string) => {
    await http("POST", "/auth/start", undefined, { email });
    const me = (await http("POST", "/auth/verify", undefined, { email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body;
    connected.add(me.deviceId);
    return me as { accessToken: string; deviceId: string; accountId?: string };
  };
  const accountOf = async (email: string) => (await db.query<{ id: string }>("SELECT id FROM accounts WHERE email = $1", [email]))[0].id;
  return { manager, http, signIn, accountOf };
}

describe("limits over HTTP", () => {
  it("the creator reads and sets the caps", async () => {
    const h = await harness({ script: async () => reply("end_turn", [{ type: "text", text: "ok" }]) });
    const me = await h.signIn("caps@devloop.test");
    expect((await h.http("GET", "/usage", me.accessToken)).body).toMatchObject({ limits: DEFAULT_LIMITS, todayUsd: 0, monthUsd: 0 });
    expect(await h.http("POST", "/limits", me.accessToken, { sessionUsd: 9, dailyUsd: 2, monthlyUsd: 20 })).toMatchObject({ status: 400, body: { error: "invalid_limits" } });
    const set = await h.http("POST", "/limits", me.accessToken, { sessionUsd: 0.2, dailyUsd: 1, monthlyUsd: 10 });
    expect(set).toMatchObject({ status: 200, body: { limits: { sessionUsd: 0.2, dailyUsd: 1, monthlyUsd: 10 } } });
  });

  it("records every turn, stops a session at the daily cap and refuses new work", async () => {
    let turn = 0;
    const h = await harness({ script: async () => listTurn(turn++) });
    const me = await h.signIn("daily@devloop.test");
    const account = await h.accountOf("daily@devloop.test");
    expect((await h.http("POST", "/limits", me.accessToken, { sessionUsd: 0.1, dailyUsd: 0.2, monthlyUsd: 10 })).status).toBe(200);
    // Already spent today: two more turns cross the daily cap (caps are prices: real cost x1.3).
    await db.query("INSERT INTO usage_events (account_id, kind, model, cost_usd) VALUES ($1, 'idea', 'claude-opus-5-5', $2)", [account, 0.2 / 1.3 - 1.5 * TURN_USD]);

    const started = await h.http("POST", "/sessions", me.accessToken, { task: "work" });
    await h.manager.settled(started.body.id);
    const progress = (await h.http("GET", `/sessions/${started.body.id}`, me.accessToken)).body;
    expect(progress).toMatchObject({ status: "stopped", stopCode: "daily_limit", iterations: 2 });
    const turns = await db.query<{ kind: string; input_tokens: number; output_tokens: number; cost_usd: number; session_id: string }>(
      "SELECT kind, input_tokens, output_tokens, cost_usd, session_id FROM usage_events WHERE session_id IS NOT NULL ORDER BY id",
    );
    expect(turns).toHaveLength(2);
    expect(turns[0]).toMatchObject({ kind: "agent_turn", input_tokens: 1000, output_tokens: 100, session_id: started.body.id });
    expect(turns[0].cost_usd).toBeCloseTo(TURN_USD);

    expect(await h.http("POST", "/sessions", me.accessToken, { task: "more" })).toMatchObject({ status: 402, body: { error: "daily_limit" } });
    expect(await h.http("POST", "/ideas", me.accessToken, { theme: "x" })).toMatchObject({ status: 402, body: { error: "daily_limit" } });
  });

  it("stops a session at the creator's per-session cap", async () => {
    let turn = 0;
    // 20 000 input tokens a turn: US$ 0.082 real cost; a cap of 15 credits (US$ 0.15) pays for US$ 0.115.
    const h = await harness({ script: async () => listTurn(turn++, 20_000) });
    const me = await h.signIn("session@devloop.test");
    await h.http("POST", "/limits", me.accessToken, { sessionUsd: 0.15, dailyUsd: 5, monthlyUsd: 50 });
    const started = await h.http("POST", "/sessions", me.accessToken, { task: "work" });
    await h.manager.settled(started.body.id);
    expect((await h.http("GET", `/sessions/${started.body.id}`, me.accessToken)).body).toMatchObject({ status: "stopped", stopCode: "session_limit", iterations: 2 });
  });

  it("limits sessions per account, and shows a session waiting in the queue", async () => {
    const gate = { open: () => {} };
    const opened = new Promise<void>((done) => (gate.open = done));
    let first = true;
    const h = await harness({
      queue: new ModelQueue({ global: 1 }),
      maxSessionsPerAccount: 1,
      script: async () => {
        if (first) {
          first = false;
          await opened;
        }
        return reply("end_turn", [{ type: "text", text: "done" }]);
      },
    });
    const ana = await h.signIn("ana@devloop.test");
    const anaLaptop = await h.signIn("ana@devloop.test");
    const bia = await h.signIn("bia@devloop.test");

    const one = (await h.http("POST", "/sessions", ana.accessToken, { task: "one" })).body.id;
    expect(await h.http("POST", "/sessions", anaLaptop.accessToken, { task: "two" })).toMatchObject({ status: 409, body: { error: "too_many_sessions" } });

    // Bia's call waits behind Ana's (one slot on the whole server).
    const other = (await h.http("POST", "/sessions", bia.accessToken, { task: "three" })).body.id;
    await new Promise((done) => setTimeout(done, 50));
    expect((await h.http("GET", `/sessions/${other}`, bia.accessToken)).body.status).toBe("queued");
    gate.open();
    await h.manager.settled(one);
    await h.manager.settled(other);
    expect((await h.http("GET", `/sessions/${other}`, bia.accessToken)).body.status).toBe("done");
  });

  it("an idea is one line in the ledger", async () => {
    const idea = { title: "T", pitch: "P", coreAction: "C", firstMinute: "F", loop: "L", comeBack: "B", social: "S", monetization: "M", risks: "R" };
    const answers: unknown[] = [idea];
    const h = await harness({
      script: async (params) => {
        const body = answers.shift() ?? {
          requirements: Object.fromEntries(["original", "roblox", "solo"].map((k) => [k, true])),
          scores: {},
          reasons: {},
        };
        void params;
        return reply("end_turn", [{ type: "text", text: JSON.stringify(body) }]);
      },
    });
    const me = await h.signIn("idea@devloop.test");
    await h.http("POST", "/ideas", me.accessToken, { theme: "x" });
    const rows = await db.query<{ kind: string; input_tokens: number; cost_usd: number }>("SELECT kind, input_tokens, cost_usd FROM usage_events");
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({ kind: "idea", input_tokens: 2000 });
    expect(rows[0].cost_usd).toBeCloseTo(2 * TURN_USD);
  });
});
