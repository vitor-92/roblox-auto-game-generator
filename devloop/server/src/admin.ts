// The operator's view (F6.1) and the daily spend alarm (F6.2).
//
// Operators are the accounts whose e-mail is in DEVLOOP_ADMIN_EMAILS (comma
// separated). They see totals only: accounts, sessions, what the AI cost us,
// what the wallet charged, the margin, failures and guard events, per day.
// No customer content (tasks, code, ideas) is shown here.
import type { Db } from "./db.js";
import type { Notifier } from "./alerts.js";
import { marketAge } from "./skills.js";
import { sourcesSince } from "./sources.js";

export function adminEmails(raw: string | undefined): Set<string> {
  return new Set(
    (raw ?? "")
      .split(",")
      .map((e) => e.trim().toLowerCase())
      .filter((e) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e)),
  );
}

export class AdminError extends Error {
  readonly status = 403;
  readonly code = "not_admin";
}

const day = (d: Date) => d.toISOString().slice(0, 10);

export class Admin {
  constructor(
    private readonly db: Db,
    private readonly emails: Set<string>,
    private readonly now: () => Date = () => new Date(),
  ) {}

  async isAdmin(accountId: string): Promise<boolean> {
    if (this.emails.size === 0) return false;
    const [row] = await this.db.query<{ email: string }>("SELECT email FROM accounts WHERE id = $1", [accountId]);
    return Boolean(row && this.emails.has(row.email.toLowerCase()));
  }

  async require(accountId: string) {
    if (!(await this.isAdmin(accountId))) throw new AdminError("this page is for PilotBlox's operators");
  }

  /** Real AI cost (all accounts) since the start of today, UTC. */
  async spentToday(): Promise<number> {
    const start = `${day(this.now())}T00:00:00Z`;
    const [row] = await this.db.query<{ usd: number | null }>("SELECT sum(cost_usd)::float8 AS usd FROM usage_events WHERE created_at >= $1", [start]);
    return row?.usd ?? 0;
  }

  /** Totals for the last `days` days, per day, and the current state. */
  async overview(days = 14) {
    const since = new Date(this.now().getTime() - (days - 1) * 86_400_000);
    const from = `${day(since)}T00:00:00Z`;
    const q = <T extends Record<string, unknown>>(sql: string, params: unknown[] = []) => this.db.query<T>(sql, params);
    const [accounts] = await q<{ total: number; recent: number; blocked: number }>(
      "SELECT count(*)::int AS total, count(*) FILTER (WHERE created_at >= $1)::int AS recent, count(*) FILTER (WHERE billing_blocked_at IS NOT NULL)::int AS blocked FROM accounts",
      [from],
    );
    const [paying] = await q<{ n: number }>("SELECT count(*)::int AS n FROM subscriptions WHERE status IN ('active', 'trialing', 'past_due')");
    const perDay = await q<{ day: string; sessions: number; failed: number }>(
      "SELECT to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD') AS day, count(*)::int AS sessions, count(*) FILTER (WHERE status = 'failed')::int AS failed FROM agent_sessions WHERE created_at >= $1 GROUP BY 1",
      [from],
    );
    const cost = await q<{ day: string; usd: number; ideas: number }>(
      "SELECT to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD') AS day, sum(cost_usd)::float8 AS usd, count(*) FILTER (WHERE kind = 'idea')::int AS ideas FROM usage_events WHERE created_at >= $1 GROUP BY 1",
      [from],
    );
    const charged = await q<{ day: string; micros: string }>(
      "SELECT to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD') AS day, sum(-amount_micros + unpaid_micros)::text AS micros FROM wallet_entries WHERE kind = 'charge' AND created_at >= $1 GROUP BY 1",
      [from],
    );
    const unpaid = await q<{ micros: string | null }>("SELECT sum(unpaid_micros)::text AS micros FROM wallet_entries WHERE created_at >= $1", [from]);
    const guard = await q<{ kind: string; n: number }>("SELECT kind, count(*)::int AS n FROM guard_events WHERE created_at >= $1 GROUP BY kind ORDER BY n DESC", [from]);
    const topAccounts = await q<{ account: string; usd: number }>(
      "SELECT left(account_id::text, 8) AS account, sum(cost_usd)::float8 AS usd FROM usage_events WHERE created_at >= $1 GROUP BY account_id ORDER BY usd DESC LIMIT 5",
      [from],
    );

    const rows = [];
    for (let i = 0; i < days; i++) {
      const d = day(new Date(since.getTime() + i * 86_400_000));
      const s = perDay.find((r) => r.day === d);
      const c = cost.find((r) => r.day === d);
      const w = charged.find((r) => r.day === d);
      const costUsd = round(c?.usd ?? 0);
      const chargedUsd = round(Number(w?.micros ?? 0) / 1_000_000);
      rows.push({ day: d, sessions: s?.sessions ?? 0, failed: s?.failed ?? 0, ideas: c?.ideas ?? 0, costUsd, chargedUsd, marginUsd: round(chargedUsd - costUsd) });
    }
    const totals = rows.reduce((t, r) => ({ costUsd: t.costUsd + r.costUsd, chargedUsd: t.chargedUsd + r.chargedUsd, sessions: t.sessions + r.sessions, failed: t.failed + r.failed }), { costUsd: 0, chargedUsd: 0, sessions: 0, failed: 0 });
    return {
      days,
      accounts: { total: accounts?.total ?? 0, new: accounts?.recent ?? 0, blocked: accounts?.blocked ?? 0, paying: paying?.n ?? 0 },
      totals: { ...totals, costUsd: round(totals.costUsd), chargedUsd: round(totals.chargedUsd), marginUsd: round(totals.chargedUsd - totals.costUsd), unpaidUsd: round(Number(unpaid[0]?.micros ?? 0) / 1_000_000) },
      perDay: rows,
      guard,
      // Account ids cut to 8 characters: enough to look one up, not an e-mail.
      topAccounts: topAccounts.map((a) => ({ account: a.account, usd: round(a.usd) })),
      // Visits, waiting list, accounts and paying accounts per origin (U4).
      sources: await sourcesSince(this.db, from),
      // How old the market notes behind the idea scores are (refresh them every 30 days).
      market: marketAge(),
    };
  }
}

const round = (n: number) => Math.round(n * 10_000) / 10_000;

/**
 * Every hour: when today's real AI cost passes the alarm, each operator gets a
 * notice (once a day), and the log says it. DEVLOOP_DAILY_SPEND_ALARM_USD,
 * default US$ 20.
 */
export class SpendAlarm {
  constructor(
    private readonly admin: Admin,
    private readonly db: Db,
    private readonly notifier: Notifier,
    private readonly emails: Set<string>,
    private readonly limitUsd: number,
    private readonly now: () => Date = () => new Date(),
  ) {}

  async tick(): Promise<boolean> {
    const spent = await this.admin.spentToday();
    if (spent < this.limitUsd || this.emails.size === 0) return false;
    const today = day(this.now());
    const operators = await this.db.query<{ id: string }>("SELECT id FROM accounts WHERE lower(email) = ANY($1::text[])", [[...this.emails]]);
    let sent = false;
    for (const operator of operators) {
      const fresh = await this.notifier.notify(operator.id, {
        kind: "spend_alarm",
        title: "Daily AI spend alarm",
        body: `The AI has cost US$ ${spent.toFixed(2)} today (UTC), above the alarm of US$ ${this.limitUsd.toFixed(2)}. Check the operator page.`,
        dedupeKey: `spend_alarm:${today}`,
        params: { spent: spent.toFixed(2), limit: this.limitUsd.toFixed(2) },
      });
      sent ||= fresh;
    }
    if (sent) console.warn(`spend alarm: US$ ${spent.toFixed(2)} today, alarm at US$ ${this.limitUsd.toFixed(2)}`);
    return sent;
  }

  start(everyMs = 60 * 60 * 1000) {
    setInterval(() => void this.tick().catch(() => undefined), everyMs).unref();
  }
}
