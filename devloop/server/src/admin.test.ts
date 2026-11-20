import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Admin, adminEmails, SpendAlarm } from "./admin.js";
import { Notifier } from "./alerts.js";
import { Auth } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { testDb } from "./testdb.js";

let db: Db | undefined;
let server: Server | undefined;
afterEach(async () => {
  if (server) await new Promise((done) => server!.close(done));
  if (db) await db.close();
  server = undefined;
  db = undefined;
});

describe("operators (F6.1) and the spend alarm (F6.2)", () => {
  it("parses the operator list", () => {
    expect([...adminEmails(" Ops@devloop.test, not-an-email ,b@x.io")]).toEqual(["ops@devloop.test", "b@x.io"]);
    expect(adminEmails(undefined).size).toBe(0);
  });

  it("only operators see the totals, and the totals carry no customer content", async () => {
    db = await testDb();
    const d = db;
    await migrate(d);
    const outbox: string[] = [];
    const auth = new Auth(d, "admin-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const admin = new Admin(d, adminEmails("ops@devloop.test"));
    server = createServer(app({ version: "t", db: d, auth, admin }));
    await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const http = async (method: string, path: string, token?: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    const signIn = async (email: string) => {
      await http("POST", "/auth/start", undefined, { email });
      return (await http("POST", "/auth/verify", undefined, { email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body;
    };
    const ops = await signIn("ops@devloop.test");
    const ana = await signIn("ana@devloop.test");
    expect((await http("GET", "/me", ops.accessToken)).body.admin).toBe(true);
    expect((await http("GET", "/me", ana.accessToken)).body.admin).toBe(false);
    expect(await http("GET", "/admin/overview", ana.accessToken)).toMatchObject({ status: 403, body: { error: "not_admin" } });

    // Ana runs a session (US$ 0.10 of AI, US$ 0.13 charged) and one fails.
    const [account] = await d.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'ana@devloop.test'");
    const [device] = await d.query<{ id: string }>("SELECT id FROM devices WHERE account_id = $1", [account.id]);
    const [ok] = await d.query<{ id: string }>("INSERT INTO agent_sessions (account_id, device_id, task, status) VALUES ($1, $2, 'secret task text', 'done') RETURNING id", [account.id, device.id]);
    await d.query("INSERT INTO agent_sessions (account_id, device_id, task, status) VALUES ($1, $2, 'another', 'failed')", [account.id, device.id]);
    await d.query("INSERT INTO usage_events (account_id, session_id, kind, model, cost_usd) VALUES ($1, $2, 'agent_turn', 'claude-opus-5-5', 0.1)", [account.id, ok.id]);
    await d.query("INSERT INTO wallets (account_id, balance_micros) VALUES ($1, 0)", [account.id]);
    await d.query("INSERT INTO wallet_entries (account_id, kind, amount_micros, balance_after_micros, unpaid_micros, session_id) VALUES ($1, 'charge', -120000, 0, 10000, $2)", [account.id, ok.id]);

    const overview = (await http("GET", "/admin/overview?days=7", ops.accessToken)).body;
    expect(overview.accounts).toMatchObject({ total: 2, new: 2, paying: 0 });
    expect(overview.totals).toMatchObject({ sessions: 2, failed: 1, costUsd: 0.1, chargedUsd: 0.13, marginUsd: 0.03, unpaidUsd: 0.01 });
    expect(overview.perDay).toHaveLength(7);
    expect(overview.topAccounts[0]).toEqual({ account: account.id.slice(0, 8), usd: 0.1 });
    expect(JSON.stringify(overview)).not.toContain("secret task text");
    expect(JSON.stringify(overview)).not.toContain("ana@devloop.test");

    // The alarm: above the limit, each operator gets one notice a day.
    const notifier = new Notifier(d);
    expect(await new SpendAlarm(admin, d, notifier, adminEmails("ops@devloop.test"), 0.5).tick()).toBe(false);
    const alarm = new SpendAlarm(admin, d, notifier, adminEmails("ops@devloop.test"), 0.05);
    expect(await alarm.tick()).toBe(true);
    expect(await alarm.tick()).toBe(false);
    const [opsAccount] = await d.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'ops@devloop.test'");
    const notices = await notifier.list(opsAccount.id);
    expect(notices.unread).toBe(1);
    expect((await notifier.list(account.id)).unread).toBe(0);
  });
});
