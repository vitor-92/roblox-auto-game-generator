// F4.9a: the phase 4 journey in one go, through HTTP, with Paddle simulated
// by its webhooks: a creator signs up, subscribes, tops up, runs a cycle,
// cancels, loses the agent and the dashboards, and keeps the project and the
// credit (frozen). The same journey against Paddle's sandbox is F4.9b.
import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { Billing, priceMap, type PaddleCredits } from "./billing.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { keysFromSeed, Licenses, verifyLicense } from "./license.js";
import { SessionManager } from "./manager.js";
import { Entitlements } from "./plans.js";
import { Telemetry } from "./telemetry.js";
import { testDb } from "./testdb.js";
import { TopUps } from "./topups.js";
import { MICROS, Wallet } from "./wallet.js";

let db: Db | undefined;
let server: Server | undefined;
afterEach(async () => {
  if (server) await new Promise((done) => server!.close(done));
  if (db) await db.close();
  server = undefined;
  db = undefined;
});

const reply = (stop_reason: string, content: Record<string, unknown>[]) =>
  ({ id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason, content, usage: { input_tokens: 2000, output_tokens: 200, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } }) as unknown as Anthropic.Beta.BetaMessage;

describe("phase 4 journey (F4.9a)", () => {
  it("sign up, subscribe, top up, run a cycle, cancel: the agent and dashboards stop, the project and the credit stay", async () => {
    db = await testDb();
    const d = db;
    await migrate(d);
    const outbox: string[] = [];
    const auth = new Auth(d, "journey-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const billing = new Billing(d, priceMap(JSON.stringify({ pri_creator: "creator" })));
    const entitlements = new Entitlements(d, billing);
    const wallet = new Wallet(d, true);
    const paddleCalls: string[] = [];
    const paddle: PaddleCredits = {
      checkout: async ({ cents }) => (paddleCalls.push(`checkout ${cents}`), { url: "https://devloop.test/pay?_ptxn=txn_top1", txnId: "txn_top1" }),
      charge: async () => void paddleCalls.push("charge"),
      refund: async ({ cents }) => (paddleCalls.push(`refund ${cents}`), { id: "adj_journey", status: "pending_approval" }),
    };
    const topUps = new TopUps({ db: d, wallet, entitlements, paddle });
    billing.onActive = (tx, accountId) => wallet.welcome(accountId, tx);
    billing.onOther = (tx, event) => topUps.handleEvent(tx, event);
    wallet.onCharged = (accountId, balance) => topUps.maybeAuto(accountId, balance);
    const keys = keysFromSeed(Buffer.alloc(32, 9));
    const licenses = new Licenses(d, keys, entitlements);

    // The creator's computer: a fake app that answers the agent's tools and records them.
    const calls: ToolName[] = [];
    const connected = new Set<string>();
    const bridge = {
      call: async (tool: ToolName): Promise<ToolResult> => {
        calls.push(tool);
        return { id: "x", ok: true, output: tool === "git_commit" ? { commit: { id: "abc1234def", short_id: "abc1234", summary: "PilotBlox: cycle" } } : {} };
      },
    };
    let turn = 0;
    const manager = new SessionManager({
      db: d,
      bridgeFor: (deviceId) => (connected.has(deviceId) ? bridge : undefined),
      createMessage: async () =>
        turn++ % 2 === 0 ? reply("tool_use", [{ type: "tool_use", id: `t${turn}`, name: "list_dir", input: { path: "." } }]) : reply("end_turn", [{ type: "text", text: "Done: added the fish." }]),
      requireRojo: false,
      spendCapUsd: 1000,
      entitlements,
      wallet,
    });
    const cancelled: string[] = [];
    server = createServer(
      app({
        version: "t",
        db: d,
        auth,
        manager,
        entitlements,
        wallet,
        topUps,
        licenses,
        telemetry: new Telemetry(d),
        billing: { billing, checkout: null, prices: { pri_creator: "creator" }, cancel: async (id) => void cancelled.push(id) },
      }),
    );
    await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const http = async (method: string, path: string, token?: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    let seq = 0;
    const webhook = (type: string, data: Record<string, unknown>) =>
      billing.handle({ event_id: `evt_${++seq}`, event_type: type, occurred_at: new Date(Date.now() + seq * 1000).toISOString(), data } as Parameters<Billing["handle"]>[0]);
    const features = async (token: string) => verifyLicense(keys, (await http("POST", "/license", token)).body.token)!.features;

    // 1. Sign up (accepting the terms): a free account, a reader license, no agent.
    await http("POST", "/auth/start", undefined, { email: "journey@devloop.test" });
    const me = (await http("POST", "/auth/verify", undefined, { email: "journey@devloop.test", code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body;
    connected.add(me.deviceId);
    const token = me.accessToken as string;
    const [{ id: accountId }] = await d.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'journey@devloop.test'");
    expect(await features(token)).toEqual([]);
    expect(await http("POST", "/sessions", token, { task: "add a fish" })).toMatchObject({ status: 402, body: { error: "plan_required" } });

    // 2. Subscribe (Paddle's webhook): the plan, the license with the agent, and US$ 5 welcome.
    await webhook("subscription.activated", { id: "sub_j", status: "active", customer_id: "ctm_j", custom_data: { accountId }, items: [{ price: { id: "pri_creator" } }], current_billing_period: { ends_at: "2026-12-20T00:00:00Z" } });
    expect((await http("GET", "/billing", token)).body).toMatchObject({ plan: "creator", status: "active" });
    expect(await features(token)).toEqual(["agent", "telemetry"]);
    expect((await http("GET", "/wallet", token)).body.balanceUsd).toBe(5);

    // 3. Top up US$ 10 through the checkout; credited when Paddle says it is paid.
    // Buying needs the consent that used credit is not refundable.
    expect(await http("POST", "/wallet/topup", token, { amountUsd: 10 })).toMatchObject({ status: 400, body: { error: "consent_required" } });
    const topup = await http("POST", "/wallet/topup", token, { amountUsd: 10, acceptUsedCredit: true });
    expect(topup).toMatchObject({ status: 201, body: { url: "https://devloop.test/pay?_ptxn=txn_top1" } });
    await webhook("transaction.completed", { id: "txn_top1", status: "completed", currency_code: "USD", custom_data: { accountId, topupId: topup.body.id }, details: { totals: { subtotal: "1000", discount: "0", tax: "0", total: "1000", currency_code: "USD" } } });
    expect((await http("GET", "/wallet", token)).body.balanceUsd).toBe(15);

    // 4. Run a cycle: charged at cost + 30%, ends in a commit in the project; a game with telemetry.
    const session = await http("POST", "/sessions", token, { task: "add a fish" });
    expect(session.status).toBe(201);
    await manager.settled(session.body.id);
    const progress = (await http("GET", `/sessions/${session.body.id}`, token)).body;
    expect(progress.status).toBe("done");
    expect(progress.chargedUsd).toBeCloseTo(progress.costUsd * 1.3, 4);
    expect(calls).toContain("git_commit");
    const balanceAfterCycle = (await http("GET", "/wallet", token)).body.balanceUsd as number;
    expect(balanceAfterCycle).toBeCloseTo(15 - progress.chargedUsd, 5);
    const game = await http("POST", "/telemetry", token, { projectId: "a".repeat(32), name: "Fish Quest" });
    expect(game.status).toBe(201);
    expect((await http("GET", `/telemetry/${game.body.id}/summary`, token)).status).toBe(200);

    // 5. Cancel: Paddle is asked to stop at the end of the period; its webhook turns the plan off.
    expect((await http("POST", "/billing/cancel", token)).status).toBe(202);
    expect(cancelled).toEqual(["sub_j"]);
    await webhook("subscription.canceled", { id: "sub_j", status: "canceled" });

    // 6. No agent, no dashboards, a reader license; the credit kept but frozen; nothing touched in the project.
    const toolsBefore = calls.length;
    expect(await http("POST", "/sessions", token, { task: "more fish" })).toMatchObject({ status: 402, body: { error: "plan_required" } });
    expect((await http("GET", `/telemetry/${game.body.id}/summary`, token)).body.error).toBe("plan_required");
    expect((await http("GET", "/telemetry", token)).body.games[0].revoked).toBe(true);
    expect(await features(token)).toEqual([]);
    const after = (await http("GET", "/wallet", token)).body;
    expect(after.balanceUsd).toBe(balanceAfterCycle);
    expect(after.topUps.frozen).toBe(true);
    expect(await http("POST", "/wallet/topup", token, { amountUsd: 10, acceptUsedCredit: true })).toMatchObject({ status: 402, body: { error: "plan_required" } });
    expect(calls.length).toBe(toolsBefore);
    expect(await wallet.balance(accountId)).toBe(Math.round(balanceAfterCycle * MICROS));
    // The account, its history and its export are still there.
    expect((await http("GET", "/sessions", token)).body.sessions).toHaveLength(1);
    expect(paddleCalls).toEqual(["checkout 1000"]);
  });
});
