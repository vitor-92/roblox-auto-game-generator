import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Notifier } from "./alerts.js";
import { Auth } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { closeTelemetry, purgeOldMetrics } from "./lifecycle.js";
import { Telemetry } from "./telemetry.js";
import { testDb } from "./testdb.js";

let db: Db;
let server: Server;
afterEach(async () => {
  if (server) await new Promise((r) => server.close(r));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

describe("account data lifecycle (LGPD)", () => {
  it("export, 90-day purge, telemetry closed on cancel, and deletion of everything", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "lifecycle-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const telemetry = new Telemetry(db);
    server = createServer(app({ version: "t", db, auth, telemetry, notifier: new Notifier(db) }));
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, token?: string, body?: unknown, headers: Record<string, string> = {}) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    await call("POST", "/auth/start", undefined, { email: "life@devloop.test" });
    const me = (await call("POST", "/auth/verify", undefined, { email: "life@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true })).body;
    const [account] = await db.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'life@devloop.test'");

    // Some data in most tables.
    const made = (await call("POST", "/telemetry", me.accessToken, { projectId: "a".repeat(32), name: "Fish" })).body;
    const today = new Date().toISOString().slice(0, 10);
    expect((await call("POST", "/ingest", undefined, { day: today, batch: { sums: { dau: 3 } } }, { authorization: `Bearer ${made.token}` })).status).toBe(202);
    await db.query("INSERT INTO metric_days (telemetry_id, day, sums) VALUES ($1, (now() - interval '120 days')::date, '{\"dau\":1}')", [made.id]);
    await db.query("INSERT INTO usage_events (account_id, kind, model, cost_usd) VALUES ($1, 'idea', 'claude-opus-5-5', 0.2)", [account.id]);
    await db.query("INSERT INTO notifications (account_id, kind, title, body) VALUES ($1, 'published', 'Saved version published', 'v24')", [account.id]);
    await db.query("INSERT INTO agent_sessions (account_id, task, status, run) VALUES ($1, 'add a bonus', 'done', '{\"finalText\":\"Added it.\",\"costUsd\":0.05}')", [account.id]);

    // Export: everything readable, nothing secret.
    const exported = (await call("GET", "/account/export", me.accessToken)).body;
    expect(exported.account.email).toBe("life@devloop.test");
    expect(exported.devices).toMatchObject([{ name: "PC" }]);
    expect(exported.sessions).toMatchObject([{ task: "add a bonus", summary: "Added it.", price_usd: 0.065 }]);
    expect(exported.usage).toMatchObject([{ kind: "idea", price_usd: 0.26 }]);
    expect(exported.usage).toHaveLength(1);
    expect(exported.notifications).toHaveLength(1);
    expect(exported.telemetry.map((r: { day: string }) => r.day)).toContain(today);
    const text = JSON.stringify(exported);
    expect(text).not.toContain(made.token);
    expect(text).not.toMatch(/refresh_hash|token_hash|code_hash/);
    // Prices only: never our real AI cost or token counts (they would give the margin away).
    expect(text).not.toMatch(/cost_usd|cost_micros|input_tokens|output_tokens|cache_read/);

    // 90 days of telemetry are kept, older days go.
    expect(await purgeOldMetrics(db)).toBe(1);
    expect((await db.query("SELECT day FROM metric_days")).length).toBe(1);

    // Cancelling closes the game's telemetry: the token stops working.
    expect(await closeTelemetry(db, account.id)).toBe(1);
    expect((await call("POST", "/ingest", undefined, { day: today, batch: {} }, { authorization: `Bearer ${made.token}` })).status).toBe(401);

    // Deletion needs the e-mail typed, then removes the account and everything under it.
    expect(await call("POST", "/account/delete", me.accessToken, { confirmEmail: "someone@else.test" })).toMatchObject({ status: 400, body: { error: "confirm_email" } });
    expect((await call("POST", "/account/delete", me.accessToken, { confirmEmail: "LIFE@devloop.test" })).body).toEqual({ deleted: true });
    for (const table of ["accounts", "devices", "agent_sessions", "usage_events", "notifications", "telemetry_projects", "metric_days", "login_codes"]) {
      expect((await db.query(`SELECT count(*)::int AS n FROM ${table}`))[0], table).toEqual({ n: 0 });
    }
    expect((await call("GET", "/me", me.accessToken)).status).toBe(401);
  });
});
