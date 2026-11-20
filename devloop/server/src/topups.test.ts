import { afterEach, describe, expect, it } from "vitest";
import { Billing, paddleCredits, priceMap, type PaddleCredits } from "./billing.js";
import { migrate, type Db } from "./db.js";
import { Entitlements } from "./plans.js";
import { testDb } from "./testdb.js";
import { TopUps, validateAuto } from "./topups.js";
import { MICROS, Wallet } from "./wallet.js";

let db: Db | undefined;
afterEach(async () => {
  if (db) await db.close();
  db = undefined;
});

describe("automatic top-up settings", () => {
  it("needs a listed amount within the ceiling and a threshold in range", () => {
    expect(validateAuto({ enabled: true, thresholdUsd: 2, amountUsd: 10 }, 25)).toEqual({ enabled: true, thresholdUsd: 2, amountUsd: 10 });
    expect(validateAuto({ enabled: true, thresholdUsd: 2, amountUsd: 50 }, 25)).toMatch(/cannot be above US\$ 25/);
    expect(validateAuto({ enabled: true, thresholdUsd: 2, amountUsd: 15 }, 100)).toMatch(/one of 10, 25, 50, 100/);
    expect(validateAuto({ enabled: true, thresholdUsd: 0.5, amountUsd: 10 }, 25)).toMatch(/thresholdUsd/);
    expect(validateAuto({ enabled: "yes", thresholdUsd: 2, amountUsd: 10 }, 25)).toMatch(/enabled/);
    expect(validateAuto(null, 25)).toMatch(/send/);
  });
});

describe("Paddle credits client", () => {
  it("sends a custom price for the credits product, and a one-time charge on the subscription", async () => {
    const calls: { url: string; body: any; auth: string }[] = [];
    const send = (async (url: string, init: RequestInit) => {
      calls.push({ url, body: JSON.parse(String(init.body)), auth: String((init.headers as Record<string, string>).authorization) });
      return new Response(JSON.stringify({ data: { id: "txn_01abc", checkout: { url: "https://devloop.test/pay?_ptxn=txn_01abc" } } }), { status: 201 });
    }) as typeof fetch;
    const paddle = paddleCredits("pdl_sdbx_apikey_test", "pro_credits", false, send)!;
    expect(await paddle.checkout({ accountId: "a", topupId: "t", customerId: "ctm_1", cents: 2500 })).toEqual({ url: "https://devloop.test/pay?_ptxn=txn_01abc", txnId: "txn_01abc" });
    await paddle.charge({ subscriptionId: "sub_01xyz", cents: 1000 });
    expect(calls[0].url).toBe("https://sandbox-api.paddle.com/transactions");
    expect(calls[0].body).toMatchObject({
      currency_code: "USD",
      customer_id: "ctm_1",
      custom_data: { accountId: "a", topupId: "t" },
      items: [{ quantity: 1, price: { product_id: "pro_credits", tax_mode: "account_setting", unit_price: { amount: "2500", currency_code: "USD" } } }],
    });
    expect(calls[1].url).toBe("https://sandbox-api.paddle.com/subscriptions/sub_01xyz/charge");
    expect(calls[1].body).toMatchObject({ effective_from: "immediately", items: [{ price: { unit_price: { amount: "1000" } } }] });
    await expect(paddle.charge({ subscriptionId: "../x", cents: 1000 })).rejects.toThrow();
    // A live key or a missing product: no client.
    expect(paddleCredits("pdl_live_apikey", "pro_credits", false, send)).toBeNull();
    expect(paddleCredits("pdl_sdbx_apikey_test", undefined, false, send)).toBeNull();
  });
});

describe("top-ups", () => {
  it("ceilings, checkout, webhook credit, automatic top-up, refund, chargeback and frozen balance", async () => {
    db = await testDb();
    const d = db;
    await migrate(d);
    const [account] = await d.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('t@devloop.test') RETURNING id");
    const id = account.id;
    let now = new Date();
    const billing = new Billing(d, priceMap(JSON.stringify({ pri_c: "creator" })), () => now);
    const entitlements = new Entitlements(d, billing);
    const wallet = new Wallet(d, true);
    const sent: { checkout: number[]; charge: number[] } = { checkout: [], charge: [] };
    let txn = 0;
    const paddle: PaddleCredits = {
      checkout: async ({ cents }) => {
        sent.checkout.push(cents);
        txn += 1;
        return { url: `https://devloop.test/pay?_ptxn=txn_${txn}`, txnId: `txn_${txn}` };
      },
      charge: async ({ cents }) => void sent.charge.push(cents),
    };
    const topUps = new TopUps({ db: d, wallet, entitlements, paddle, now: () => now });
    billing.onActive = (tx, accountId) => wallet.welcome(accountId, tx);
    billing.onOther = (tx, event) => topUps.handleEvent(tx, event);
    wallet.onCharged = (accountId, balance) => topUps.maybeAuto(accountId, balance);
    let seq = 0;
    const webhook = (type: string, data: Record<string, unknown>) =>
      billing.handle({ event_id: `evt_${++seq}`, event_type: type, occurred_at: new Date(Date.now() + seq * 1000).toISOString(), data } as Parameters<Billing["handle"]>[0]);
    const completed = (txnId: string, cents: string, extra: Record<string, unknown> = {}) =>
      webhook("transaction.completed", { id: txnId, status: "completed", currency_code: "USD", details: { totals: { subtotal: cents, discount: "0", tax: "0", total: cents, currency_code: "USD" } }, ...extra });

    // Without a plan: no top-ups.
    await expect(topUps.start(id, 10)).rejects.toMatchObject({ code: "plan_required" });
    await webhook("subscription.activated", { id: "sub_1", status: "active", customer_id: "ctm_1", custom_data: { accountId: id }, items: [{ price: { id: "pri_c" } }] });
    expect(await wallet.balance(id)).toBe(5 * MICROS);

    // A new account: US$ 25 at a time, US$ 50 in 30 days; listed amounts only.
    await expect(topUps.start(id, 50)).rejects.toMatchObject({ code: "topup_limit" });
    await expect(topUps.start(id, 7)).rejects.toMatchObject({ code: "invalid_amount" });
    const first = await topUps.start(id, 25);
    expect(first.url).toContain("_ptxn=txn_1");
    expect(sent.checkout).toEqual([2500]);

    // Paid: credit for the amount we stored, once.
    expect(await completed("txn_1", "2500", { custom_data: { accountId: id, topupId: first.id } })).toBe("applied");
    expect(await billing.handle({ event_id: `evt_${seq}`, event_type: "transaction.completed", occurred_at: new Date().toISOString(), data: { id: "txn_1" } })).toBe("repeat");
    expect(await wallet.balance(id)).toBe(30 * MICROS);

    // A 100% discount code: the subtotal is full but nothing was paid, so no credit.
    const free = await topUps.start(id, 10);
    expect(await webhook("transaction.completed", { id: `txn_${txn}`, status: "completed", currency_code: "USD", custom_data: { accountId: id, topupId: free.id }, details: { totals: { subtotal: "1000", discount: "1000", tax: "0", total: "0", currency_code: "USD" } } })).toBe("ignored");
    await d.query("UPDATE wallet_topups SET status = 'failed' WHERE id = $1", [free.id]);

    // A transaction that paid less than asked, or for another top-up id, is not credit.
    const second = await topUps.start(id, 10);
    expect(await completed("txn_3", "100", { custom_data: { accountId: id, topupId: second.id } })).toBe("ignored");
    expect(await completed("txn_99", "1000", { custom_data: { accountId: id, topupId: second.id } })).toBe("ignored");
    expect(await wallet.balance(id)).toBe(30 * MICROS);
    // 25 paid + 10 pending: another 25 would pass US$ 50 in 30 days.
    await expect(topUps.start(id, 25)).rejects.toMatchObject({ code: "topup_limit" });
    expect(await completed("txn_3", "1000", { custom_data: { accountId: id, topupId: second.id } })).toBe("applied");
    expect(await wallet.balance(id)).toBe(40 * MICROS);

    // Automatic top-up: off by default; the amount must fit the ceiling.
    expect(await topUps.auto(id)).toEqual({ enabled: false, thresholdUsd: 2, amountUsd: 10 });
    await expect(topUps.setAuto(id, { enabled: true, thresholdUsd: 2, amountUsd: 50 })).rejects.toMatchObject({ code: "invalid_settings" });

    // Thirty days after the first paid top-up, nothing reversed: higher ceilings.
    now = new Date(Date.now() + 31 * 86_400_000);
    expect((await topUps.cap(id)).perTopUpUsd).toBe(100);
    await topUps.setAuto(id, { enabled: true, thresholdUsd: 2, amountUsd: 50 });

    // Spend down to under US$ 2: several charges at once send one automatic top-up.
    await wallet.charge(id, (40 - 3) / 1.3, { kind: "idea" });
    expect(sent.charge).toEqual([]);
    await Promise.all(Array.from({ length: 5 }, () => wallet.charge(id, 0.5, { kind: "agent_turn" })));
    expect(sent.charge).toEqual([5000]);
    // Paddle bills the subscription; the webhook ties it back by subscription and origin.
    expect(await completed("txn_auto", "5000", { origin: "subscription_charge", subscription_id: "sub_1" })).toBe("applied");
    const afterAuto = await wallet.balance(id);
    expect(afterAuto).toBe(50 * MICROS);
    // At most one a day.
    await wallet.charge(id, afterAuto / MICROS / 1.3, { kind: "idea" });
    expect(sent.charge).toHaveLength(1);

    // A refund takes back what it refunded; a chargeback takes back the rest and blocks the account.
    const third = await topUps.start(id, 100);
    await completed("txn_4", "10000", { custom_data: { accountId: id, topupId: third.id } });
    expect(await wallet.balance(id)).toBe(100 * MICROS);
    expect(await webhook("adjustment.updated", { id: "adj_1", action: "refund", status: "approved", transaction_id: "txn_4", totals: { subtotal: "4000" } })).toBe("applied");
    expect(await wallet.balance(id)).toBe(60 * MICROS);
    // The same refund arriving again (created and updated both approved) is applied once.
    expect(await webhook("adjustment.created", { id: "adj_1", action: "refund", status: "approved", transaction_id: "txn_4", totals: { subtotal: "4000" } })).toBe("ignored");
    expect(await wallet.balance(id)).toBe(60 * MICROS);
    expect(await webhook("adjustment.created", { id: "adj_2", action: "chargeback", status: "approved", transaction_id: "txn_4" })).toBe("applied");
    expect(await wallet.balance(id)).toBe(0);
    expect(await topUps.blocked(id)).toBe(true);
    await expect(topUps.start(id, 10)).rejects.toMatchObject({ code: "billing_blocked" });
    const reversals = await d.query<{ amount_micros: string }>("SELECT amount_micros::text FROM wallet_entries WHERE kind = 'reversal' ORDER BY id");
    expect(reversals).toEqual([{ amount_micros: "-40000000" }, { amount_micros: "-60000000" }]);
    // A reversed top-up makes the account new again.
    expect((await topUps.cap(id)).established).toBe(false);

    // Cancelled: the balance is frozen (kept, not usable).
    await d.query("UPDATE accounts SET billing_blocked_at = NULL WHERE id = $1", [id]);
    await wallet.grant(id, "bonus", 1 * MICROS, "support:1");
    await webhook("subscription.canceled", { id: "sub_1", status: "canceled" });
    const summary = await topUps.summary(id);
    expect(summary).toMatchObject({ configured: true, frozen: true, blocked: false });
    expect(await wallet.balance(id)).toBe(1 * MICROS);
  });
});
