import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { Autonomy } from "./autonomy.js";
import { Billing, priceMap } from "./billing.js";
import type { ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { Entitlements, neededPlan, PLAN_TABLE } from "./plans.js";
import { Telemetry } from "./telemetry.js";
import { testDb } from "./testdb.js";

describe("plan table", () => {
  it("each plan unlocks what DESKTOP.md promises", () => {
    expect(PLAN_TABLE.free).toEqual({ features: [], games: 0 });
    expect(PLAN_TABLE.creator).toEqual({ features: ["agent", "telemetry"], games: 3 });
    expect(PLAN_TABLE.pro.features).toEqual(["agent", "telemetry", "schedules", "autonomy"]);
    expect(PLAN_TABLE.pro.games).toBe(10);
    expect(PLAN_TABLE.studio.games).toBe(30);
    expect([neededPlan("agent"), neededPlan("telemetry"), neededPlan("schedules"), neededPlan("autonomy")]).toEqual(["creator", "creator", "pro", "pro"]);
  });
});

let db: Db;
let server: Server;
afterEach(async () => {
  if (server) await new Promise((r) => server.close(r));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

describe("checked on the server, plan by plan", () => {
  it("free, creator, pro and studio over HTTP; no billing means an open beta", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "plans-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const prices = priceMap(JSON.stringify({ pri_c: "creator", pri_p: "pro", pri_s: "studio" }));
    const billing = new Billing(db, prices);
    const entitlements = new Entitlements(db, billing);
    const done = { id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason: "end_turn", content: [{ type: "text", text: "ok" }], usage: { input_tokens: 1, output_tokens: 1, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } } as unknown as Anthropic.Beta.BetaMessage;
    const manager = new SessionManager({
      db,
      bridgeFor: () => ({ call: async (): Promise<ToolResult> => ({ id: "x", ok: true, output: {} }) }),
      createMessage: async () => done,
      spendCapUsd: 10,
      requireRojo: false,
      entitlements,
    });
    const autonomy = new Autonomy({ db, manager, usage: manager.usage, bridgeFor: () => ({ call: async (): Promise<ToolResult> => ({ id: "x", ok: true, output: {} }) }) });
    server = createServer(app({ version: "t", db, auth, manager, autonomy, telemetry: new Telemetry(db), entitlements, billing: { billing, prices, checkout: null } }));
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, token: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", authorization: `Bearer ${token}` }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    const signIn = async (email: string) => {
      await fetch(`${base}/auth/start`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email }) });
      const res = await fetch(`${base}/auth/verify`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true }) });
      const me = (await res.json()) as { accessToken: string };
      const [account] = await db.query<{ id: string }>("SELECT id FROM accounts WHERE email = $1", [email]);
      return { token: me.accessToken, id: account.id };
    };
    const subscribe = async (accountId: string, price: string) =>
      billing.handle({ event_id: `evt_${accountId}_${price}`, event_type: "subscription.activated", occurred_at: new Date().toISOString(), data: { id: `sub_${accountId}`, status: "active", custom_data: { accountId }, items: [{ price: { id: price } }] } });
    const schedule = (n: string) => ({ projectId: n.repeat(32), projectName: "G", kind: "cycle", hour: 2, minute: 0, timezone: "UTC" });
    const game = (n: string) => ({ projectId: n.repeat(32), name: `Game ${n}` });

    // Free: no agent, no telemetry, no schedules, no autonomy.
    const free = await signIn("free@devloop.test");
    expect((await call("GET", "/billing", free.token)).body).toMatchObject({ plan: "free", features: [], games: 0, enforced: true });
    expect(await call("POST", "/sessions", free.token, { task: "x" })).toMatchObject({ status: 402, body: { error: "plan_required", feature: "agent", needed: "creator" } });
    expect(await call("POST", "/telemetry", free.token, game("a"))).toMatchObject({ status: 402, body: { feature: "telemetry" } });
    expect((await call("POST", "/schedules", free.token, schedule("a"))).body).toMatchObject({ error: "plan_required", needed: "pro" });

    // Creator: agent and 3 games, but no schedules or autonomy.
    const creator = await signIn("creator@devloop.test");
    await subscribe(creator.id, "pri_c");
    expect((await call("POST", "/sessions", creator.token, { task: "x" })).status).toBe(201);
    for (const n of ["a", "b", "c"]) expect((await call("POST", "/telemetry", creator.token, game(n))).status).toBe(201);
    expect((await call("POST", "/telemetry", creator.token, game("a"))).status).toBe(201); // replacing a game's token is not a new game
    expect(await call("POST", "/telemetry", creator.token, game("d"))).toMatchObject({ status: 402, body: { error: "game_limit", needed: "pro" } });
    expect((await call("POST", "/schedules", creator.token, schedule("a"))).body.error).toBe("plan_required");
    expect((await call("POST", "/autonomy", creator.token, { projectId: "a".repeat(32), projectName: "G", maxCycles: 2 })).body.error).toBe("plan_required");

    // Pro: schedules and autonomy too.
    const pro = await signIn("pro@devloop.test");
    await subscribe(pro.id, "pri_p");
    expect((await call("POST", "/schedules", pro.token, schedule("e"))).status).toBe(201);
    expect((await call("GET", "/billing", pro.token)).body).toMatchObject({ plan: "pro", games: 10 });

    // Cancelling: dashboards close and the games' tokens stop working.
    const [tele] = await db.query<{ id: string }>("SELECT id FROM telemetry_projects WHERE account_id = $1 LIMIT 1", [creator.id]);
    expect((await call("GET", `/telemetry/${tele.id}/summary`, creator.token)).status).toBe(200);
    await billing.handle({ event_id: "evt_cancel", event_type: "subscription.canceled", occurred_at: new Date(Date.now() + 1000).toISOString(), data: { id: `sub_${creator.id}`, status: "canceled" } });
    expect((await call("GET", `/telemetry/${tele.id}/summary`, creator.token)).body).toMatchObject({ error: "plan_required" });
    expect((await db.query("SELECT 1 FROM telemetry_projects WHERE account_id = $1 AND revoked_at IS NULL", [creator.id])).length).toBe(0);

    // Without billing configured, everyone counts as Studio (open beta).
    const open = new Entitlements(db, null);
    expect(await open.features(free.id)).toMatchObject({ plan: "studio", enforced: false });
    await expect(open.require(free.id, "autonomy")).resolves.toBeUndefined();
  });
});
