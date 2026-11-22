import { createHmac } from "node:crypto";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { Billing, paddleCheckout, priceMap, verifySignature } from "./billing.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { testDb } from "./testdb.js";

const SECRET = "pdl_ntfset_test_secret";
const sign = (body: string, ts = Math.floor(Date.now() / 1000), secret = SECRET) => `ts=${ts};h1=${createHmac("sha256", secret).update(`${ts}:${body}`).digest("hex")}`;
const PRICES = priceMap(JSON.stringify({ pri_creator: "creator", pri_pro: "pro", pri_studio: "studio", pri_bad: "gold" }));

describe("webhook signature", () => {
  it("accepts Paddle's HMAC, refuses a wrong secret, a changed body and an old timestamp", () => {
    const body = '{"event_id":"evt_1"}';
    expect(verifySignature(body, sign(body), SECRET)).toBe(true);
    expect(verifySignature(body, sign(body, undefined, "other"), SECRET)).toBe(false);
    expect(verifySignature(body + " ", sign(body), SECRET)).toBe(false);
    expect(verifySignature(body, sign(body, Math.floor(Date.now() / 1000) - 3600), SECRET)).toBe(false);
    expect(verifySignature(body, undefined, SECRET)).toBe(false);
    expect(PRICES).toEqual({ pri_creator: "creator", pri_pro: "pro", pri_studio: "studio" });
  });

  it("checkout uses the sandbox and refuses a live key unless allowed", async () => {
    expect(paddleCheckout(undefined)).toBeNull();
    expect(paddleCheckout("pdl_live_apikey_abc")).toBeNull();
    const seen: string[] = [];
    const checkout = paddleCheckout("pdl_sdbx_apikey_abc", false, (async (url: string) => {
      seen.push(url);
      return new Response(JSON.stringify({ data: { checkout: { url: "https://pay.example/checkout?_ptxn=txn_1" } } }), { status: 201 });
    }) as typeof fetch)!;
    expect(await checkout({ accountId: "a", email: "e@x.test", priceId: "pri_creator" })).toEqual({ url: "https://pay.example/checkout?_ptxn=txn_1" });
    expect(seen).toEqual(["https://sandbox-api.paddle.com/transactions"]);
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

describe("subscription states", () => {
  it("active, repeated and out-of-order events, past due with 3 days of grace, canceled", async () => {
    db = await testDb();
    await migrate(db);
    const [account] = await db.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('pay@devloop.test') RETURNING id");
    let now = new Date("2026-12-01T12:00:00Z");
    const billing = new Billing(db, PRICES, () => now);
    const event = (id: string, type: string, at: string, status: string, price = "pri_creator") => ({
      event_id: id,
      event_type: type,
      occurred_at: at,
      data: { id: "sub_1", status, customer_id: "ctm_1", custom_data: { accountId: account.id }, items: [{ price: { id: price } }], current_billing_period: { ends_at: "2027-01-01T00:00:00Z" } },
    });

    expect(await billing.access(account.id)).toMatchObject({ plan: "free", status: "free" });
    expect(await billing.handle(event("evt_1", "subscription.created", "2026-12-01T10:00:00Z", "active"))).toBe("applied");
    expect(await billing.access(account.id)).toMatchObject({ plan: "creator", status: "active", periodEnd: "2027-01-01T00:00:00.000Z" });

    // The same event again does nothing; an older event arriving late does not undo a newer state.
    expect(await billing.handle(event("evt_1", "subscription.created", "2026-12-01T10:00:00Z", "active"))).toBe("repeat");
    expect(await billing.handle(event("evt_3", "subscription.updated", "2026-12-01T11:00:00Z", "active", "pri_pro"))).toBe("applied");
    expect(await billing.handle(event("evt_2", "subscription.updated", "2026-12-01T10:30:00Z", "canceled"))).toBe("stale");
    expect(await billing.access(account.id)).toMatchObject({ plan: "pro", status: "active" });

    // A failed payment: the plan keeps working for 3 days, then free.
    expect(await billing.handle(event("evt_4", "subscription.past_due", "2026-12-02T00:00:00Z", "past_due", "pri_pro"))).toBe("applied");
    now = new Date("2026-12-04T00:00:00Z");
    expect(await billing.access(account.id)).toMatchObject({ plan: "pro", status: "past_due", graceUntil: "2026-12-05T00:00:00.000Z" });
    now = new Date("2026-12-05T00:00:01Z");
    expect(await billing.access(account.id)).toMatchObject({ plan: "free", status: "past_due" });

    // Paid again, then canceled.
    expect(await billing.handle(event("evt_5", "subscription.updated", "2026-12-05T01:00:00Z", "active", "pri_pro"))).toBe("applied");
    expect(await billing.access(account.id)).toMatchObject({ plan: "pro", status: "active" });
    expect(await billing.handle(event("evt_6", "subscription.canceled", "2026-12-20T00:00:00Z", "canceled", "pri_pro"))).toBe("applied");
    expect(await billing.access(account.id)).toMatchObject({ plan: "free", status: "canceled" });

    // Other events are logged and ignored; an unknown account is ignored.
    expect(await billing.handle({ event_id: "evt_7", event_type: "transaction.completed", occurred_at: "2026-12-20T00:00:00Z", data: { id: "txn_1" } })).toBe("ignored");
    expect(await billing.handle({ ...event("evt_8", "subscription.created", "2026-12-20T00:00:00Z", "active"), data: { id: "sub_9", status: "active", custom_data: { accountId: "00000000-0000-0000-0000-000000000000" } } })).toBe("ignored");
  });

  it("over HTTP: signed webhook applied, bad signature refused, plan and checkout for the account", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "billing-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const checkouts: { accountId: string; priceId: string }[] = [];
    const changes: [string, string][] = [];
    server = createServer(
      app({
        version: "t",
        db,
        auth,
        billing: {
          billing: new Billing(db, PRICES),
          webhookSecret: SECRET,
          prices: PRICES,
          checkout: async (i) => (checkouts.push(i), { url: "https://pay.example/c" }),
          changePlan: async (sub, price) => void changes.push([sub, price]),
        },
      }),
    );
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, headers: Record<string, string> = {}, body?: string) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...headers }, body });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    await call("POST", "/auth/start", {}, JSON.stringify({ email: "web@devloop.test" }));
    const me = (await call("POST", "/auth/verify", {}, JSON.stringify({ email: "web@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true }))).body;
    const [account] = await db.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'web@devloop.test'");
    const auth_ = { authorization: `Bearer ${me.accessToken}` };

    expect((await call("GET", "/billing", auth_)).body).toMatchObject({ plan: "free" });
    expect((await call("POST", "/billing/checkout", auth_, JSON.stringify({ plan: "gold" }))).body.error).toBe("invalid_plan");
    expect((await call("POST", "/billing/checkout", auth_, JSON.stringify({ plan: "pro" }))).body).toEqual({ url: "https://pay.example/c" });
    expect(checkouts).toEqual([{ accountId: account.id, email: "web@devloop.test", priceId: "pri_pro" }]);

    const body = JSON.stringify({
      event_id: "evt_web",
      event_type: "subscription.activated",
      occurred_at: new Date().toISOString(),
      data: { id: "sub_web", status: "active", custom_data: { accountId: account.id }, items: [{ price: { id: "pri_pro" } }] },
    });
    expect(await call("POST", "/billing/webhook", { "paddle-signature": sign(body, undefined, "wrong") }, body)).toMatchObject({ status: 401, body: { error: "bad_signature" } });
    expect((await call("POST", "/billing/webhook", { "paddle-signature": sign(body) }, body)).body).toEqual({ result: "applied" });
    expect((await call("POST", "/billing/webhook", { "paddle-signature": sign(body) }, body)).body).toEqual({ result: "repeat" });
    expect((await call("GET", "/billing", auth_)).body).toMatchObject({ plan: "pro", status: "active" });

    // Upgrades move the same subscription to a bigger plan; smaller or equal plans are refused.
    expect((await call("POST", "/billing/upgrade", auth_, JSON.stringify({ plan: "creator" }))).body.error).toBe("invalid_plan");
    expect((await call("POST", "/billing/upgrade", auth_, JSON.stringify({ plan: "pro" }))).body.error).toBe("invalid_plan");
    expect((await call("POST", "/billing/upgrade", auth_, JSON.stringify({ plan: "studio" }))).status).toBe(202);
    expect(changes).toEqual([["sub_web", "pri_studio"]]);

    // A cancellation waiting for the period's end blocks upgrades, and the account page sees it.
    const ending = JSON.stringify({
      event_id: "evt_web_cancel",
      event_type: "subscription.updated",
      occurred_at: new Date(Date.now() + 5000).toISOString(),
      data: { id: "sub_web", status: "active", custom_data: { accountId: account.id }, items: [{ price: { id: "pri_pro" } }], scheduled_change: { action: "cancel" } },
    });
    expect((await call("POST", "/billing/webhook", { "paddle-signature": sign(ending) }, ending)).body).toEqual({ result: "applied" });
    expect((await call("GET", "/billing", auth_)).body).toMatchObject({ plan: "pro", status: "active", cancelScheduled: true });
    expect((await call("POST", "/billing/upgrade", auth_, JSON.stringify({ plan: "studio" }))).body.error).toBe("cancel_pending");
    // A failed payment: fix the payment first.
    await db.query("UPDATE subscriptions SET status = 'past_due', past_due_since = now(), cancel_scheduled = false WHERE account_id = $1", [account.id]);
    expect((await call("POST", "/billing/upgrade", auth_, JSON.stringify({ plan: "studio" }))).body.error).toBe("payment_overdue");
  });
});
