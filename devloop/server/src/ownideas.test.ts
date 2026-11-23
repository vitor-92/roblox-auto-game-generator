import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { Billing, priceMap } from "./billing.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { fitSchema, loadCriteria } from "./ideas.js";
import { SessionManager } from "./manager.js";
import { Entitlements } from "./plans.js";
import { testDb } from "./testdb.js";

let db: Db;
let server: Server;
afterEach(async () => {
  if (server) await new Promise((r) => server.close(r));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

describe("answers from the creator's computer", () => {
  it("keep only what the schema asks for", () => {
    const schema = {
      type: "object",
      properties: { title: { type: "string" }, score: { type: "integer" }, ok: { type: "boolean" }, inner: { type: "object", properties: { a: { type: "string" } } } },
    };
    expect(fitSchema({ title: "x".repeat(10_000), score: "3.4", ok: "yes", extra: "drop", inner: { a: 1, b: 2 } }, schema)).toEqual({ title: "x".repeat(6000), score: 3, ok: false, inner: { a: "" } });
    expect(fitSchema(null, schema)).toEqual({ title: "", score: 0, ok: false, inner: { a: "" } });
  });
});

describe("ideas on the creator's own Claude plan", () => {
  it("the app answers each model call; nothing is charged and no free idea is used", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "ownideas-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const billing = new Billing(db, priceMap(JSON.stringify({ pri_c: "creator" })));
    const criteria = loadCriteria();
    const scores = {
      requirements: Object.fromEntries(criteria.requirements.map((r) => [r.id, true])),
      scores: Object.fromEntries(criteria.criteria.map((c) => [c.id, 3])),
      reasons: Object.fromEntries(criteria.criteria.map((c) => [c.id, "ok"])),
    };
    const idea = { title: "Forest Dash", pitch: "P", coreAction: "C", firstMinute: "F", loop: "L", comeBack: "B", social: "S", monetization: "M", risks: "R" };
    const manager = new SessionManager({
      db,
      bridgeFor: () => undefined,
      // PilotBlox's own model account is never used on this path, and the testing cap is spent.
      createMessage: async () => {
        throw new Error("charged call");
      },
      spendCapUsd: 0,
      entitlements: new Entitlements(db, billing),
    });
    server = createServer(app({ version: "t", db, auth, manager }));
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, token: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", authorization: `Bearer ${token}` }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    const signIn = async (email: string) => {
      await fetch(`${base}/auth/start`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email }) });
      const res = await fetch(`${base}/auth/verify`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true, machine: "b".repeat(64) }) });
      return ((await res.json()) as { accessToken: string }).accessToken;
    };
    const ana = await signIn("ana@devloop.test");
    const bia = await signIn("bia@devloop.test");

    const started = await call("POST", "/ideas", ana, { theme: "forest runner", language: "pt", live: true, own: "claude" });
    expect(started).toMatchObject({ status: 202, body: { own: "claude" } });
    const jobId = started.body.jobId as string;

    let answered = 0;
    for (let i = 0; i < 50; i++) {
      const job = (await call("GET", `/ideas/jobs/${jobId}`, ana)).body;
      if (job.stage === "done") {
        expect(job.idea).toMatchObject({ idea: { title: "Forest Dash" }, verdict: "toy_test" });
        break;
      }
      for (const step of job.steps ?? []) {
        expect(step.schema).toMatchObject({ type: "object" });
        // Another account cannot answer this idea's calls.
        expect((await call("POST", `/ideas/jobs/${jobId}/steps/${step.id}`, bia, { answer: idea })).status).toBe(404);
        const answer = String(step.system).includes("# Blind idea score") ? scores : idea;
        expect((await call("POST", `/ideas/jobs/${jobId}/steps/${step.id}`, ana, { answer })).status).toBe(200);
        answered++;
      }
      await new Promise((r) => setTimeout(r, 20));
    }
    // The concept, the first score and two more scorers near the cut.
    expect(answered).toBe(4);
    const [row] = await db.query<{ cost_usd: number; free: boolean }>("SELECT cost_usd, free FROM ideas");
    expect(row).toMatchObject({ cost_usd: 0, free: false });
    expect((await db.query<{ n: number }>("SELECT count(*)::int AS n FROM wallet_entries")).at(0)?.n ?? 0).toBe(0);

    // The plan's limit on the creator's computer ends the idea with its own reason.
    const second = (await call("POST", "/ideas", ana, { theme: "x", live: true, own: "claude" })).body.jobId as string;
    let failed: Record<string, any> | undefined;
    for (let i = 0; i < 50 && !failed; i++) {
      const job = (await call("GET", `/ideas/jobs/${second}`, ana)).body;
      if (job.stage === "failed") failed = job;
      for (const step of job.steps ?? []) await call("POST", `/ideas/jobs/${second}/steps/${step.id}`, ana, { error: "claude_limit", message: "You've hit your limit" });
      await new Promise((r) => setTimeout(r, 20));
    }
    expect(failed?.error).toMatchObject({ code: "claude_limit" });
  });
});
