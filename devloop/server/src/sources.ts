// Where sign-ups come from (U4): the landing page's `?ref=` and `utm_*` tags,
// or the site that linked to it, kept with the waiting-list e-mail and the
// new account, and counted per day for visits. No cookie and nothing about
// the visitor: the site sends the tags it saw, this file cleans them.
import type { Db } from "./db.js";

export const UTM_KEYS = ["utm_source", "utm_medium", "utm_campaign", "utm_content", "utm_term"] as const;
export type Attribution = { source: string; utm: Partial<Record<(typeof UTM_KEYS)[number], string>> | null };

const TAG = /^[\p{L}\p{N}._\-+ ]{1,64}$/u;
const clean = (value: unknown): string | null => {
  if (typeof value !== "string") return null;
  const text = value.trim().toLowerCase();
  return TAG.test(text) ? text : null;
};

/**
 * The origin of a visit or sign-up, from what the site sent: `ref`, then
 * `utm_source`, then the host of the page that linked here, else "direct".
 * Anything that is not a short plain tag is dropped.
 */
export function attribution(raw: unknown): Attribution {
  const body = raw && typeof raw === "object" ? (raw as Record<string, unknown>) : {};
  const utm: Attribution["utm"] = {};
  for (const key of UTM_KEYS) {
    const value = clean(body[key]);
    if (value) utm[key] = value;
  }
  const referrer = typeof body.referrer === "string" && /^[a-z0-9.-]{1,253}$/i.test(body.referrer) ? body.referrer.toLowerCase().replace(/^www\./, "") : null;
  const source = clean(body.ref) ?? utm.utm_source ?? referrer ?? "direct";
  return { source, utm: Object.keys(utm).length ? utm : null };
}

export type SourceRow = { source: string; visits: number; waitlist: number; accounts: number; paying: number };

/** Counts a landing visit for its origin, by day (UTC). */
export async function countVisit(db: Db, source: string, now = new Date()): Promise<void> {
  await db.query("INSERT INTO site_visits (day, source, visits) VALUES ($1, $2, 1) ON CONFLICT (day, source) DO UPDATE SET visits = site_visits.visits + 1", [now.toISOString().slice(0, 10), source]);
}

/** Visits, waiting-list sign-ups, new accounts and paying accounts per origin since `from`, busiest first. */
export async function sourcesSince(db: Db, from: string): Promise<SourceRow[]> {
  const rows = await db.query<{ source: string; visits: number; waitlist: number; accounts: number; paying: number }>(
    `WITH v AS (SELECT source, sum(visits)::int AS n FROM site_visits WHERE day >= $1::date GROUP BY source),
          w AS (SELECT coalesce(source, 'direct') AS source, count(*)::int AS n FROM waitlist WHERE created_at >= $1 GROUP BY 1),
          a AS (SELECT coalesce(a.source, 'direct') AS source, count(*)::int AS n,
                       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM subscriptions s WHERE s.account_id = a.id AND s.status IN ('active', 'trialing', 'past_due')))::int AS paying
                FROM accounts a WHERE a.created_at >= $1 GROUP BY 1)
     SELECT s.source, coalesce(v.n, 0) AS visits, coalesce(w.n, 0) AS waitlist, coalesce(a.n, 0) AS accounts, coalesce(a.paying, 0) AS paying
     FROM (SELECT source FROM v UNION SELECT source FROM w UNION SELECT source FROM a) s
     LEFT JOIN v ON v.source = s.source LEFT JOIN w ON w.source = s.source LEFT JOIN a ON a.source = s.source
     ORDER BY visits DESC, waitlist DESC, accounts DESC, s.source`,
    [from],
  );
  return rows.slice(0, 30);
}
