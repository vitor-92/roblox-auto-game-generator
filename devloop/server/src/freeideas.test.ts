import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { Billing, priceMap } from "./billing.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { loadCriteria } from "./ideas.js";
import { SessionManager } from "./manager.js";
import { Entitlements, FREE_IDEAS } from "./plans.js";
import { testDb } from "./testdb.js";

let db: Db;
let server: Server;
afterEach(async () => {
  if (server) await new Promise((r) => server.close(r));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

describe("free plan ideas (gap 3)", () => {
  it("two per account, two per computer, unlimited on a paid plan", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "freeideas-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const prices = priceMap(JSON.stringify({ pri_c: "creator" }));
    const billing = new Billing(db, prices);
    const criteria = loadCriteria();
    const scores = {
      requirements: Object.fromEntries(criteria.requirements.map((r) => [r.id, true])),
      scores: Object.fromEntries(criteria.criteria.map((c) => [c.id, 2])),
      reasons: Object.fromEntries(criteria.criteria.map((c) => [c.id, "ok"])),
    };
    const idea = { title: "T", pitch: "P", coreAction: "C", firstMinute: "F", loop: "L", comeBack: "B", social: "S", monetization: "M", risks: "R" };
    const manager = new SessionManager({
      db,
      bridgeFor: () => undefined,
      // The scorer is told apart by its instructions (an idea near the cut gets three of them).
      createMessage: async (params) =>
        ({ id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason: "end_turn", content: [{ type: "text", text: JSON.stringify(String(params.system).includes("# Blind idea score") ? scores : idea) }], usage: { input_tokens: 10, output_tokens: 5, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } }) as unknown as Anthropic.Beta.BetaMessage,
      spendCapUsd: 10,
      entitlements: new Entitlements(db, billing),
    });
    server = createServer(app({ version: "t", db, auth, manager }));
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const post = async (path: string, body: unknown, token?: string) => {
      const res = await fetch(base + path, { method: "POST", headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    const signIn = async (email: string, machine: string) => {
      await post("/auth/start", { email });
      return (await post("/auth/verify", { email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true, machine })).body.accessToken as string;
    };
    const HOME = "a".repeat(64);

    const ana = await signIn("ana@devloop.test", HOME);
    for (let i = 0; i < FREE_IDEAS; i++) expect((await post("/ideas", { theme: "fish" }, ana)).status).toBe(201);
    expect(await post("/ideas", { theme: "fish" }, ana)).toMatchObject({ status: 402, body: { error: "idea_limit", needed: "creator" } });
    // The live way (the app's) answers the same refusal, not a server error.
    expect(await post("/ideas", { theme: "fish", live: true }, ana)).toMatchObject({ status: 402, body: { error: "idea_limit", needed: "creator" } });

    // A second free account on the same computer gets none.
    const bia = await signIn("bia@devloop.test", HOME);
    expect(await post("/ideas", { theme: "fish" }, bia)).toMatchObject({ status: 402, body: { error: "idea_limit" } });

    // Another computer is another allowance.
    const caio = await signIn("caio@devloop.test", "b".repeat(64));
    expect((await post("/ideas", { theme: "fish" }, caio)).status).toBe(201);

    // A paid account on the same computer is not limited, and its ideas do not count as free.
    const dani = await signIn("dani@devloop.test", HOME);
    const [account] = await db.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'dani@devloop.test'");
    await billing.handle({ event_id: "evt_d", event_type: "subscription.activated", occurred_at: new Date().toISOString(), data: { id: "sub_d", status: "active", custom_data: { accountId: account.id }, items: [{ price: { id: "pri_c" } }] } });
    for (let i = 0; i < 3; i++) expect((await post("/ideas", { theme: "fish" }, dani)).status).toBe(201);
    expect((await db.query<{ n: number }>("SELECT count(*)::int AS n FROM ideas WHERE free"))[0].n).toBe(FREE_IDEAS + 1);

    // Parallel requests from one account: one idea runs, the others wait their turn (F5.11).
    const fia = await signIn("fia@devloop.test", "c".repeat(64));
    const parallel = await Promise.all([1, 2, 3, 4, 5].map(() => post("/ideas", { theme: "fish" }, fia)));
    expect(parallel.filter((r) => r.status === 201).length).toBeLessThanOrEqual(FREE_IDEAS);
    expect(parallel.every((r) => r.status === 201 || r.body.error === "busy" || r.body.error === "idea_limit")).toBe(true);
    const [fiaIdeas] = await db.query<{ n: number }>("SELECT count(*)::int AS n FROM ideas i JOIN accounts a ON a.id = i.account_id WHERE a.email = 'fia@devloop.test'");
    expect(fiaIdeas.n).toBeLessThanOrEqual(FREE_IDEAS);

    // A malformed machine id is not stored, and without a computer there are no free ideas.
    await signIn("eva@devloop.test", "not-a-hash");
    expect((await db.query<{ machine_hash: string | null }>("SELECT d.machine_hash FROM devices d JOIN accounts a ON a.id = d.account_id WHERE a.email = 'eva@devloop.test'"))[0].machine_hash).toBeNull();
    const eva = await signIn("eva2@devloop.test", "not-a-hash");
    expect(await post("/ideas", { theme: "fish" }, eva)).toMatchObject({ status: 402, body: { error: "idea_limit" } });
  });
});
