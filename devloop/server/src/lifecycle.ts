// The account's data over its life (F3.8, Brazil's LGPD): telemetry days kept
// 90 days, telemetry closed when an account is cancelled (phase 4 calls it),
// and, on request, an export of everything we keep and the deletion of it all.
import type { Db } from "./db.js";
import { MARGIN_TENTHS } from "./wallet.js";

// Amounts in the export are what the creator paid (prices), never our real AI cost or token counts.
const PRICE = MARGIN_TENTHS / 10;

export const METRIC_RETENTION_DAYS = 90;

/** Deletes telemetry days older than the retention. */
export async function purgeOldMetrics(db: Db, days = METRIC_RETENTION_DAYS): Promise<number> {
  const rows = await db.query("DELETE FROM metric_days WHERE day < (now() - make_interval(days => $1))::date RETURNING 1", [days]);
  return rows.length;
}

/** On cancellation: every telemetry token stops working; the data waits for the retention purge. */
export async function closeTelemetry(db: Db, accountId: string): Promise<number> {
  const rows = await db.query("UPDATE telemetry_projects SET revoked_at = now() WHERE account_id = $1 AND revoked_at IS NULL RETURNING 1", [accountId]);
  return rows.length;
}

/**
 * Everything PilotBlox keeps about the account, as plain JSON: no token or
 * refresh hashes, and no session contents (already deleted after 14 days;
 * the creator's code is in their own project anyway).
 */
export async function exportAccount(db: Db, accountId: string) {
  const q = <T extends Record<string, unknown>>(sql: string) => db.query<T>(sql, [accountId]);
  const [account] = await q<{ email: string; created_at: Date }>("SELECT email, created_at FROM accounts WHERE id = $1");
  return {
    exportedAt: new Date().toISOString(),
    account,
    devices: await q("SELECT name, created_at, last_seen_at, revoked_at FROM devices WHERE account_id = $1 ORDER BY created_at"),
    limits: await q("SELECT session_usd, daily_usd, monthly_usd, updated_at FROM account_limits WHERE account_id = $1"),
    sessions: await q(`SELECT id, task, status, project_id, run->>'finalText' AS summary, round(((run->>'costUsd')::float8 * ${PRICE})::numeric, 4)::float8 AS price_usd, created_at FROM agent_sessions WHERE account_id = $1 ORDER BY created_at`),
    ideas: await q("SELECT idea, criteria, total, verdict, created_at FROM ideas WHERE account_id = $1 AND verdict <> 'withheld' ORDER BY created_at"),
    usage: await q(`SELECT kind, round((cost_usd * ${PRICE})::numeric, 4)::float8 AS price_usd, created_at FROM usage_events WHERE account_id = $1 ORDER BY id`),
    schedules: await q("SELECT project_name, kind, weekday, hour, minute, timezone, enabled, created_at FROM schedules WHERE account_id = $1"),
    autonomousRuns: await q("SELECT project_name, max_cycles, status, stop_reason, created_at FROM autonomy_runs WHERE account_id = $1 ORDER BY created_at"),
    telemetry: await q("SELECT t.name, t.project_id, t.created_at, t.revoked_at, d.day::text AS day, d.sums, d.maxes, d.errors FROM telemetry_projects t LEFT JOIN metric_days d ON d.telemetry_id = t.id WHERE t.account_id = $1 ORDER BY t.name, d.day"),
    notifications: await q("SELECT kind, title, body, params, read_at, created_at FROM notifications WHERE account_id = $1 ORDER BY created_at"),
    wallet: await q("SELECT kind, amount_micros::text, balance_after_micros::text, unpaid_micros::text, usage_kind, created_at FROM wallet_entries WHERE account_id = $1 ORDER BY id"),
    topUps: await q("SELECT kind, amount_micros::text, status, paddle_txn_id, created_at, paid_at FROM wallet_topups WHERE account_id = $1 ORDER BY created_at"),
    guardEvents: await q("SELECT kind, place, copied_words, created_at FROM guard_events WHERE account_id = $1 ORDER BY created_at"),
  };
}

/** Deletes the account and everything that hangs from it (every table cascades), plus its login codes. */
export async function deleteAccount(db: Db, accountId: string): Promise<boolean> {
  return db.transaction(async (tx) => {
    const [account] = await tx.query<{ email: string }>("SELECT email FROM accounts WHERE id = $1", [accountId]);
    if (!account) return false;
    await tx.query("DELETE FROM login_codes WHERE email = $1", [account.email]);
    await tx.query("DELETE FROM waitlist WHERE email = $1", [account.email]);
    await tx.query("DELETE FROM accounts WHERE id = $1", [accountId]);
    return true;
  });
}
