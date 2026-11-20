import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth, MAX_DEVICES } from "./auth.js";
import { Billing, priceMap } from "./billing.js";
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

const SITE = "https://devloop.test";

async function harness() {
  db = await testDb();
  const d = db;
  await migrate(d);
  const outbox: string[] = [];
  const auth = new Auth(d, "site-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
  const billing = new Billing(d, priceMap(JSON.stringify({ pri_c: "creator" })));
  const cancelled: string[] = [];
  server = createServer(
    app({ version: "t", db: d, auth, billing: { billing, checkout: null, prices: { pri_c: "creator" }, cancel: async (id) => void cancelled.push(id) }, siteOrigins: [SITE] }),
  );
  await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  const http = async (method: string, path: string, options: { token?: string; body?: unknown; origin?: string; ip?: string } = {}) => {
    const res = await fetch(base + path, {
      method,
      headers: {
        "content-type": "application/json",
        ...(options.token ? { authorization: `Bearer ${options.token}` } : {}),
        ...(options.origin ? { origin: options.origin } : {}),
        ...(options.ip ? { "x-forwarded-for": options.ip } : {}),
      },
      body: options.body === undefined ? undefined : JSON.stringify(options.body),
    });
    const text = await res.text();
    return { status: res.status, headers: res.headers, body: (text ? JSON.parse(text) : {}) as Record<string, any> };
  };
  const signIn = async (email: string, kind?: "web") => {
    await http("POST", "/auth/start", { body: { email } });
    return http("POST", "/auth/verify", { body: { email, code: outbox.at(-1), deviceName: kind ? "Browser" : "PC", kind, acceptTerms: true } });
  };
  return { d, http, signIn, billing, cancelled };
}

describe("website support (F4.7)", () => {
  it("answers the site's origin only, preflight included", async () => {
    const h = await harness();
    const allowed = await h.http("GET", "/health", { origin: SITE });
    expect(allowed.headers.get("access-control-allow-origin")).toBe(SITE);
    const other = await h.http("GET", "/health", { origin: "https://evil.test" });
    expect(other.headers.get("access-control-allow-origin")).toBeNull();
    expect((await h.http("OPTIONS", "/me", { origin: SITE })).status).toBe(204);
    expect((await h.http("OPTIONS", "/me", { origin: "https://evil.test" })).status).toBe(403);
  });

  it("a browser session is not one of the 3 computers, and only the newest few stay", async () => {
    const h = await harness();
    const email = "w@devloop.test";
    for (let i = 0; i < MAX_DEVICES; i++) expect((await h.signIn(email)).status).toBe(200);
    expect((await h.signIn(email)).body.error).toBe("device_limit");
    const webs = [];
    for (let i = 0; i < 4; i++) {
      // Codes are limited to 5 an hour per e-mail; this test signs in 8 times.
      await h.d.query("DELETE FROM login_codes");
      const web = await h.signIn(email, "web");
      expect(web.status).toBe(200);
      webs.push(web.body);
    }
    const me = (await h.http("GET", "/me", { token: webs[3].accessToken })).body;
    expect(me.devices).toHaveLength(MAX_DEVICES);
    expect(me.webSessions).toHaveLength(3);
    // The oldest browser was signed out: its refresh token no longer works.
    expect((await h.http("POST", "/auth/refresh", { body: { deviceId: webs[0].deviceId, refreshToken: webs[0].refreshToken } })).status).toBe(401);
    expect((await h.http("POST", "/auth/refresh", { body: { deviceId: webs[3].deviceId, refreshToken: webs[3].refreshToken } })).status).toBe(200);
    const [row] = await h.d.query<{ machine_hash: string | null }>("SELECT machine_hash FROM devices WHERE id = $1", [webs[3].deviceId]);
    expect(row.machine_hash).toBeNull();
  });

  it("waiting list: valid e-mails once, a few a minute per address", async () => {
    const h = await harness();
    expect((await h.http("POST", "/waitlist", { body: { email: " Ana@Devloop.test ", language: "pt" }, ip: "1.1.1.1" })).status).toBe(202);
    expect((await h.http("POST", "/waitlist", { body: { email: "ana@devloop.test", language: "en" }, ip: "1.1.1.1" })).status).toBe(202);
    expect((await h.http("POST", "/waitlist", { body: { email: "not-an-email" }, ip: "1.1.1.1" })).body.error).toBe("invalid_email");
    expect(await h.d.query("SELECT email, language FROM waitlist")).toEqual([{ email: "ana@devloop.test", language: "pt" }]);
    await h.http("POST", "/waitlist", { body: { email: "b@devloop.test" }, ip: "1.1.1.1" });
    await h.http("POST", "/waitlist", { body: { email: "c@devloop.test" }, ip: "1.1.1.1" });
    expect((await h.http("POST", "/waitlist", { body: { email: "d@devloop.test" }, ip: "1.1.1.1" })).status).toBe(429);
    expect((await h.http("POST", "/waitlist", { body: { email: "d@devloop.test" }, ip: "2.2.2.2" })).status).toBe(202);
  });

  it("cancels the account's subscription at the end of the period", async () => {
    const h = await harness();
    const web = (await h.signIn("c@devloop.test", "web")).body;
    expect((await h.http("POST", "/billing/cancel", { token: web.accessToken })).status).toBe(404);
    const [account] = await h.d.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'c@devloop.test'");
    await h.billing.handle({ event_id: "evt_c", event_type: "subscription.activated", occurred_at: new Date().toISOString(), data: { id: "sub_c1", status: "active", custom_data: { accountId: account.id }, items: [{ price: { id: "pri_c" } }] } });
    expect((await h.http("POST", "/billing/cancel", { token: web.accessToken })).status).toBe(202);
    expect(h.cancelled).toEqual(["sub_c1"]);
  });
});
