// Usage limits and the usage ledger (F2.12).
//
// Every model call is recorded with its tokens and real cost (`usage_events`),
// the format the phase 4 wallet charges from. The creator sets three caps in
// dollars: per session, per day and per month (UTC). They are checked before
// a session or an idea starts and again before every agent turn.
import type { Tokens } from "./agent.js";
import type { Db } from "./db.js";
import { MARGIN_TENTHS } from "./wallet.js";

/**
 * The creator's spending caps, as prices in dollars (the app shows credits,
 * 100 to the dollar): what runs cost the creator, never the real AI cost.
 */
export type Limits = { sessionUsd: number; dailyUsd: number; monthlyUsd: number };
export const DEFAULT_LIMITS: Limits = { sessionUsd: 1, dailyUsd: 3, monthlyUsd: 30 };
export const LIMIT_RANGES: Record<keyof Limits, [number, number]> = { sessionUsd: [0.1, 10], dailyUsd: [0.2, 75], monthlyUsd: [1, 750] };

export type LimitCode = "daily_limit" | "monthly_limit";

/** Checks the creator's caps: each in range, a session within a day, a day within a month. */
export function validateLimits(raw: unknown): Limits | string {
  if (!raw || typeof raw !== "object") return "send sessionUsd, dailyUsd and monthlyUsd";
  const value = raw as Record<string, unknown>;
  const limits = {} as Limits;
  for (const key of Object.keys(LIMIT_RANGES) as (keyof Limits)[]) {
    const n = value[key];
    const [min, max] = LIMIT_RANGES[key];
    if (typeof n !== "number" || !Number.isFinite(n) || n < min || n > max) return `${key} must be between ${min} and ${max}`;
    limits[key] = Math.round(n * 100) / 100;
  }
  if (limits.sessionUsd > limits.dailyUsd) return "the session limit cannot be above the daily limit";
  if (limits.dailyUsd > limits.monthlyUsd) return "the daily limit cannot be above the monthly limit";
  return limits;
}

export type UsageEntry = { sessionId?: string; kind: "agent_turn" | "idea" | "image"; model: string; tokens: Tokens; costUsd: number };

const startOfDay = (now: Date) => new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
const startOfMonth = (now: Date) => new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1));

export class Usage {
  constructor(
    private readonly db: Db,
    private readonly now: () => Date = () => new Date(),
  ) {}

  async record(accountId: string, entry: UsageEntry): Promise<void> {
    await this.db.query(
      "INSERT INTO usage_events (account_id, session_id, kind, model, input_tokens, output_tokens, cache_write_tokens, cache_read_tokens, cost_usd) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)",
      [accountId, entry.sessionId ?? null, entry.kind, entry.model, entry.tokens.input, entry.tokens.output, entry.tokens.cacheWrite, entry.tokens.cacheRead, entry.costUsd],
    );
  }

  async limits(accountId: string): Promise<Limits> {
    const [row] = await this.db.query<{ session_usd: number; daily_usd: number; monthly_usd: number }>(
      "SELECT session_usd, daily_usd, monthly_usd FROM account_limits WHERE account_id = $1",
      [accountId],
    );
    return row ? { sessionUsd: row.session_usd, dailyUsd: row.daily_usd, monthlyUsd: row.monthly_usd } : { ...DEFAULT_LIMITS };
  }

  async setLimits(accountId: string, limits: Limits): Promise<void> {
    await this.db.query(
      "INSERT INTO account_limits (account_id, session_usd, daily_usd, monthly_usd) VALUES ($1, $2, $3, $4) ON CONFLICT (account_id) DO UPDATE SET session_usd = $2, daily_usd = $3, monthly_usd = $4, updated_at = now()",
      [accountId, limits.sessionUsd, limits.dailyUsd, limits.monthlyUsd],
    );
  }

  /** What the creator spent today and this month (UTC), at our prices: the real cost with the margin. */
  async spent(accountId: string): Promise<{ todayUsd: number; monthUsd: number }> {
    const now = this.now();
    const [row] = await this.db.query<{ today: number; month: number }>(
      "SELECT coalesce(sum(cost_usd) FILTER (WHERE created_at >= $2), 0) AS today, coalesce(sum(cost_usd), 0) AS month FROM usage_events WHERE account_id = $1 AND created_at >= $3",
      [accountId, startOfDay(now).toISOString(), startOfMonth(now).toISOString()],
    );
    const price = (cost: unknown) => (Number(cost ?? 0) * MARGIN_TENTHS) / 10;
    return { todayUsd: price(row?.today), monthUsd: price(row?.month) };
  }

  /** The cap that is already used up, if any. */
  async blocker(accountId: string): Promise<LimitCode | null> {
    const [limits, spent] = await Promise.all([this.limits(accountId), this.spent(accountId)]);
    if (spent.monthUsd >= limits.monthlyUsd) return "monthly_limit";
    if (spent.todayUsd >= limits.dailyUsd) return "daily_limit";
    return null;
  }

  /** Limits and spend for the app: what the creator set and what is left. */
  async summary(accountId: string) {
    const [limits, spent] = await Promise.all([this.limits(accountId), this.spent(accountId)]);
    const round = (n: number) => Math.round(n * 10_000) / 10_000;
    return { limits, todayUsd: round(spent.todayUsd), monthUsd: round(spent.monthUsd), ranges: LIMIT_RANGES };
  }
}
