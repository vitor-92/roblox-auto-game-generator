// Credit top-ups (F4.5; DESKTOP.md section 12 and gap 15).
//
// A top-up is bought on Paddle's checkout (the creator picks an amount) or by
// the optional automatic top-up, a one-time charge on the subscription when
// the balance drops below the creator's threshold. Either way it starts as a
// pending row and becomes credit only on Paddle's `transaction.completed`,
// for the amount we stored.
//
// Gap 15 (a creator tops up, spends the tokens we already paid for, then
// disputes the charge): new accounts have low ceilings, per top-up and per 30
// days, that rise after a first top-up stays paid for 30 days; a chargeback
// takes back what is left of that credit and blocks the account (no agent,
// ideas or top-ups) until support looks; a refund takes back its amount.
//
// Refunds of unused credit: every top-up needs the creator's consent that
// credit already used is not refundable; within 14 days, what is left of a
// top-up can be refunded from the app. The credit leaves the balance first,
// then Paddle is asked for a partial refund of that amount (before tax); if
// Paddle fails or rejects it, the credit comes back.
//
// Credit only works with a paid plan: on cancel the balance is frozen (kept,
// still expiring 12 months after purchase) and works again on resubscribing.
import { BillingError, type PaddleCredits, type PaddleEvent } from "./billing.js";
import type { Db } from "./db.js";
import { PlanError, type Entitlements } from "./plans.js";
import { MICROS, type Query, type Wallet } from "./wallet.js";

export const TOPUP_AMOUNTS_USD = [10, 25, 50, 100] as const;
/** Ceilings in dollars: per top-up and per 30 days (pending and paid). */
export const NEW_ACCOUNT_CAP = { perTopUpUsd: 25, windowUsd: 50 };
export const ESTABLISHED_CAP = { perTopUpUsd: 100, windowUsd: 300 };
/** A first top-up paid this long ago, with nothing reversed, makes the account established. */
export const TRUST_DAYS = 30;
export const AUTO_THRESHOLD_RANGE: [number, number] = [1, 50];
/** At most one automatic top-up a day. */
export const AUTO_EVERY_HOURS = 24;
/** Unused credit of a top-up can be refunded for this many days after it was paid. */
export const REFUND_DAYS = 14;
/** Smallest refund, in cents: below it the refund is not worth Paddle's work. */
export const REFUND_MIN_CENTS = 100;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const CONSENT_MESSAGE = "accept that credit already used is not refundable (unused credit can be refunded within 14 days)";

/** A pending top-up older than this no longer counts against the 30-day ceiling. */
const PENDING_COUNTS_HOURS = 24;

export class TopUpError extends Error {
  constructor(
    readonly status: number,
    readonly code:
      | "not_configured"
      | "invalid_amount"
      | "topup_limit"
      | "billing_blocked"
      | "invalid_settings"
      | "consent_required"
      | "not_refundable"
      | "refund_window"
      | "refund_exists"
      | "nothing_to_refund"
      | "refund_failed",
    message: string,
  ) {
    super(message);
  }
}

export type AutoTopUp = { enabled: boolean; thresholdUsd: number; amountUsd: number };
export const DEFAULT_AUTO: AutoTopUp = { enabled: false, thresholdUsd: 2, amountUsd: 10 };

/** Checks automatic top-up settings: a listed amount within the ceiling, a threshold in range. */
export function validateAuto(raw: unknown, perTopUpUsd: number): AutoTopUp | string {
  if (!raw || typeof raw !== "object") return "send enabled, thresholdUsd and amountUsd";
  const { enabled, thresholdUsd, amountUsd } = raw as Record<string, unknown>;
  if (typeof enabled !== "boolean") return "enabled must be true or false";
  const [min, max] = AUTO_THRESHOLD_RANGE;
  if (typeof thresholdUsd !== "number" || !Number.isFinite(thresholdUsd) || thresholdUsd < min || thresholdUsd > max) return `thresholdUsd must be between ${min} and ${max}`;
  if (typeof amountUsd !== "number" || !(TOPUP_AMOUNTS_USD as readonly number[]).includes(amountUsd)) return `amountUsd must be one of ${TOPUP_AMOUNTS_USD.join(", ")}`;
  if (amountUsd > perTopUpUsd) return `amountUsd cannot be above US$ ${perTopUpUsd} for this account yet`;
  return { enabled, thresholdUsd: Math.round(thresholdUsd * 100) / 100, amountUsd };
}

export type TopUpsOptions = {
  db: Db;
  wallet: Wallet;
  entitlements: Entitlements | null;
  paddle: PaddleCredits | null;
  now?: () => Date;
};

export class TopUps {
  private readonly now: () => Date;
  constructor(private readonly options: TopUpsOptions) {
    this.now = options.now ?? (() => new Date());
  }

  private get db() {
    return this.options.db;
  }

  async blocked(accountId: string): Promise<boolean> {
    const [row] = await this.db.query<{ billing_blocked_at: Date | null }>("SELECT billing_blocked_at FROM accounts WHERE id = $1", [accountId]);
    return Boolean(row?.billing_blocked_at);
  }

  /** The account's ceilings and what the last 30 days used of them. */
  async cap(accountId: string): Promise<{ perTopUpUsd: number; windowUsd: number; usedUsd: number; established: boolean }> {
    const now = this.now().getTime();
    const [trust] = await this.db.query<{ first_paid: Date | null; reversed: number }>(
      "SELECT min(paid_at) FILTER (WHERE status = 'paid') AS first_paid, count(*) FILTER (WHERE status = 'reversed')::int AS reversed FROM wallet_topups WHERE account_id = $1",
      [accountId],
    );
    const established = Boolean(trust?.first_paid) && (trust?.reversed ?? 0) === 0 && now - new Date(trust!.first_paid!).getTime() >= TRUST_DAYS * 86_400_000;
    const [used] = await this.db.query<{ micros: string | number }>(
      `SELECT coalesce(sum(amount_micros), 0) AS micros FROM wallet_topups
       WHERE account_id = $1 AND created_at >= $2 AND (status = 'paid' OR (status = 'pending' AND created_at >= $3))`,
      [accountId, new Date(now - 30 * 86_400_000).toISOString(), new Date(now - PENDING_COUNTS_HOURS * 3_600_000).toISOString()],
    );
    const caps = established ? ESTABLISHED_CAP : NEW_ACCOUNT_CAP;
    return { ...caps, usedUsd: Number(used?.micros ?? 0) / MICROS, established };
  }

  /** Throws unless the account may buy `amountUsd` of credit now. */
  private async allow(accountId: string, amountUsd: number) {
    if (await this.blocked(accountId)) throw new TopUpError(403, "billing_blocked", "this account is blocked after a payment dispute; contact PilotBlox support");
    const plan = await this.options.entitlements?.plan(accountId);
    if (plan === "free") throw new PlanError("plan_required", "agent", "creator", "credits need a paid plan");
    if (!(TOPUP_AMOUNTS_USD as readonly number[]).includes(amountUsd)) throw new TopUpError(400, "invalid_amount", `top up one of ${TOPUP_AMOUNTS_USD.join(", ")} dollars`);
    const cap = await this.cap(accountId);
    if (amountUsd > cap.perTopUpUsd) throw new TopUpError(402, "topup_limit", `new accounts top up at most US$ ${cap.perTopUpUsd} at a time`);
    if (cap.usedUsd + amountUsd > cap.windowUsd) throw new TopUpError(402, "topup_limit", `this account tops up at most US$ ${cap.windowUsd} every 30 days`);
  }

  private async customer(accountId: string): Promise<{ customerId: string | null; subscriptionId: string | null }> {
    const [row] = await this.db.query<{ paddle_customer_id: string | null; paddle_subscription_id: string; status: string }>(
      "SELECT paddle_customer_id, paddle_subscription_id, status FROM subscriptions WHERE account_id = $1",
      [accountId],
    );
    return { customerId: row?.paddle_customer_id ?? null, subscriptionId: row && (row.status === "active" || row.status === "trialing") ? row.paddle_subscription_id : null };
  }

  /** A top-up the creator asked for: a pending row and Paddle's checkout to pay it. */
  async start(accountId: string, rawAmount: unknown, consent: unknown): Promise<{ id: string; url: string }> {
    const paddle = this.options.paddle;
    if (!paddle) throw new TopUpError(503, "not_configured", "top-ups are not configured on this server");
    if (consent !== true) throw new TopUpError(400, "consent_required", CONSENT_MESSAGE);
    const amountUsd = typeof rawAmount === "number" ? rawAmount : Number.NaN;
    await this.allow(accountId, amountUsd);
    const at = this.now().toISOString();
    const [row] = await this.db.query<{ id: string }>("INSERT INTO wallet_topups (account_id, kind, amount_micros, created_at, consent_at) VALUES ($1, 'manual', $2, $3, $3) RETURNING id", [accountId, amountUsd * MICROS, at]);
    try {
      const { customerId } = await this.customer(accountId);
      const { url, txnId } = await paddle.checkout({ accountId, topupId: row.id, customerId, cents: amountUsd * 100 });
      await this.db.query("UPDATE wallet_topups SET paddle_txn_id = $2 WHERE id = $1", [row.id, txnId]);
      return { id: row.id, url };
    } catch (error) {
      await this.db.query("UPDATE wallet_topups SET status = 'failed' WHERE id = $1", [row.id]);
      throw error instanceof BillingError ? error : new BillingError(502, "checkout_failed", "the checkout could not be created");
    }
  }

  /**
   * Refunds what is left of a paid top-up, within REFUND_DAYS. The credit
   * leaves the balance first (it cannot be spent while Paddle works), then
   * Paddle is asked for the refund; if that request fails, the credit comes back.
   */
  async refundUnused(accountId: string, topupId: unknown): Promise<{ refundUsd: number; status: string }> {
    const paddle = this.options.paddle;
    if (!paddle) throw new TopUpError(503, "not_configured", "top-ups are not configured on this server");
    if (typeof topupId !== "string" || !UUID.test(topupId)) throw new TopUpError(400, "not_refundable", "send the top-up's id");
    if (await this.blocked(accountId)) throw new TopUpError(403, "billing_blocked", "this account is blocked after a payment dispute; contact PilotBlox support");
    const held = await this.db.transaction(async (tx) => {
      const [topup] = await tx.query<{ paddle_txn_id: string | null; paid_at: Date | null; status: string }>(
        "SELECT paddle_txn_id, paid_at, status FROM wallet_topups WHERE id = $1 AND account_id = $2 FOR UPDATE",
        [topupId, accountId],
      );
      if (!topup || topup.status !== "paid" || !topup.paddle_txn_id || !topup.paid_at) throw new TopUpError(404, "not_refundable", "no paid top-up with this id");
      if (this.now().getTime() - new Date(topup.paid_at).getTime() > REFUND_DAYS * 86_400_000) throw new TopUpError(400, "refund_window", `unused credit can be refunded within ${REFUND_DAYS} days of the top-up`);
      const [open] = await tx.query("SELECT 1 FROM credit_refunds WHERE topup_id = $1 AND status IN ('requested', 'approved')", [topupId]);
      if (open) throw new TopUpError(409, "refund_exists", "this top-up already has a refund");
      const { micros } = await this.options.wallet.unused(accountId, topup.paddle_txn_id, tx);
      const cents = Math.floor(micros / 10_000);
      if (cents < REFUND_MIN_CENTS) throw new TopUpError(400, "nothing_to_refund", `less than US$ ${REFUND_MIN_CENTS / 100} of this top-up is left`);
      await this.options.wallet.reverse(accountId, topup.paddle_txn_id, cents * 10_000, tx);
      const [row] = await tx.query<{ id: string }>("INSERT INTO credit_refunds (account_id, topup_id, amount_micros, created_at) VALUES ($1, $2, $3, $4) RETURNING id", [
        accountId,
        topupId,
        cents * 10_000,
        this.now().toISOString(),
      ]);
      return { refundId: row.id, txnId: topup.paddle_txn_id, cents };
    });
    let adjustment: { id: string; status: string };
    try {
      adjustment = await paddle.refund({ txnId: held.txnId, cents: held.cents, reason: "Unused PilotBlox AI credit, refunded at the creator's request" });
    } catch (error) {
      await this.db.transaction(async (tx) => {
        const [row] = await tx.query<{ id: string }>("UPDATE credit_refunds SET status = 'failed', decided_at = $2 WHERE id = $1 AND status = 'requested' AND adjustment_id IS NULL RETURNING id", [
          held.refundId,
          this.now().toISOString(),
        ]);
        if (row) await this.giveBack(tx, held.refundId);
      });
      console.error(`topups: refund of ${held.txnId} failed:`, error instanceof Error ? error.message : error);
      throw new TopUpError(502, "refund_failed", "Paddle did not take the refund; the credit is back in the balance");
    }
    const status = await this.db.transaction(async (tx) => {
      // The webhook may have come first and set the adjustment, or even decided it.
      await tx.query("UPDATE credit_refunds SET adjustment_id = coalesce(adjustment_id, $2) WHERE id = $1", [held.refundId, adjustment.id]);
      await this.decide(tx, held.refundId, adjustment.status);
      const [row] = await tx.query<{ status: string }>("SELECT status FROM credit_refunds WHERE id = $1", [held.refundId]);
      return row?.status ?? "requested";
    });
    return { refundUsd: held.cents / 100, status };
  }

  /** Paddle's answer to one of our refunds: approved is final; rejected gives the credit back. Whether it changed anything. */
  private async decide(tx: Query, refundId: string, status: string): Promise<boolean> {
    if (status !== "approved" && status !== "rejected") return false;
    const [row] = await tx.query<{ id: string }>("UPDATE credit_refunds SET status = $2, decided_at = $3 WHERE id = $1 AND status = 'requested' RETURNING id", [refundId, status, this.now().toISOString()]);
    if (!row) return false;
    if (status === "rejected") await this.giveBack(tx, refundId);
    return true;
  }

  /** Puts a refund's credit back into its top-up (still refundable, same expiry). */
  private async giveBack(tx: Query, refundId: string) {
    const [row] = await tx.query<{ account_id: string; amount_micros: string | number; paddle_txn_id: string }>(
      "SELECT r.account_id, r.amount_micros, t.paddle_txn_id FROM credit_refunds r JOIN wallet_topups t ON t.id = r.topup_id WHERE r.id = $1",
      [refundId],
    );
    if (row) await this.options.wallet.restore(row.account_id, row.paddle_txn_id, Number(row.amount_micros), tx);
  }

  async auto(accountId: string): Promise<AutoTopUp> {
    const [row] = await this.db.query<{ auto_enabled: boolean; auto_threshold_micros: string | number; auto_amount_micros: string | number }>(
      "SELECT auto_enabled, auto_threshold_micros, auto_amount_micros FROM wallet_settings WHERE account_id = $1",
      [accountId],
    );
    return row ? { enabled: row.auto_enabled, thresholdUsd: Number(row.auto_threshold_micros) / MICROS, amountUsd: Number(row.auto_amount_micros) / MICROS } : { ...DEFAULT_AUTO };
  }

  async setAuto(accountId: string, raw: unknown): Promise<AutoTopUp> {
    const settings = validateAuto(raw, (await this.cap(accountId)).perTopUpUsd);
    if (typeof settings === "string") throw new TopUpError(400, "invalid_settings", settings);
    // Turning it on is consenting for every top-up it will make.
    const consent = (raw as Record<string, unknown>).acceptUsedCredit === true;
    if (settings.enabled && !consent) throw new TopUpError(400, "consent_required", CONSENT_MESSAGE);
    await this.db.query(
      `INSERT INTO wallet_settings (account_id, auto_enabled, auto_threshold_micros, auto_amount_micros, consent_at) VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (account_id) DO UPDATE SET auto_enabled = $2, auto_threshold_micros = $3, auto_amount_micros = $4,
         consent_at = CASE WHEN $2 THEN $5 ELSE wallet_settings.consent_at END, updated_at = now()`,
      [accountId, settings.enabled, Math.round(settings.thresholdUsd * MICROS), settings.amountUsd * MICROS, settings.enabled ? this.now().toISOString() : null],
    );
    return settings;
  }

  /**
   * After a charge: if the balance fell below the creator's threshold, charge
   * the subscription once (at most one a day, within the ceilings). Returns
   * whether a charge was sent.
   */
  async maybeAuto(accountId: string, balanceMicros: number): Promise<boolean> {
    const paddle = this.options.paddle;
    if (!paddle) return false;
    const settings = await this.auto(accountId);
    if (!settings.enabled || balanceMicros >= settings.thresholdUsd * MICROS) return false;
    const [consent] = await this.db.query<{ consent_at: Date | null }>("SELECT consent_at FROM wallet_settings WHERE account_id = $1", [accountId]);
    if (!consent?.consent_at) return false;
    const [recent] = await this.db.query("SELECT 1 FROM wallet_topups WHERE account_id = $1 AND kind = 'auto' AND status IN ('pending', 'paid') AND created_at >= $2 LIMIT 1", [
      accountId,
      new Date(this.now().getTime() - AUTO_EVERY_HOURS * 3_600_000).toISOString(),
    ]);
    if (recent) return false;
    try {
      await this.allow(accountId, settings.amountUsd);
    } catch {
      return false;
    }
    const { subscriptionId } = await this.customer(accountId);
    if (!subscriptionId) return false;
    // The unique index lets only one pending automatic top-up exist: two charges at once fire one.
    const inserted = await this.db
      .query<{ id: string }>("INSERT INTO wallet_topups (account_id, kind, amount_micros, created_at, consent_at) VALUES ($1, 'auto', $2, $3, $4) ON CONFLICT DO NOTHING RETURNING id", [
        accountId,
        settings.amountUsd * MICROS,
        this.now().toISOString(),
        new Date(consent.consent_at).toISOString(),
      ])
      .catch(() => []);
    if (inserted.length === 0) return false;
    try {
      await paddle.charge({ subscriptionId, cents: settings.amountUsd * 100 });
      return true;
    } catch (error) {
      await this.db.query("UPDATE wallet_topups SET status = 'failed' WHERE id = $1", [inserted[0].id]);
      console.error(`topups: automatic top-up for ${accountId} failed:`, error instanceof Error ? error.message : error);
      return false;
    }
  }

  /** Paddle's transaction and adjustment webhooks, in the webhook's transaction. */
  async handleEvent(tx: Query, event: PaddleEvent): Promise<"applied" | "ignored"> {
    const type = event.event_type ?? "";
    const data = event.data ?? {};
    if (type === "transaction.completed") return this.completed(tx, data);
    if (type === "transaction.payment_failed" && data.origin === "subscription_charge" && data.subscription_id) {
      const account = await this.accountOfSubscription(tx, data.subscription_id);
      if (!account) return "ignored";
      const rows = await tx.query("UPDATE wallet_topups SET status = 'failed' WHERE account_id = $1 AND kind = 'auto' AND status = 'pending' RETURNING 1", [account]);
      return rows.length ? "applied" : "ignored";
    }
    if (type === "adjustment.created" || type === "adjustment.updated") return this.adjustment(tx, data);
    return "ignored";
  }

  private async accountOfSubscription(tx: Query, subscriptionId: string): Promise<string | null> {
    const [row] = await tx.query<{ account_id: string }>("SELECT account_id FROM subscriptions WHERE paddle_subscription_id = $1", [subscriptionId]);
    return row?.account_id ?? null;
  }

  private async completed(tx: Query, data: NonNullable<PaddleEvent["data"]>): Promise<"applied" | "ignored"> {
    const txnId = data.id;
    if (!txnId) return "ignored";
    type Row = { id: string; account_id: string; amount_micros: string | number; paddle_txn_id: string | null };
    let row: Row | undefined;
    const topupId = data.custom_data?.topupId;
    if (topupId && /^[0-9a-f-]{36}$/.test(topupId)) {
      [row] = await tx.query<Row>("SELECT id, account_id, amount_micros, paddle_txn_id FROM wallet_topups WHERE id = $1 AND status = 'pending' FOR UPDATE", [topupId]);
      if (row && ((row.paddle_txn_id && row.paddle_txn_id !== txnId) || (data.custom_data?.accountId && data.custom_data.accountId !== row.account_id))) row = undefined;
    } else if (data.origin === "subscription_charge" && data.subscription_id) {
      const account = await this.accountOfSubscription(tx, data.subscription_id);
      if (account) [row] = await tx.query<Row>("SELECT id, account_id, amount_micros, paddle_txn_id FROM wallet_topups WHERE account_id = $1 AND kind = 'auto' AND status = 'pending' FOR UPDATE", [account]);
    }
    if (!row) return "ignored";
    // Paid what we asked: dollars, and a subtotal (before tax) of at least the amount.
    const currency = data.currency_code ?? data.details?.totals?.currency_code;
    // What was paid for the credit itself: after discounts, before tax (F5.11).
    const totals = data.details?.totals;
    const total = Number(totals?.total);
    const tax = Number(totals?.tax ?? 0);
    const cents = Number.isFinite(total) ? total - (Number.isFinite(tax) ? tax : 0) : Number.NaN;
    const micros = Number(row.amount_micros);
    if (currency !== "USD" || !Number.isFinite(cents) || cents * 10_000 < micros) {
      console.warn(`topups: transaction ${txnId} does not match top-up ${row.id}`);
      return "ignored";
    }
    await tx.query("UPDATE wallet_topups SET status = 'paid', paddle_txn_id = $2, paid_at = $3 WHERE id = $1", [row.id, txnId, this.now().toISOString()]);
    await this.options.wallet.grant(row.account_id, "topup", micros, txnId, tx);
    return "applied";
  }

  private async adjustment(tx: Query, data: NonNullable<PaddleEvent["data"]>): Promise<"applied" | "ignored"> {
    const txnId = data.transaction_id;
    if (!txnId) return "ignored";
    if (data.action === "refund" && data.id) {
      // One of our refunds of unused credit: its credit already left the balance.
      // Matched by id, or by transaction while our request has no answer yet.
      const [ours] = await tx.query<{ id: string }>(
        `SELECT r.id FROM credit_refunds r JOIN wallet_topups t ON t.id = r.topup_id
         WHERE r.adjustment_id = $1 OR (r.adjustment_id IS NULL AND r.status = 'requested' AND t.paddle_txn_id = $2)
         ORDER BY r.adjustment_id IS NULL LIMIT 1 FOR UPDATE OF r`,
        [data.id, txnId],
      );
      if (ours) {
        await tx.query("UPDATE credit_refunds SET adjustment_id = coalesce(adjustment_id, $2) WHERE id = $1", [ours.id, data.id]);
        return (await this.decide(tx, ours.id, data.status ?? "")) ? "applied" : "ignored";
      }
    }
    const [topup] = await tx.query<{ id: string; account_id: string; amount_micros: string | number }>("SELECT id, account_id, amount_micros FROM wallet_topups WHERE paddle_txn_id = $1 AND status IN ('paid', 'reversed')", [txnId]);
    if (data.action === "chargeback") {
      // A disputed charge, of credits or of the plan: the account stops until support looks.
      const account = topup?.account_id ?? (data.subscription_id ? await this.accountOfSubscription(tx, data.subscription_id) : null);
      if (!account) return "ignored";
      await tx.query("UPDATE accounts SET billing_blocked_at = coalesce(billing_blocked_at, $2), billing_block_reason = 'chargeback' WHERE id = $1", [account, this.now().toISOString()]);
      if (topup) {
        await this.options.wallet.reverse(account, txnId, null, tx);
        await tx.query("UPDATE wallet_topups SET status = 'reversed' WHERE id = $1", [topup.id]);
      }
      console.warn(`topups: chargeback on ${txnId}; account ${account} blocked`);
      return "applied";
    }
    if (data.action === "refund" && data.status === "approved" && topup) {
      // created and updated can both arrive approved: one reversal per adjustment.
      if (data.id) {
        const first = await tx.query("INSERT INTO paddle_adjustments (adjustment_id) VALUES ($1) ON CONFLICT DO NOTHING RETURNING 1", [data.id]);
        if (first.length === 0) return "ignored";
      }
      const cents = Number(data.totals?.subtotal);
      const micros = Number.isFinite(cents) && cents > 0 ? cents * 10_000 : Number(topup.amount_micros);
      await this.options.wallet.reverse(topup.account_id, txnId, micros, tx);
      if (micros >= Number(topup.amount_micros)) await tx.query("UPDATE wallet_topups SET status = 'reversed' WHERE id = $1", [topup.id]);
      return "applied";
    }
    return "ignored";
  }

  /** For the app: amounts, ceilings, the automatic top-up and the latest top-ups. */
  async summary(accountId: string) {
    type Recent = {
      id: string;
      kind: string;
      amount_micros: string;
      status: string;
      created_at: Date;
      paid_at: Date | null;
      remaining_micros: string | null;
      refund_status: string | null;
      refund_micros: string | null;
    };
    const [cap, auto, recent, blocked, plan, balance] = await Promise.all([
      this.cap(accountId),
      this.auto(accountId),
      this.db.query<Recent>(
        `SELECT t.id, t.kind, t.amount_micros, t.status, t.created_at, t.paid_at, l.remaining_micros, r.status AS refund_status, r.amount_micros AS refund_micros
         FROM wallet_topups t
         LEFT JOIN wallet_lots l ON l.ref = t.paddle_txn_id AND l.account_id = t.account_id
         LEFT JOIN LATERAL (SELECT status, amount_micros FROM credit_refunds WHERE topup_id = t.id ORDER BY created_at DESC, status IN ('requested', 'approved') DESC LIMIT 1) r ON true
         WHERE t.account_id = $1 ORDER BY t.created_at DESC LIMIT 10`,
        [accountId],
      ),
      this.blocked(accountId),
      this.options.entitlements?.plan(accountId),
      this.options.wallet.balance(accountId),
    ]);
    const now = this.now().getTime();
    /** What of a top-up the creator can ask back now, in dollars (0 when nothing). */
    const refundable = (r: Recent) => {
      if (r.status !== "paid" || !r.paid_at || blocked || r.refund_status === "requested" || r.refund_status === "approved") return 0;
      if (now - new Date(r.paid_at).getTime() > REFUND_DAYS * 86_400_000) return 0;
      const cents = Math.floor(Math.min(Number(r.remaining_micros ?? 0), balance) / 10_000);
      return cents >= REFUND_MIN_CENTS ? cents / 100 : 0;
    };
    return {
      configured: Boolean(this.options.paddle),
      amountsUsd: [...TOPUP_AMOUNTS_USD],
      cap,
      auto,
      blocked,
      // Without a paid plan the balance is kept but cannot be used.
      frozen: plan === "free",
      refundDays: REFUND_DAYS,
      recent: recent.map((r) => ({
        id: r.id,
        kind: r.kind,
        amountUsd: Number(r.amount_micros) / MICROS,
        status: r.status,
        createdAt: new Date(r.created_at).toISOString(),
        refundableUsd: refundable(r),
        refundUntil: r.paid_at ? new Date(new Date(r.paid_at).getTime() + REFUND_DAYS * 86_400_000).toISOString() : null,
        refund: r.refund_status ? { status: r.refund_status, amountUsd: Number(r.refund_micros) / MICROS } : null,
      })),
    };
  }
}
