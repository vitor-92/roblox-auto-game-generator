// AI credit wallet (F4.4; DESKTOP.md section 12, "Carteira de créditos").
//
// The subscription unlocks features; the AI is paid apart, from a prepaid
// balance. Every model call is charged at its real cost plus MARGIN, rounded
// up to the micro-dollar. Without balance the agent does not start, and a
// running cycle stops cleanly before its next turn. The balance never goes
// below zero: a turn that costs more than what is left takes what is left and
// the rest is recorded as unpaid (our loss, kept small by capping each
// session's budget at what the balance can pay).
//
// Credit comes in lots valid VALID_MONTHS; charges use the lot that expires
// first, and an expired lot's remainder leaves the balance with its own entry.
// Every change to the balance runs in one transaction that locks the account's
// wallet row, so two sessions charging at once cannot both spend the same
// credit.
import type { Db } from "./db.js";

export const MICROS = 1_000_000;
/** Real token cost plus 30% (decision 12.6). In tenths, for integer math. */
export const MARGIN_TENTHS = 13;
export const WELCOME_MICROS = 5 * MICROS;

/** AI credit included in each plan per billing period, in dollars. */
export type PlanCredits = Record<"creator" | "pro" | "studio", number>;
export const DEFAULT_PLAN_CREDITS: PlanCredits = { creator: 5, pro: 15, studio: 40 };

/** Reads `creator=5,pro=15,studio=40` (DEVLOOP_PLAN_CREDITS_USD); a missing or bad entry keeps its default. */
export function planCredits(raw: string | undefined): PlanCredits {
  const out = { ...DEFAULT_PLAN_CREDITS };
  for (const part of (raw ?? "").split(",")) {
    const [name, value] = part.split("=").map((s) => s.trim());
    const usdValue = Number(value);
    if (name in out && value !== "" && Number.isFinite(usdValue) && usdValue >= 0 && usdValue <= 500) out[name as keyof PlanCredits] = usdValue;
  }
  return out;
}
export const VALID_MONTHS = 12;
/** Below this the agent does not start (a turn on a real game costs more). */
export const MIN_START_MICROS = 50_000;
/** Estimate before a run when the account has too few runs of its own. */
export const DEFAULT_ESTIMATE_MICROS = 150_000;

export type Query = Pick<Db, "query">;
export type EntryKind = "topup" | "bonus" | "charge" | "expire" | "reversal" | "restored";

/** Real cost in dollars to the price charged, in micro-dollars: cost x 1.3, rounded up. */
export function priceMicros(costUsd: number): number {
  if (!Number.isFinite(costUsd) || costUsd <= 0) return 0;
  const cost = Math.round(costUsd * MICROS);
  return Math.ceil((cost * MARGIN_TENTHS) / 10);
}

export const usd = (micros: number) => Math.round(micros) / MICROS;

/**
 * What the creator pays for a real cost, in dollars (the app shows it as
 * credits, 100 to the dollar). The real cost and the margin never leave the
 * server: every amount the app or the site gets is a price.
 */
export const priceUsd = (costUsd: number) => usd(priceMicros(costUsd));

/** The real cost a price pays for, in dollars (a spending cap set in credits, as a session budget). */
export function costForPrice(priceUsdValue: number): number {
  if (!Number.isFinite(priceUsdValue) || priceUsdValue <= 0) return 0;
  return Math.floor((priceUsdValue * MICROS * 10) / MARGIN_TENTHS) / MICROS;
}

/** What a balance can pay for in real cost (the session's budget), in dollars. */
export function payableUsd(balanceMicros: number): number {
  return Math.floor((balanceMicros * 10) / MARGIN_TENTHS) / MICROS;
}

function addMonths(date: Date, months: number): Date {
  const out = new Date(date);
  out.setUTCMonth(out.getUTCMonth() + months);
  return out;
}

export class Wallet {
  /** After a charge, with the new balance (the automatic top-up, F4.5). Errors are logged, never thrown. */
  onCharged?: (accountId: string, balanceMicros: number) => Promise<unknown>;

  /**
   * `enforced`: charge and block only when billing runs (Paddle configured);
   * in the open beta nothing is charged, as with the plans.
   */
  constructor(
    private readonly db: Db,
    readonly enforced: boolean,
    private readonly now: () => Date = () => new Date(),
  ) {}

  /** Locks (creating if needed) the account's wallet row; returns the balance. */
  private async lock(tx: Query, accountId: string): Promise<number> {
    await tx.query("INSERT INTO wallets (account_id) VALUES ($1) ON CONFLICT DO NOTHING", [accountId]);
    const [row] = await tx.query<{ balance_micros: string | number }>("SELECT balance_micros FROM wallets WHERE account_id = $1 FOR UPDATE", [accountId]);
    return Number(row?.balance_micros ?? 0);
  }

  private async setBalance(tx: Query, accountId: string, balance: number) {
    await tx.query("UPDATE wallets SET balance_micros = $2, updated_at = now() WHERE account_id = $1", [accountId, balance]);
  }

  /** Inside a locked transaction: moves expired lots' remainder out of the balance. */
  private async expireIn(tx: Query, accountId: string, balance: number): Promise<number> {
    const lots = await tx.query<{ id: string; remaining_micros: string | number }>(
      "SELECT id, remaining_micros FROM wallet_lots WHERE account_id = $1 AND remaining_micros > 0 AND expires_at <= $2 ORDER BY expires_at, id",
      [accountId, this.now().toISOString()],
    );
    for (const lot of lots) {
      const amount = Math.min(Number(lot.remaining_micros), balance);
      await tx.query("UPDATE wallet_lots SET remaining_micros = 0 WHERE id = $1", [lot.id]);
      balance -= amount;
      await tx.query("INSERT INTO wallet_entries (account_id, kind, amount_micros, balance_after_micros, lot_id) VALUES ($1, 'expire', $2, $3, $4)", [accountId, -amount, balance, lot.id]);
    }
    if (lots.length > 0) await this.setBalance(tx, accountId, balance);
    return balance;
  }

  /**
   * Adds a lot of credit. `ref` makes it idempotent (a repeated webhook or a
   * second welcome adds nothing). Runs in the caller's transaction if given.
   */
  async grant(accountId: string, source: "topup" | "bonus", micros: number, ref: string, tx?: Query, expiresAt?: Date): Promise<"granted" | "repeat"> {
    if (!Number.isSafeInteger(micros) || micros <= 0) throw new Error("grant must be a positive whole number of micro-dollars");
    const body = async (q: Query) => {
      let balance = await this.lock(q, accountId);
      balance = await this.expireIn(q, accountId, balance);
      const [lot] = await q.query<{ id: string }>(
        "INSERT INTO wallet_lots (account_id, source, amount_micros, remaining_micros, ref, expires_at) VALUES ($1, $2, $3, $3, $4, $5) ON CONFLICT (ref) DO NOTHING RETURNING id",
        [accountId, source, micros, ref, (expiresAt ?? addMonths(this.now(), VALID_MONTHS)).toISOString()],
      );
      if (!lot) return "repeat" as const;
      balance += micros;
      await this.setBalance(q, accountId, balance);
      await q.query("INSERT INTO wallet_entries (account_id, kind, amount_micros, balance_after_micros, lot_id) VALUES ($1, $2, $3, $4, $5)", [accountId, source, micros, balance, lot.id]);
      return "granted" as const;
    };
    return tx ? body(tx) : this.db.transaction(body);
  }

  /**
   * The AI credit a plan includes for one billing period: once per period
   * (the period's end is in the ref), and it expires with the period, so
   * unused credit does not pile up.
   */
  async planCredit(accountId: string, micros: number, periodEnd: string, tx?: Query): Promise<"granted" | "repeat"> {
    const end = new Date(periodEnd);
    if (micros <= 0 || Number.isNaN(end.getTime()) || end <= this.now()) return "repeat";
    const base = `plan:${accountId}:${end.toISOString()}`;
    const q = tx ?? this.db;
    // An upgrade inside the period tops the period's credit up to the bigger plan's: only the difference.
    const [given] = await q.query<{ micros: string | null }>("SELECT sum(amount_micros) AS micros FROM wallet_lots WHERE ref = $1 OR ref LIKE $2", [base, `${base}:%`]);
    const missing = micros - Number(given?.micros ?? 0);
    if (missing <= 0) return "repeat";
    return this.grant(accountId, "bonus", missing, Number(given?.micros ?? 0) > 0 ? `${base}:${micros}` : base, tx, end);
  }

  /** The US$ 5 welcome credit, once per account, on its first subscription. */
  welcome(accountId: string, tx?: Query) {
    return this.grant(accountId, "bonus", WELCOME_MICROS, `welcome:${accountId}`, tx);
  }

  /**
   * Charges one model call: real cost plus margin, from the lots that expire
   * first. Never takes the balance below zero; what it cannot cover is kept
   * as unpaid. Does nothing when not enforced.
   */
  async charge(accountId: string, costUsd: number, from: { sessionId?: string; kind: "agent_turn" | "idea" | "image" }): Promise<{ chargedMicros: number; unpaidMicros: number; balanceMicros: number } | null> {
    if (!this.enforced) return null;
    const price = priceMicros(costUsd);
    if (price === 0) return null;
    const result = await this.db.transaction(async (tx) => {
      let balance = await this.lock(tx, accountId);
      balance = await this.expireIn(tx, accountId, balance);
      const paid = Math.min(price, balance);
      let left = paid;
      const lots = await tx.query<{ id: string; remaining_micros: string | number }>(
        "SELECT id, remaining_micros FROM wallet_lots WHERE account_id = $1 AND remaining_micros > 0 ORDER BY expires_at, id",
        [accountId],
      );
      for (const lot of lots) {
        if (left === 0) break;
        const take = Math.min(left, Number(lot.remaining_micros));
        await tx.query("UPDATE wallet_lots SET remaining_micros = remaining_micros - $2 WHERE id = $1", [lot.id, take]);
        left -= take;
      }
      balance -= paid;
      await this.setBalance(tx, accountId, balance);
      await tx.query(
        "INSERT INTO wallet_entries (account_id, kind, amount_micros, balance_after_micros, cost_micros, unpaid_micros, session_id, usage_kind) VALUES ($1, 'charge', $2, $3, $4, $5, $6, $7)",
        [accountId, -paid, balance, Math.round(costUsd * MICROS), price - paid, from.sessionId ?? null, from.kind],
      );
      if (price > paid) console.warn(`wallet: ${accountId} charge left ${price - paid} micros unpaid`);
      return { chargedMicros: paid, unpaidMicros: price - paid, balanceMicros: balance };
    });
    await this.onCharged?.(accountId, result.balanceMicros).catch((error: unknown) => console.error("wallet: after charge:", error instanceof Error ? error.message : error));
    return result;
  }

  /**
   * Takes back credit of one lot (a refund or a chargeback of its top-up),
   * at most what is left of it and of the balance. Returns what was taken.
   */
  async reverse(accountId: string, ref: string, micros: number | null, tx: Query): Promise<number> {
    let balance = await this.lock(tx, accountId);
    const [lot] = await tx.query<{ id: string; remaining_micros: string | number }>("SELECT id, remaining_micros FROM wallet_lots WHERE ref = $1 AND account_id = $2", [ref, accountId]);
    if (!lot) return 0;
    const take = Math.min(micros ?? Number.POSITIVE_INFINITY, Number(lot.remaining_micros), balance);
    if (take <= 0) return 0;
    await tx.query("UPDATE wallet_lots SET remaining_micros = remaining_micros - $2 WHERE id = $1", [lot.id, take]);
    balance -= take;
    await this.setBalance(tx, accountId, balance);
    await tx.query("INSERT INTO wallet_entries (account_id, kind, amount_micros, balance_after_micros, lot_id) VALUES ($1, 'reversal', $2, $3, $4)", [accountId, -take, balance, lot.id]);
    return take;
  }

  /**
   * Puts credit taken from one lot back into it (a refund that did not go
   * through), at most what was taken from it. Returns what was put back.
   */
  async restore(accountId: string, ref: string, micros: number, tx: Query): Promise<number> {
    let balance = await this.lock(tx, accountId);
    const [lot] = await tx.query<{ id: string; amount_micros: string | number; remaining_micros: string | number }>(
      "SELECT id, amount_micros, remaining_micros FROM wallet_lots WHERE ref = $1 AND account_id = $2",
      [ref, accountId],
    );
    if (!lot) return 0;
    const give = Math.min(micros, Number(lot.amount_micros) - Number(lot.remaining_micros));
    if (give <= 0) return 0;
    await tx.query("UPDATE wallet_lots SET remaining_micros = remaining_micros + $2 WHERE id = $1", [lot.id, give]);
    balance += give;
    await this.setBalance(tx, accountId, balance);
    await tx.query("INSERT INTO wallet_entries (account_id, kind, amount_micros, balance_after_micros, lot_id) VALUES ($1, 'restored', $2, $3, $4)", [accountId, give, balance, lot.id]);
    return give;
  }

  /** What is left of one lot (a top-up's credit), at most the balance, read under the wallet's lock. */
  async unused(accountId: string, ref: string, tx: Query): Promise<{ micros: number; expiresAt: Date | null }> {
    const balance = await this.lock(tx, accountId);
    const [lot] = await tx.query<{ remaining_micros: string | number; expires_at: Date }>("SELECT remaining_micros, expires_at FROM wallet_lots WHERE ref = $1 AND account_id = $2", [ref, accountId]);
    if (!lot) return { micros: 0, expiresAt: null };
    return { micros: Math.max(0, Math.min(Number(lot.remaining_micros), balance)), expiresAt: new Date(lot.expires_at) };
  }

  /** The current balance, after moving out what expired. */
  async balance(accountId: string): Promise<number> {
    return this.db.transaction(async (tx) => this.expireIn(tx, accountId, await this.lock(tx, accountId)));
  }

  /** Before each turn: whether the balance is used up (the running cycle stops cleanly). */
  async blocker(accountId: string): Promise<"no_credits" | null> {
    if (!this.enforced) return null;
    return (await this.balance(accountId)) <= 0 ? "no_credits" : null;
  }

  /** What one run usually costs this account: the median of its last 20 charged runs. */
  async estimate(accountId: string): Promise<number> {
    const rows = await this.db.query<{ total: string | number }>(
      `SELECT sum(-amount_micros + unpaid_micros) AS total FROM wallet_entries
       WHERE account_id = $1 AND kind = 'charge' AND session_id IS NOT NULL
       GROUP BY session_id ORDER BY max(created_at) DESC LIMIT 20`,
      [accountId],
    );
    if (rows.length < 3) return DEFAULT_ESTIMATE_MICROS;
    const sorted = rows.map((r) => Number(r.total)).sort((a, b) => a - b);
    const mid = Math.floor(sorted.length / 2);
    return sorted.length % 2 ? sorted[mid] : Math.round((sorted[mid - 1] + sorted[mid]) / 2);
  }

  /** What each session was charged, in micro-dollars (price, paid or not). */
  async charged(sessionIds: string[]): Promise<Map<string, number>> {
    if (sessionIds.length === 0) return new Map();
    const rows = await this.db.query<{ session_id: string; total: string | number }>(
      "SELECT session_id, sum(-amount_micros + unpaid_micros) AS total FROM wallet_entries WHERE kind = 'charge' AND session_id = ANY($1::uuid[]) GROUP BY session_id",
      [sessionIds],
    );
    return new Map(rows.map((r) => [r.session_id, Number(r.total)]));
  }

  /** Balance, estimate, lots and the latest entries, in dollars, for the app. */
  async summary(accountId: string) {
    const balance = await this.balance(accountId);
    const [estimate, lots, entries] = await Promise.all([
      this.estimate(accountId),
      this.db.query<{ source: string; amount_micros: string; remaining_micros: string; expires_at: Date }>(
        "SELECT source, amount_micros, remaining_micros, expires_at FROM wallet_lots WHERE account_id = $1 AND remaining_micros > 0 ORDER BY expires_at, id",
        [accountId],
      ),
      // The run behind a charge: its kind (first build, fix, launch...) and its game, so the app can say where credit went.
      this.db.query<{
        kind: EntryKind;
        amount_micros: string;
        balance_after_micros: string;
        unpaid_micros: string;
        session_id: string | null;
        usage_kind: string | null;
        created_at: Date;
        session_kind: string | null;
        project_id: string | null;
      }>(
        `SELECT e.kind, e.amount_micros, e.balance_after_micros, e.unpaid_micros, e.session_id, e.usage_kind, e.created_at, s.kind AS session_kind, s.project_id
           FROM wallet_entries e LEFT JOIN agent_sessions s ON s.id = e.session_id AND s.account_id = e.account_id
          WHERE e.account_id = $1 ORDER BY e.id DESC LIMIT 100`,
        [accountId],
      ),
    ]);
    return {
      enforced: this.enforced,
      balanceUsd: usd(balance),
      estimateUsd: usd(estimate),
      lots: lots.map((l) => ({ source: l.source, amountUsd: usd(Number(l.amount_micros)), remainingUsd: usd(Number(l.remaining_micros)), expiresAt: new Date(l.expires_at).toISOString() })),
      entries: entries.map((e) => ({
        kind: e.kind,
        amountUsd: usd(Number(e.amount_micros)),
        balanceAfterUsd: usd(Number(e.balance_after_micros)),
        unpaidUsd: usd(Number(e.unpaid_micros)),
        sessionId: e.session_id,
        usage: e.usage_kind,
        sessionKind: e.session_kind,
        projectId: e.project_id,
        createdAt: new Date(e.created_at).toISOString(),
      })),
    };
  }
}
