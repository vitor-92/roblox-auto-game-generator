import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { readPolishInput, toDraft } from "./cards.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { audienceOf } from "./ideas.js";
import { SessionManager } from "./manager.js";
import { loadSkill } from "./skills.js";
import { testDb } from "./testdb.js";

let db: Db;
let server: Server;
afterEach(async () => {
  if (server) await new Promise((r) => server.close(r));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

describe("board cards", () => {
  it("read what the app sends and keep the model's card sane", () => {
    expect(readPolishInput({ text: "  " })).toBeNull();
    expect(readPolishInput({ text: "x".repeat(2001) })).toBeNull();
    expect(readPolishInput({ text: "mais rapido", language: "pt", audience: "  9 a 12\n anos ", game: "Critter Trail" })).toEqual({
      text: "mais rapido",
      game: "Critter Trail",
      audience: "9 a 12 anos",
      language: "Brazilian Portuguese",
    });
    expect(toDraft({ title: "T".repeat(200), detail: "d", why: "w", size: "XL", human: "yes" })).toEqual({ title: "T".repeat(120), detail: "d", why: "w", size: "M", human: false });
    expect(audienceOf(42)).toBe("");
  });

  it("the board's two kinds of run have their own instructions and the craft notes", () => {
    expect(loadSkill("board_check")).toContain("# Check for improvements");
    expect(loadSkill("card")).toContain("# Do one card");
    for (const kind of ["board_check", "card"] as const) expect(loadSkill(kind)).toContain("# Roblox craft notes");
  });

  it("a card is improved on the creator's own Claude plan without charging", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "cards-test-secret-0123456789-0123456789-01", async (_e, code) => void outbox.push(code));
    const manager = new SessionManager({
      db,
      bridgeFor: () => undefined,
      createMessage: async () => {
        throw new Error("charged call");
      },
      spendCapUsd: 0,
    });
    server = createServer(app({ version: "t", db, auth, manager }));
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, token: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", authorization: `Bearer ${token}` }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    await fetch(`${base}/auth/start`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email: "ana@devloop.test" }) });
    const verify = await fetch(`${base}/auth/verify`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ email: "ana@devloop.test", code: outbox.at(-1), deviceName: "PC", acceptTerms: true, machine: "c".repeat(64) }),
    });
    const token = ((await verify.json()) as { accessToken: string }).accessToken;

    expect((await call("POST", "/cards/polish", token, { text: " ", own: "claude" })).body.error).toBe("invalid_task");
    const started = await call("POST", "/cards/polish", token, { text: "corrida mais rapida", language: "pt", audience: "9-12", own: "claude" });
    expect(started).toMatchObject({ status: 202, body: { own: "claude" } });
    const jobId = started.body.jobId as string;
    let card: Record<string, unknown> | undefined;
    for (let i = 0; i < 50 && !card; i++) {
      const job = (await call("GET", `/ideas/jobs/${jobId}`, token)).body;
      if (job.stage === "done") card = job.idea;
      for (const step of job.steps ?? []) {
        expect(String(step.system)).toContain("# Improve a card");
        expect(String(step.user)).toContain("Players the creator wants: 9-12");
        await call("POST", `/ideas/jobs/${jobId}/steps/${step.id}`, token, { answer: { title: "Speed up the trail", detail: "d", why: "w", size: "S", human: false } });
      }
      await new Promise((r) => setTimeout(r, 20));
    }
    expect(card).toEqual({ title: "Speed up the trail", detail: "d", why: "w", size: "S", human: false });

    // On the creator's ChatGPT plan the same job is answered by Codex.
    const codex = await call("POST", "/cards/polish", token, { text: "loja maior", own: "codex" });
    expect(codex).toMatchObject({ status: 202, body: { own: "codex" } });
    for (let i = 0; i < 50; i++) {
      const job = (await call("GET", `/ideas/jobs/${codex.body.jobId}`, token)).body;
      if (job.steps?.length) {
        expect(job.own).toBe("codex");
        await call("POST", `/ideas/jobs/${codex.body.jobId}/steps/${job.steps[0].id}`, token, { error: "codex_limit", message: "usage limit" });
      }
      if (job.stage === "failed") {
        expect(job.error).toMatchObject({ code: "codex_limit" });
        break;
      }
      await new Promise((r) => setTimeout(r, 20));
    }
  });
});
