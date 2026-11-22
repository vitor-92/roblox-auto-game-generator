// Subscriptions through Paddle (F4.1; Paddle is the reseller chosen by the
// user). The checkout runs on Paddle; its webhooks tell us the subscription's
// state, which we keep per account:
//
//   free      no subscription, or canceled
//   active    paying (also "trialing")
//   past_due  a payment failed: the plan keeps working for 3 days, then free
//   canceled  back to free
//
// Webhooks are verified (Paddle-Signature: ts=...;h1=HMAC-SHA256(ts:body)),
// stored by event id (a repeat does nothing) and applied only if newer than
// the last event of that subscription (out of order does not undo).
import { createHmac, timingSafeEqual } from "node:crypto";
import type { Db } from "./db.js";

export type Plan = "free" | "creator" | "pro" | "studio";
export const PAID_PLANS = ["creator", "pro", "studio"] as const;
export const GRACE_DAYS = 3;
/** Webhooks older than this (by their signed timestamp) are refused: replays. */
export const SIGNATURE_TOLERANCE_S = 300;

export class BillingError extends Error {
  constructor(
    readonly status: number,
    readonly code: "bad_signature" | "bad_event" | "not_configured" | "invalid_plan" | "checkout_failed" | "refund_failed" | "payment_overdue" | "cancel_pending" | "upgrade_failed" | "payment_declined",
    message: string,
  ) {
    super(message);
  }
}

/** Checks a Paddle-Signature header against the raw body. */
export function verifySignature(rawBody: string, header: string | undefined, secret: string, nowS = Math.floor(Date.now() / 1000)): boolean {
  if (!header || !secret) return false;
  const parts = Object.fromEntries(header.split(";").map((p) => p.split("=", 2) as [string, string]));
  const ts = Number(parts.ts);
  const h1 = parts.h1;
  if (!Number.isInteger(ts) || !h1 || !/^[0-9a-f]{64}$/.test(h1)) return false;
  if (Math.abs(nowS - ts) > SIGNATURE_TOLERANCE_S) return false;
  const expected = createHmac("sha256", secret).update(`${ts}:${rawBody}`).digest();
  const given = Buffer.from(h1, "hex");
  return given.length === expected.length && timingSafeEqual(given, expected);
}

/** Price id to plan, from DEVLOOP_PADDLE_PRICES (JSON: {"pri_...": "creator", ...}). */
export function priceMap(raw: string | undefined): Record<string, Exclude<Plan, "free">> {
  if (!raw) return {};
  const parsed = JSON.parse(raw) as Record<string, string>;
  const out: Record<string, Exclude<Plan, "free">> = {};
  for (const [price, plan] of Object.entries(parsed)) if ((PAID_PLANS as readonly string[]).includes(plan)) out[price] = plan as Exclude<Plan, "free">;
  return out;
}

export type PaddleEvent = {
  event_id?: string;
  event_type?: string;
  occurred_at?: string;
  data?: {
    id?: string;
    status?: string;
    /** Transactions: how it was created ("subscription_charge" for a one-time charge). */
    origin?: string;
    subscription_id?: string | null;
    currency_code?: string;
    details?: { totals?: { subtotal?: string; discount?: string; tax?: string; total?: string; currency_code?: string } } | null;
    /** Adjustments: what happened to a transaction. */
    action?: string;
    transaction_id?: string;
    totals?: { subtotal?: string; total?: string; currency_code?: string } | null;
    customer_id?: string;
    custom_data?: { accountId?: string; topupId?: string } | null;
    items?: { price?: { id?: string } }[];
    current_billing_period?: { ends_at?: string } | null;
    /** A change waiting for the period's end (a cancellation, a pause). */
    scheduled_change?: { action?: string } | null;
  };
};

const STATUSES = new Set(["active", "trialing", "past_due", "paused", "canceled"]);

export class Billing {
  /** Runs in the webhook's transaction when a subscription becomes active (the welcome credit, F4.4). */
  /** An active subscription event: its plan and the end of the billing period it covers (for the plan's monthly credit). */
  onActive?: (tx: Pick<Db, "query">, accountId: string, period: { plan: Exclude<Plan, "free">; periodEnd: string | null }) => Promise<unknown>;
  /** Transactions and adjustments (credit top-ups, refunds, chargebacks: F4.5), in the webhook's transaction. */
  onOther?: (tx: Pick<Db, "query">, event: PaddleEvent) => Promise<"applied" | "ignored">;

  constructor(
    private readonly db: Db,
    private readonly prices: Record<string, Exclude<Plan, "free">>,
    private readonly now: () => Date = () => new Date(),
  ) {}

  /** Applies one verified webhook. Returns what happened, for logs and tests. */
  async handle(event: PaddleEvent): Promise<"applied" | "repeat" | "stale" | "ignored"> {
    const { event_id: id, event_type: type, occurred_at: at, data } = event;
    if (!id || !type || !at || Number.isNaN(Date.parse(at))) throw new BillingError(400, "bad_event", "event_id, event_type and occurred_at are required");
    if (this.onOther && (type.startsWith("transaction.") || type.startsWith("adjustment.")) && data?.id) {
      const onOther = this.onOther;
      return this.db.transaction(async (tx) => {
        const inserted = await tx.query("INSERT INTO paddle_events (event_id, event_type, occurred_at) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING RETURNING 1", [id, type, at]);
        if (inserted.length === 0) return "repeat";
        return onOther(tx, event);
      });
    }
    if (!type.startsWith("subscription.") || !data?.id) {
      await this.db.query("INSERT INTO paddle_events (event_id, event_type, occurred_at) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING", [id, type, at]);
      return "ignored";
    }
    return this.db.transaction(async (tx) => {
      const inserted = await tx.query("INSERT INTO paddle_events (event_id, event_type, occurred_at) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING RETURNING 1", [id, type, at]);
      if (inserted.length === 0) return "repeat";

      const [existing] = await tx.query<{ account_id: string; last_event_at: Date; status: string; past_due_since: Date | null }>(
        "SELECT account_id, last_event_at, status, past_due_since FROM subscriptions WHERE paddle_subscription_id = $1",
        [data.id],
      );
      if (existing && new Date(existing.last_event_at).getTime() >= Date.parse(at)) return "stale";

      const accountId = existing?.account_id ?? data.custom_data?.accountId;
      if (!accountId || !/^[0-9a-f-]{36}$/.test(accountId)) return "ignored";
      const [account] = await tx.query("SELECT 1 FROM accounts WHERE id = $1", [accountId]);
      if (!account) return "ignored";
      // One subscription per account: a late event of another, older one does not overwrite the current (F5.11).
      const [current] = await tx.query<{ paddle_subscription_id: string; status: string }>("SELECT paddle_subscription_id, status FROM subscriptions WHERE account_id = $1", [accountId]);
      if (current && current.paddle_subscription_id !== data.id && current.status !== "canceled") return "ignored";

      const status = data.status && STATUSES.has(data.status) ? data.status : type === "subscription.canceled" ? "canceled" : (existing?.status ?? "active");
      const price = data.items?.[0]?.price?.id;
      const plan = (price && this.prices[price]) || undefined;
      const pastDueSince = status === "past_due" ? (existing?.status === "past_due" && existing.past_due_since ? existing.past_due_since : new Date(at)) : null;
      // Paddle sends the whole subscription: no scheduled change means none is pending.
      const cancelScheduled = data.scheduled_change?.action === "cancel";
      await tx.query(
        `INSERT INTO subscriptions (account_id, paddle_subscription_id, paddle_customer_id, plan, status, past_due_since, current_period_end, last_event_at, cancel_scheduled)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $10)
         ON CONFLICT (account_id) DO UPDATE SET paddle_subscription_id = $2, paddle_customer_id = COALESCE($3, subscriptions.paddle_customer_id),
           plan = COALESCE($9, subscriptions.plan), status = $5, past_due_since = $6, current_period_end = COALESCE($7, subscriptions.current_period_end), last_event_at = $8,
           cancel_scheduled = $10, updated_at = now()`,
        [accountId, data.id, data.customer_id ?? null, plan ?? "creator", status, pastDueSince, data.current_billing_period?.ends_at ?? null, at, plan ?? null, cancelScheduled],
      );
      // Cancelled: the games' telemetry stops; the data waits 90 days (F3.8).
      if (status === "active" || status === "trialing") {
        const [now] = await tx.query<{ plan: Exclude<Plan, "free">; current_period_end: Date | null }>("SELECT plan, current_period_end FROM subscriptions WHERE account_id = $1", [accountId]);
        const periodEnd = now?.current_period_end ? new Date(now.current_period_end).toISOString() : null;
        await this.onActive?.(tx, accountId, { plan: now?.plan ?? "creator", periodEnd });
      }
      if (status === "canceled") await tx.query("UPDATE telemetry_projects SET revoked_at = now() WHERE account_id = $1 AND revoked_at IS NULL", [accountId]);
      return "applied";
    });
  }

  /** What the account can use right now. */
  async access(accountId: string): Promise<{ plan: Plan; status: string; graceUntil: string | null; periodEnd: string | null; cancelScheduled?: boolean }> {
    const [sub] = await this.db.query<{ plan: Exclude<Plan, "free">; status: string; past_due_since: Date | null; current_period_end: Date | null; cancel_scheduled: boolean }>(
      "SELECT plan, status, past_due_since, current_period_end, cancel_scheduled FROM subscriptions WHERE account_id = $1",
      [accountId],
    );
    const periodEnd = sub?.current_period_end ? new Date(sub.current_period_end).toISOString() : null;
    if (!sub) return { plan: "free", status: "free", graceUntil: null, periodEnd: null };
    if (sub.status === "active" || sub.status === "trialing") return { plan: sub.plan, status: "active", graceUntil: null, periodEnd, cancelScheduled: sub.cancel_scheduled };
    if (sub.status === "past_due" && sub.past_due_since) {
      const until = new Date(new Date(sub.past_due_since).getTime() + GRACE_DAYS * 86_400_000);
      if (this.now() < until) return { plan: sub.plan, status: "past_due", graceUntil: until.toISOString(), periodEnd };
      return { plan: "free", status: "past_due", graceUntil: until.toISOString(), periodEnd };
    }
    return { plan: "free", status: sub.status === "paused" ? "paused" : "canceled", graceUntil: null, periodEnd };
  }
}

export type Checkout = (input: { accountId: string; email: string; priceId: string }) => Promise<{ url: string }>;

/**
 * Paddle's API: creates a transaction for the plan's price with the account
 * in custom_data, and returns Paddle's checkout URL. Sandbox only unless the
 * operator explicitly allows a live key (never in tests).
 */
export function paddleCheckout(apiKey: string | undefined, allowLive = false, send: typeof fetch = fetch): Checkout | null {
  if (!apiKey) return null;
  const live = apiKey.startsWith("pdl_live_");
  if (live && !allowLive) return null;
  const base = live ? "https://api.paddle.com" : "https://sandbox-api.paddle.com";
  return async ({ accountId, email, priceId }) => {
    const res = await send(`${base}/transactions`, {
      method: "POST",
      headers: { authorization: `Bearer ${apiKey}`, "content-type": "application/json" },
      body: JSON.stringify({ items: [{ price_id: priceId, quantity: 1 }], custom_data: { accountId }, customer: { email } }),
      signal: AbortSignal.timeout(15_000),
    });
    const body = (await res.json().catch(() => ({}))) as { data?: { checkout?: { url?: string } } };
    const url = body.data?.checkout?.url;
    if (!res.ok || !url) throw new BillingError(502, "checkout_failed", `Paddle answered ${res.status}`);
    return { url };
  };
}

/** Cancels a subscription at the end of its paid period (Paddle's API; sandbox unless live is allowed). */
export function paddleCancel(apiKey: string | undefined, allowLive = false, send: typeof fetch = fetch): ((subscriptionId: string) => Promise<void>) | null {
  if (!apiKey) return null;
  const live = apiKey.startsWith("pdl_live_");
  if (live && !allowLive) return null;
  const base = live ? "https://api.paddle.com" : "https://sandbox-api.paddle.com";
  return async (subscriptionId) => {
    if (!/^sub_[a-z0-9]+$/.test(subscriptionId)) throw new BillingError(400, "bad_event", "not a Paddle subscription id");
    const res = await send(`${base}/subscriptions/${subscriptionId}/cancel`, {
      method: "POST",
      headers: { authorization: `Bearer ${apiKey}`, "content-type": "application/json" },
      body: JSON.stringify({ effective_from: "next_billing_period" }),
      signal: AbortSignal.timeout(15_000),
    });
    if (!res.ok) throw new BillingError(502, "checkout_failed", `Paddle answered ${res.status}`);
  };
}

/**
 * Moves a subscription to another plan's price at once; Paddle charges the
 * prorated difference now and its webhook (subscription.updated) changes the plan.
 */
export function paddleChangePlan(apiKey: string | undefined, allowLive = false, send: typeof fetch = fetch): ((subscriptionId: string, priceId: string) => Promise<void>) | null {
  if (!apiKey) return null;
  const live = apiKey.startsWith("pdl_live_");
  if (live && !allowLive) return null;
  const base = live ? "https://api.paddle.com" : "https://sandbox-api.paddle.com";
  return async (subscriptionId, priceId) => {
    if (!/^sub_[a-z0-9]+$/.test(subscriptionId) || !/^pri_[a-z0-9]+$/.test(priceId)) throw new BillingError(400, "upgrade_failed", "not a Paddle subscription or price id");
    const res = await send(`${base}/subscriptions/${subscriptionId}`, {
      method: "PATCH",
      headers: { authorization: `Bearer ${apiKey}`, "content-type": "application/json" },
      body: JSON.stringify({ items: [{ price_id: priceId, quantity: 1 }], proration_billing_mode: "prorated_immediately" }),
      signal: AbortSignal.timeout(15_000),
    });
    if (!res.ok) {
      // The prorated charge runs at once: a declined card is the usual refusal.
      const answer = (await res.json().catch(() => ({}))) as { error?: { code?: string } };
      if (String(answer.error?.code ?? "").includes("declined")) throw new BillingError(402, "payment_declined", "the card was declined for the upgrade's charge");
      throw new BillingError(502, "upgrade_failed", `Paddle answered ${res.status}`);
    }
  };
}

export type PaddleCredits = {
  /** A checkout for a top-up: a transaction with a custom price for the credits product. */
  checkout(input: { accountId: string; topupId: string; customerId: string | null; cents: number }): Promise<{ url: string; txnId: string }>;
  /** The automatic top-up: a one-time charge on the subscription, billed now. */
  charge(input: { subscriptionId: string; cents: number }): Promise<void>;
  /** Refunds part of a credits transaction: `cents` before tax (Paddle adds the tax it charged). */
  refund(input: { txnId: string; cents: number; reason: string }): Promise<{ id: string; status: string }>;
};

/**
 * Paddle's API for credits (F4.5). Credits are one product (`productId`) sold
 * at the amount chosen, as a non-catalog price in dollars. Sandbox only unless
 * the operator explicitly allows a live key.
 */
export function paddleCredits(apiKey: string | undefined, productId: string | undefined, allowLive = false, send: typeof fetch = fetch): PaddleCredits | null {
  if (!apiKey || !productId) return null;
  const live = apiKey.startsWith("pdl_live_");
  if (live && !allowLive) return null;
  const base = live ? "https://api.paddle.com" : "https://sandbox-api.paddle.com";
  const item = (cents: number) => ({
    quantity: 1,
    price: {
      product_id: productId,
      description: `PilotBlox AI credits, US$ ${(cents / 100).toFixed(2)}`,
      name: `AI credits US$ ${(cents / 100).toFixed(2)}`,
      tax_mode: "account_setting",
      unit_price: { amount: String(cents), currency_code: "USD" },
    },
  });
  const call = async (path: string, body?: unknown) => {
    const res = await send(`${base}${path}`, {
      method: body === undefined ? "GET" : "POST",
      headers: { authorization: `Bearer ${apiKey}`, "content-type": "application/json" },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(15_000),
    });
    const json = (await res.json().catch(() => ({}))) as { data?: { id?: string; checkout?: { url?: string | null } | null } };
    if (!res.ok) throw new BillingError(502, "checkout_failed", `Paddle answered ${res.status}`);
    return json;
  };
  return {
    async checkout({ accountId, topupId, customerId, cents }) {
      const body = await call("/transactions", { items: [item(cents)], currency_code: "USD", custom_data: { accountId, topupId }, ...(customerId ? { customer_id: customerId } : {}) });
      const url = body.data?.checkout?.url;
      const txnId = body.data?.id;
      if (!url || !txnId) throw new BillingError(502, "checkout_failed", "Paddle did not return a checkout");
      return { url, txnId };
    },
    async charge({ subscriptionId, cents }) {
      if (!/^sub_[a-z0-9]+$/.test(subscriptionId)) throw new BillingError(400, "bad_event", "not a Paddle subscription id");
      await call(`/subscriptions/${subscriptionId}/charge`, { effective_from: "immediately", items: [item(cents)] });
    },
    async refund({ txnId, cents, reason }) {
      if (!/^txn_[a-z0-9]+$/.test(txnId)) throw new BillingError(400, "bad_event", "not a Paddle transaction id");
      if (!Number.isSafeInteger(cents) || cents <= 0) throw new BillingError(400, "bad_event", "refund a positive number of cents");
      // A credits transaction has one line item: ours.
      const txn = (await call(`/transactions/${txnId}`)) as { data?: { details?: { line_items?: { id?: string }[] } } };
      const itemId = txn.data?.details?.line_items?.[0]?.id;
      if (!itemId) throw new BillingError(502, "refund_failed", "Paddle did not return the transaction's item");
      // tax_mode external: the amount is before tax, like the credit; Paddle refunds the tax on top.
      const body = (await call("/adjustments", {
        action: "refund",
        type: "partial",
        transaction_id: txnId,
        reason,
        tax_mode: "external",
        items: [{ item_id: itemId, type: "partial", amount: String(cents) }],
      })) as { data?: { id?: string; status?: string } };
      if (!body.data?.id) throw new BillingError(502, "refund_failed", "Paddle did not return the refund");
      return { id: body.data.id, status: body.data.status ?? "pending_approval" };
    },
  };
}
