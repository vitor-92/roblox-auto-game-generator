import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { MAX_KEYS, mergeBatch, RateLimiter, Telemetry, validateBatch, validDay } from "./telemetry.js";
import { testDb } from "./testdb.js";

const PROJECT = "a".repeat(32);
const today = () => new Date().toISOString().slice(0, 10);

describe("telemetry rules", () => {
  it("accepts today and two days back, nothing older or far ahead", () => {
    const now = new Date("2026-11-20T12:00:00Z");
    expect(validDay("2026-11-20", now)).toBe(true);
    expect(validDay("2026-11-18", now)).toBe(true);
    expect(validDay("2026-11-17", now)).toBe(false);
    expect(validDay("2026-11-22", now)).toBe(false);
    expect(validDay("20/11/2026", now)).toBe(false);
  });

  it("validates names, values and sizes; only counts", () => {
    expect(validateBatch({ sums: { dau: 3, coins_sum: 120 }, maxes: { ccu: 4 }, errors: { "Script x:12: nil": 2 } })).toEqual({
      sums: { dau: 3, coins_sum: 120 },
      maxes: { ccu: 4 },
      errors: { "Script x:12: nil": 2 },
    });
    expect(validateBatch({ sums: { "Player 123": 1 } })).toMatch(/invalid name/);
    expect(validateBatch({ sums: { dau: "3" } })).toMatch(/must be a number/);
    expect(validateBatch({ sums: Object.fromEntries(Array.from({ length: MAX_KEYS + 1 }, (_, i) => [`k${i}`, 1])) })).toMatch(/more than/);
    expect(validateBatch({ errors: { ["x".repeat(121)]: 1 } })).toMatch(/invalid name/);
    expect(validateBatch({ sums: { dau: Infinity } })).toMatch(/must be a number/);
  });

  it("merges like the game's Metrics module: sums add, maxes keep the highest, errors add", () => {
    const day = { sums: { dau: 2 }, maxes: { ccu: 5 }, errors: { boom: 1 } };
    expect(mergeBatch(day, { sums: { dau: 3, sessions: 4 }, maxes: { ccu: 3 }, errors: { boom: 2, other: 1 } })).toEqual({
      sums: { dau: 5, sessions: 4 },
      maxes: { ccu: 5 },
      errors: { boom: 3, other: 1 },
    });
  });

  it("limits requests per token per minute", () => {
    let t = 0;
    const limiter = new RateLimiter(3, () => t);
    expect([1, 2, 3, 4].map(() => limiter.allow("a"))).toEqual([true, true, true, false]);
    expect(limiter.allow("b")).toBe(true);
    t = 60_000;
    expect(limiter.allow("a")).toBe(true);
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

describe("ingest over HTTP", () => {
  it("a game sends batches with its token; wrong token, bad batch and too many requests are refused", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "telemetry-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const telemetry = new Telemetry(db, new RateLimiter(5));
    server = createServer(app({ version: "t", db, auth, telemetry }));
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, headers: Record<string, string> = {}, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...headers }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    const signIn = async (email: string) => {
      await call("POST", "/auth/start", {}, { email });
      return (await call("POST", "/auth/verify", {}, { email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body.accessToken as string;
    };
    const owner = await signIn("game@devloop.test");
    const made = (await call("POST", "/telemetry", { authorization: `Bearer ${owner}` }, { projectId: PROJECT, name: "Fish" })).body;
    expect(made.token).toMatch(/^dlt_/);
    const game = { authorization: `Bearer ${made.token}` };

    expect((await call("POST", "/ingest", game, { day: today(), batch: { sums: { dau: 2, sessions: 3 }, maxes: { ccu: 2 } } })).body).toEqual({ day: today(), batches: 1 });
    expect((await call("POST", "/ingest", game, { day: today(), batch: { sums: { dau: 1 }, maxes: { ccu: 5 }, errors: { boom: 1 } } })).body.batches).toBe(2);
    const days = (await call("GET", `/telemetry/${made.id}/days`, { authorization: `Bearer ${owner}` })).body.days;
    expect(days).toEqual([{ day: today(), sums: { dau: 3, sessions: 3 }, maxes: { ccu: 5 }, errors: { boom: 1 } }]);
    const summary = (await call("GET", `/telemetry/${made.id}/summary`, { authorization: `Bearer ${owner}` })).body;
    expect(summary.totals).toMatchObject({ players: 3, sessions: 3 });
    expect(summary.topErrors).toEqual([{ message: "boom", count: 1 }]);

    expect(await call("POST", "/ingest", { authorization: "Bearer dlt_wrongwrongwrongwrongwrong" }, { day: today(), batch: {} })).toMatchObject({ status: 401, body: { error: "invalid_token" } });
    expect(await call("POST", "/ingest", {}, { day: today(), batch: {} })).toMatchObject({ status: 401 });
    expect(await call("POST", "/ingest", game, { day: today(), batch: { sums: { "user 42": 1 } } })).toMatchObject({ status: 400, body: { error: "invalid_batch" } });
    expect(await call("POST", "/ingest", game, { day: "2020-01-01", batch: {} })).toMatchObject({ status: 400, body: { error: "invalid_batch" } });
    // Five requests a minute in this test: the fifth passes, the sixth waits.
    expect((await call("POST", "/ingest", game, { day: today(), batch: {} })).status).toBe(202);
    expect(await call("POST", "/ingest", game, { day: today(), batch: {} })).toMatchObject({ status: 429, body: { error: "rate_limited" } });

    // Another account sees nothing of this game; the owner lists it without the token.
    const other = await signIn("other@devloop.test");
    expect((await call("GET", `/telemetry/${made.id}/days`, { authorization: `Bearer ${other}` })).body.days).toEqual([]);
    const listed = (await call("GET", "/telemetry", { authorization: `Bearer ${owner}` })).body.games;
    expect(listed).toMatchObject([{ name: "Fish", projectId: PROJECT, revoked: false, lastDay: today() }]);
    expect(JSON.stringify(listed)).not.toContain(made.token);

    // Revoked: the token stops working; a new one replaces it.
    expect((await call("DELETE", `/telemetry/${made.id}`, { authorization: `Bearer ${owner}` })).status).toBe(200);
    const fresh = new Telemetry(db, new RateLimiter(5));
    await expect(fresh.ingest(game.authorization, { day: today(), batch: {} })).rejects.toMatchObject({ code: "invalid_token" });
    const again = (await call("POST", "/telemetry", { authorization: `Bearer ${owner}` }, { projectId: PROJECT, name: "Fish" })).body;
    expect(again.id).toBe(made.id);
    expect(await fresh.ingest(`Bearer ${again.token}`, { day: today(), batch: { sums: { dau: 1 } } })).toMatchObject({ batches: 4 });
  });
});
