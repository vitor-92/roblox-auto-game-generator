import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { Billing, priceMap } from "./billing.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { testDb } from "./testdb.js";
import { DEFAULT_ESTIMATE_MICROS, DEFAULT_PLAN_CREDITS, MICROS, payableUsd, planCredits, priceMicros, Wallet, WELCOME_MICROS } from "./wallet.js";

let db: Db | undefined;
let server: Server | undefined;
afterEach(async () => {
  if (server) await new Promise((done) => server!.close(done));
  if (db) await db.close();
  server = undefined;
  db = undefined;
});

async function setup(now?: () => Date) {
  db = await testDb();
  await migrate(db);
  const [account] = await db.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('w@devloop.test') RETURNING id");
  return { db, wallet: new Wallet(db, true, now), accountId: account.id };
}

const ledgerSum = async (d: Db, accountId: string) =>
  Number((await d.query<{ s: string }>("SELECT coalesce(sum(amount_micros), 0)::text AS s FROM wallet_entries WHERE account_id = $1", [accountId]))[0].s);
const lotsSum = async (d: Db, accountId: string) =>
  Number((await d.query<{ s: string }>("SELECT coalesce(sum(remaining_micros), 0)::text AS s FROM wallet_lots WHERE account_id = $1", [accountId]))[0].s);

describe("prices", () => {
  it("charges the real cost plus 30%, rounded up to the micro-dollar", () => {
    expect(priceMicros(1)).toBe(1_300_000);
    expect(priceMicros(0.01)).toBe(13_000);
    // 0.1234567 is 123 457 micro-dollars; x 1.3 = 160 494.1, rounded up.
    expect(priceMicros(0.1234567)).toBe(160_495);
    // The smallest cost still costs something.
    expect(priceMicros(0.000001)).toBe(2);
    expect(priceMicros(0)).toBe(0);
    expect(priceMicros(-1)).toBe(0);
    expect(priceMicros(Number.NaN)).toBe(0);
    // Floating point noise does not add a micro-dollar: 0.1 + 0.2 is 300 000 micros.
    expect(priceMicros(0.1 + 0.2)).toBe(390_000);
    // A balance pays for its value without the margin, rounded down.
    expect(payableUsd(1_300_000)).toBe(1);
    expect(payableUsd(1)).toBe(0);
  });
});

describe("wallet", () => {
  it("grants once per ref, charges from the lot that expires first and keeps the ledger equal to the balance", async () => {
    let now = new Date("2026-11-20T12:00:00Z");
    const { db: d, wallet, accountId } = await setup(() => now);
    expect(await wallet.welcome(accountId)).toBe("granted");
    expect(await wallet.welcome(accountId)).toBe("repeat");
    now = new Date("2027-01-01T00:00:00Z");
    expect(await wallet.grant(accountId, "topup", 10 * MICROS, "txn_1")).toBe("granted");
    expect(await wallet.grant(accountId, "topup", 10 * MICROS, "txn_1")).toBe("repeat");
    expect(await wallet.balance(accountId)).toBe(15 * MICROS);

    // US$ 1 of real cost is US$ 1.30, all from the welcome lot (expires first).
    expect(await wallet.charge(accountId, 1, { kind: "idea" })).toEqual({ chargedMicros: 1_300_000, unpaidMicros: 0, balanceMicros: 13_700_000 });
    const lots = await d.query<{ source: string; remaining_micros: string }>("SELECT source, remaining_micros::text FROM wallet_lots ORDER BY expires_at");
    expect(lots).toEqual([
      { source: "bonus", remaining_micros: "3700000" },
      { source: "topup", remaining_micros: "10000000" },
    ]);

    // A year after the welcome credit, its remainder expires with its own entry.
    now = new Date("2027-11-20T12:00:01Z");
    expect(await wallet.balance(accountId)).toBe(10 * MICROS);
    const expired = await d.query<{ amount_micros: string }>("SELECT amount_micros::text FROM wallet_entries WHERE kind = 'expire'");
    expect(expired).toEqual([{ amount_micros: "-3700000" }]);
    expect(await ledgerSum(d, accountId)).toBe(10 * MICROS);
    expect(await lotsSum(d, accountId)).toBe(10 * MICROS);
    // Reading again expires nothing twice.
    expect(await wallet.balance(accountId)).toBe(10 * MICROS);
    expect(await d.query("SELECT 1 FROM wallet_entries WHERE kind = 'expire'")).toHaveLength(1);
  });

  it("never goes below zero: what the balance cannot cover is recorded as unpaid", async () => {
    const { db: d, wallet, accountId } = await setup();
    await wallet.grant(accountId, "topup", 1_000_000, "txn_small");
    expect(await wallet.charge(accountId, 1, { kind: "agent_turn" })).toEqual({ chargedMicros: 1_000_000, unpaidMicros: 300_000, balanceMicros: 0 });
    expect(await wallet.charge(accountId, 0.5, { kind: "agent_turn" })).toEqual({ chargedMicros: 0, unpaidMicros: 650_000, balanceMicros: 0 });
    expect(await wallet.blocker(accountId)).toBe("no_credits");
    expect(await ledgerSum(d, accountId)).toBe(0);
    // The database refuses a negative balance even if code tried.
    await expect(d.query("UPDATE wallets SET balance_micros = -1 WHERE account_id = $1", [accountId])).rejects.toThrow();
  });

  it("two sessions charging at once never spend the same credit", async () => {
    const { db: d, wallet, accountId } = await setup();
    const [s1, s2] = await Promise.all(
      ["a", "b"].map(async (name) => {
        const [device] = await d.query<{ id: string }>("INSERT INTO devices (account_id, name, refresh_hash) VALUES ($1, $2, $3) RETURNING id", [accountId, name, `h-${name}`]);
        const [session] = await d.query<{ id: string }>("INSERT INTO agent_sessions (account_id, device_id, task, status) VALUES ($1, $2, 't', 'done') RETURNING id", [accountId, device.id]);
        return session.id;
      }),
    );
    await wallet.grant(accountId, "topup", 2 * MICROS, "txn_race");
    // 2 x 40 charges of US$ 0.0123 real cost (US$ 0.01599 each): US$ 1.2792 in all.
    const results = await Promise.all(Array.from({ length: 80 }, (_, i) => wallet.charge(accountId, 0.0123, { sessionId: i % 2 ? s1 : s2, kind: "agent_turn" })));
    expect(results.every((r) => r && r.unpaidMicros === 0)).toBe(true);
    expect(await wallet.balance(accountId)).toBe(2 * MICROS - 80 * 15_990);
    expect(await ledgerSum(d, accountId)).toBe(await wallet.balance(accountId));
    expect(await lotsSum(d, accountId)).toBe(await wallet.balance(accountId));
    const charged = await wallet.charged([s1, s2]);
    expect(charged.get(s1)).toBe(40 * 15_990);

    // Past the balance: together they pay exactly what was left, and no more.
    const left = await wallet.balance(accountId);
    const over = await Promise.all(Array.from({ length: 10 }, (_, i) => wallet.charge(accountId, 0.1, { sessionId: i % 2 ? s1 : s2, kind: "agent_turn" })));
    expect(over.reduce((sum, r) => sum + (r?.chargedMicros ?? 0), 0)).toBe(left);
    expect(await wallet.balance(accountId)).toBe(0);
    const balances = await d.query<{ balance_after_micros: string }>("SELECT balance_after_micros::text FROM wallet_entries ORDER BY id");
    expect(balances.every((b) => Number(b.balance_after_micros) >= 0)).toBe(true);
  });

  it("the estimate is the median of the account's last runs", async () => {
    const { db: d, wallet, accountId } = await setup();
    expect(await wallet.estimate(accountId)).toBe(DEFAULT_ESTIMATE_MICROS);
    await wallet.grant(accountId, "topup", 10 * MICROS, "txn_e");
    const [device] = await d.query<{ id: string }>("INSERT INTO devices (account_id, name, refresh_hash) VALUES ($1, 'pc', 'h') RETURNING id", [accountId]);
    for (const cost of [0.1, 0.3, 0.2, 2]) {
      const [session] = await d.query<{ id: string }>("INSERT INTO agent_sessions (account_id, device_id, task, status, kind, project_id) VALUES ($1, $2, 't', 'done', 'fix', 'game1') RETURNING id", [
        accountId,
        device.id,
      ]);
      await wallet.charge(accountId, cost / 2, { sessionId: session.id, kind: "agent_turn" });
      await wallet.charge(accountId, cost / 2, { sessionId: session.id, kind: "agent_turn" });
    }
    // Runs of 0.13, 0.26, 0.39 and 2.60 (with the margin): median 0.325.
    expect(await wallet.estimate(accountId)).toBe(325_000);
    const summary = await wallet.summary(accountId);
    expect(summary).toMatchObject({ enforced: true, estimateUsd: 0.325 });
    // The margin is ours: the app gets prices, not the percentage.
    expect(summary).not.toHaveProperty("marginPercent");
    expect(summary.balanceUsd).toBeCloseTo(10 - 3.38, 6);
    // Each charge says what run it paid for, and in which game.
    expect(summary.entries[0]).toMatchObject({ kind: "charge", usage: "agent_turn", sessionKind: "fix", projectId: "game1" });
  });

  it("charges nothing in the open beta (billing not set up)", async () => {
    const { db: d, accountId } = await setup();
    const beta = new Wallet(d, false);
    expect(await beta.charge(accountId, 1, { kind: "idea" })).toBeNull();
    expect(await beta.blocker(accountId)).toBeNull();
    expect(await d.query("SELECT 1 FROM wallet_entries")).toHaveLength(0);
  });
});

type Block = Record<string, unknown>;
const reply = (stop_reason: string, content: Block[], input_tokens = 1000) =>
  ({ id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason, content, usage: { input_tokens, output_tokens: 100, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } }) as unknown as Anthropic.Beta.BetaMessage;

describe("credit included in the plan", () => {
  it("reads the amounts per plan, keeping the defaults for anything missing or wrong", () => {
    expect(planCredits(undefined)).toEqual(DEFAULT_PLAN_CREDITS);
    expect(planCredits("creator=8, pro=nope, studio=-1, other=3")).toEqual({ ...DEFAULT_PLAN_CREDITS, creator: 8 });
    expect(planCredits("pro=0").pro).toBe(0);
  });

  it("is granted once per billing period, on every active event of the plan, and expires with the period", async () => {
    db = await testDb();
    const d = db;
    await migrate(d);
    const [account] = await d.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('plan@devloop.test') RETURNING id");
    const wallet = new Wallet(d, true);
    const credits = planCredits("pro=15");
    const billing = new Billing(d, priceMap(JSON.stringify({ pri_p: "pro" })));
    billing.onActive = async (tx, accountId, period) => {
      await wallet.welcome(accountId, tx);
      if (period.periodEnd) await wallet.planCredit(accountId, Math.round(credits[period.plan] * MICROS), period.periodEnd, tx);
    };
    const end1 = new Date(Date.now() + 30 * 86_400_000).toISOString();
    const end2 = new Date(Date.now() + 60 * 86_400_000).toISOString();
    let n = 0;
    const event = (status: string, ends_at: string) => ({
      event_id: `evt_${++n}`,
      event_type: "subscription.updated",
      occurred_at: new Date(Date.now() + n * 1000).toISOString(),
      data: { id: "sub_p", status, custom_data: { accountId: account.id }, items: [{ price: { id: "pri_p" } }], current_billing_period: { ends_at } },
    });
    await billing.handle(event("active", end1));
    await billing.handle(event("active", end1)); // the same period again: nothing more
    expect(await wallet.balance(account.id)).toBe(WELCOME_MICROS + 15 * MICROS);
    await billing.handle(event("active", end2)); // renewal: the next period's credit
    expect(await wallet.balance(account.id)).toBe(WELCOME_MICROS + 30 * MICROS);
    const lots = await d.query<{ ref: string; expires_at: Date }>("SELECT ref, expires_at FROM wallet_lots WHERE account_id = $1 AND ref LIKE 'plan:%' ORDER BY expires_at", [account.id]);
    expect(lots.map((l) => new Date(l.expires_at).toISOString())).toEqual([end1, end2]);
    // A period that already ended grants nothing.
    expect(await wallet.planCredit(account.id, MICROS, new Date(Date.now() - 1000).toISOString())).toBe("repeat");
    // An upgrade inside the period adds only the difference to the bigger plan's credit, once.
    expect(await wallet.planCredit(account.id, 40 * MICROS, end2)).toBe("granted");
    expect(await wallet.planCredit(account.id, 40 * MICROS, end2)).toBe("repeat");
    expect(await wallet.balance(account.id)).toBe(WELCOME_MICROS + 15 * MICROS + 40 * MICROS);
    // A smaller plan in the same period takes nothing back and adds nothing.
    expect(await wallet.planCredit(account.id, 5 * MICROS, end2)).toBe("repeat");
  });
});

describe("wallet in sessions", () => {
  it("no balance, no session; the welcome credit on subscribing; charged per turn; stops cleanly when it runs out", async () => {
    db = await testDb();
    const d = db;
    await migrate(d);
    const outbox: string[] = [];
    const auth = new Auth(d, "wallet-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const wallet = new Wallet(d, true);
    const billing = new Billing(d, priceMap(JSON.stringify({ pri_c: "creator" })));
    billing.onActive = (tx, accountId) => wallet.welcome(accountId, tx);
    let turn = 0;
    let inputTokens = 1000;
    const connected = new Set<string>();
    const bridge = { call: async (_tool: ToolName, _input: Record<string, unknown>): Promise<ToolResult> => ({ id: "x", ok: true, output: {} }) };
    const manager = new SessionManager({
      db: d,
      bridgeFor: (deviceId) => (connected.has(deviceId) ? bridge : undefined),
      createMessage: async () => reply("tool_use", [{ type: "tool_use", id: `t${turn++}`, name: "list_dir", input: { path: "." } }], inputTokens),
      requireRojo: false,
      spendCapUsd: 1000,
      wallet,
    });
    server = createServer(app({ version: "t", db: d, auth, manager, wallet }));
    await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const http = async (method: string, path: string, token?: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    await http("POST", "/auth/start", undefined, { email: "s@devloop.test" });
    const me = (await http("POST", "/auth/verify", undefined, { email: "s@devloop.test", code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body;
    connected.add(me.deviceId);
    const [account] = await d.query<{ id: string }>("SELECT id FROM accounts WHERE email = 's@devloop.test'");

    expect(await http("POST", "/sessions", me.accessToken, { task: "work" })).toMatchObject({ status: 402, body: { error: "no_credits" } });

    // Subscribing gives the US$ 5 welcome credit, once.
    const event = (id: string, status: string) => ({ event_id: id, event_type: "subscription.updated", occurred_at: new Date(Date.now() + Number(id.slice(4)) * 1000).toISOString(), data: { id: "sub_1", status, custom_data: { accountId: account.id }, items: [{ price: { id: "pri_c" } }] } });
    await billing.handle(event("evt_1", "active"));
    await billing.handle(event("evt_2", "past_due"));
    await billing.handle(event("evt_3", "active"));
    expect((await http("GET", "/wallet", me.accessToken)).body).toMatchObject({ balanceUsd: 5, lots: [{ source: "bonus", remainingUsd: 5 }] });

    // Leave about US$ 0.10 of balance; each turn costs US$ 0.006 real, US$ 0.0078 charged.
    await wallet.charge(account.id, 3.769, { kind: "idea" });
    expect(await wallet.balance(account.id)).toBe(100_300);
    const started = await http("POST", "/sessions", me.accessToken, { task: "work" });
    expect(started.status).toBe(201);
    await manager.settled(started.body.id);
    const progress = (await http("GET", `/sessions/${started.body.id}`, me.accessToken)).body;
    // The session's budget was what US$ 0.1003 pays for (US$ 0.0772 real): it wrapped up and stopped at the
    // budget. The turn that crosses it is known only after it runs, so at most one turn goes unpaid.
    const TURN_PRICE = 7_800;
    expect(progress.status).toBe("stopped");
    expect(progress.stopCode).toBe("session_limit");
    expect(progress.chargedUsd).toBeGreaterThan(0.09);
    expect(progress.chargedUsd).toBeLessThanOrEqual(0.1003 + TURN_PRICE / MICROS);
    expect(progress.chargedUsd).toBeCloseTo(progress.priceUsd, 3);
    const unpaid = await d.query<{ s: string }>("SELECT coalesce(sum(unpaid_micros), 0)::text AS s FROM wallet_entries");
    expect(Number(unpaid[0].s)).toBeLessThanOrEqual(TURN_PRICE);

    // Below the minimum to start: refused; and a running session stops before its next turn once the balance is gone.
    const left = await wallet.balance(account.id);
    expect(left).toBeLessThan(50_000);
    expect(await http("POST", "/sessions", me.accessToken, { task: "again" })).toMatchObject({ status: 402, body: { error: "no_credits" } });
    await wallet.grant(account.id, "topup", 60_000, "txn_tiny");
    inputTokens = 200_000; // one turn costs far more than what is left
    const last = await http("POST", "/sessions", me.accessToken, { task: "big" });
    await manager.settled(last.body.id);
    const stopped = (await http("GET", `/sessions/${last.body.id}`, me.accessToken)).body;
    expect(stopped).toMatchObject({ status: "stopped", iterations: 1 });
    expect(["no_credits", "session_limit"]).toContain(stopped.stopCode);
    expect(await wallet.balance(account.id)).toBe(0);
    expect(WELCOME_MICROS).toBe(5 * MICROS);

    // An account blocked after a chargeback starts nothing, whatever its balance.
    await wallet.grant(account.id, "bonus", MICROS, "support:blocked");
    await d.query("UPDATE accounts SET billing_blocked_at = now() WHERE id = $1", [account.id]);
    expect(await http("POST", "/sessions", me.accessToken, { task: "blocked" })).toMatchObject({ status: 403, body: { error: "billing_blocked" } });
  });
});
