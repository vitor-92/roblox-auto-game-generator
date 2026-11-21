import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth, MAX_DEVICES } from "./auth.js";
import { Billing, priceMap } from "./billing.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { attribution, sourcesSince } from "./sources.js";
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
  return { d, http, signIn, billing, cancelled, outbox };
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

  it("origins (U4): tags cleaned, visits counted, sign-ups keep where they came from", async () => {
    expect(attribution({ ref: " YouTube-Ana ", utm_source: "x", utm_campaign: "Launch Week" })).toEqual({ source: "youtube-ana", utm: { utm_source: "x", utm_campaign: "launch week" } });
    expect(attribution({ utm_source: "reddit", utm_medium: "<script>" })).toEqual({ source: "reddit", utm: { utm_source: "reddit" } });
    expect(attribution({ referrer: "www.Google.com" })).toEqual({ source: "google.com", utm: null });
    expect(attribution({ referrer: "https://evil/<x>", ref: "a".repeat(65) })).toEqual({ source: "direct", utm: null });
    expect(attribution(undefined)).toEqual({ source: "direct", utm: null });

    const h = await harness();
    for (const source of [{ ref: "yt" }, { ref: "yt" }, {}, undefined]) expect((await h.http("POST", "/visit", { body: { source }, ip: "3.3.3.3" })).status).toBe(202);
    await h.http("POST", "/waitlist", { body: { email: "w1@devloop.test", source: { ref: "yt", utm_campaign: "beta" } }, ip: "4.4.4.4" });
    await h.http("POST", "/waitlist", { body: { email: "w2@devloop.test" }, ip: "4.4.4.4" });
    expect(await h.d.query("SELECT email, source, utm FROM waitlist ORDER BY email")).toEqual([
      { email: "w1@devloop.test", source: "yt", utm: { utm_campaign: "beta" } },
      { email: "w2@devloop.test", source: "direct", utm: null },
    ]);

    // A new account takes the site's tags; without them, the waiting list's origin; the app sends none.
    const verify = async (email: string, source?: unknown) => {
      await h.http("POST", "/auth/start", { body: { email } });
      const { outbox } = h;
      return h.http("POST", "/auth/verify", { body: { email, code: outbox.at(-1), deviceName: "Browser", kind: "web", acceptTerms: true, source } });
    };
    expect((await verify("w1@devloop.test", {})).status).toBe(200);
    expect((await verify("n1@devloop.test", { utm_source: "tiktok" })).status).toBe(200);
    expect((await verify("n2@devloop.test")).status).toBe(200);
    // Signing in again does not change the origin.
    expect((await verify("n1@devloop.test", { ref: "other" })).status).toBe(200);
    expect(await h.d.query("SELECT email, source FROM accounts ORDER BY email")).toEqual([
      { email: "n1@devloop.test", source: "tiktok" },
      { email: "n2@devloop.test", source: null },
      { email: "w1@devloop.test", source: "yt" },
    ]);

    const rows = await sourcesSince(h.d, new Date(Date.now() - 86_400_000).toISOString());
    expect(rows).toEqual([
      { source: "direct", visits: 2, waitlist: 1, accounts: 1, paying: 0 },
      { source: "yt", visits: 2, waitlist: 1, accounts: 1, paying: 0 },
      { source: "tiktok", visits: 0, waitlist: 0, accounts: 1, paying: 0 },
    ]);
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

  it("a website session cannot run the agent or open the bridge (F5.11)", async () => {
    const h = await harness();
    const web = (await h.signIn("scope@devloop.test", "web")).body;
    for (const [method, path] of [["POST", "/sessions"], ["POST", "/ideas"], ["POST", "/autonomy"], ["POST", "/schedules"]]) {
      expect((await h.http(method, path, { token: web.accessToken, body: {} })).body.error, path).toBe("app_only");
    }
    // Account management still works from the website.
    expect((await h.http("GET", "/me", { token: web.accessToken })).status).toBe(200);
  });

  it("a second subscription does not overwrite the current one (F5.11)", async () => {
    const h = await harness();
    const web = (await h.signIn("two@devloop.test", "web")).body;
    const [account] = await h.d.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'two@devloop.test'");
    const event = (id: string, sub: string, status: string, offset: number) => ({ event_id: id, event_type: "subscription.updated", occurred_at: new Date(Date.now() + offset).toISOString(), data: { id: sub, status, custom_data: { accountId: account.id }, items: [{ price: { id: "pri_c" } }] } });
    expect(await h.billing.handle(event("evt_a", "sub_new", "active", 1000))).toBe("applied");
    expect(await h.billing.handle(event("evt_b", "sub_old", "canceled", 2000))).toBe("ignored");
    expect((await h.billing.access(account.id)).status).toBe("active");
    void web;
  });

  it("rate limits trust the address the proxy appended, not the first one (F5.11)", async () => {
    const { clientIp } = await import("./http.js");
    const req = (forwarded: string | undefined, remote = "10.0.0.1") => ({ headers: forwarded ? { "x-forwarded-for": forwarded } : {}, socket: { remoteAddress: remote } }) as never;
    expect(clientIp(req("1.2.3.4, 5.6.7.8"))).toBe("5.6.7.8");
    expect(clientIp(req("9.9.9.9"))).toBe("9.9.9.9");
    expect(clientIp(req(undefined))).toBe("10.0.0.1");
  });
});
