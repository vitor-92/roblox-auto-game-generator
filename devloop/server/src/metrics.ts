// Aggregations over a game's daily telemetry (F3.3): what the dashboards
// (F3.4), the agent (F3.5) and the alerts (F3.6) read. Pure: days in,
// summary out. Counter names come from the game kit (kit/telemetry).
export type MetricDay = { day: string; sums: Record<string, number>; maxes: Record<string, number>; errors: Record<string, number> };

export type DaySummary = {
  day: string;
  players: number;
  newPlayers: number;
  sessions: number;
  /** Average session length in minutes, null without sessions. */
  sessionMinutes: number | null;
  playersMax: number;
  robux: number;
  errors: number;
  /** Returning players on this day / new players one (seven) days before. */
  d1: number | null;
  d7: number | null;
};

export type VersionStats = { version: number; sessions: number; sessionMinutes: number | null; errors: number; errorsPerSession: number | null };

export type Summary = {
  from: string;
  to: string;
  days: DaySummary[];
  totals: { players: number; newPlayers: number; sessions: number; sessionMinutes: number | null; robux: number; errors: number };
  /** Averages over the days that have a value. */
  retention: { d1: number | null; d7: number | null };
  funnels: { name: string; steps: { index: number; step: string; count: number; ofFirst: number | null }[] }[];
  robuxByProduct: { productId: string; robux: number }[];
  errorsByVersion: { version: string; errors: number }[];
  /** Sessions, playtime and errors per place version (kit counters *_v<version>). */
  versions: VersionStats[];
  topErrors: { message: string; count: number }[];
  /** Custom events (everything the kit does not count by itself). */
  events: { name: string; count: number }[];
};

const BUILT_IN = new Set(["dau", "new_players", "d1_return", "d7_return", "sessions", "session_seconds", "robux", "errors"]);
const round = (n: number, digits = 3) => Math.round(n * 10 ** digits) / 10 ** digits;
const ratio = (a: number, b: number) => (b > 0 ? round(a / b) : null);
const average = (values: (number | null)[]) => {
  const present = values.filter((v): v is number => v !== null);
  return present.length ? round(present.reduce((s, v) => s + v, 0) / present.length) : null;
};

function dayBefore(day: string, n: number): string {
  return new Date(Date.parse(`${day}T00:00:00Z`) - n * 86_400_000).toISOString().slice(0, 10);
}

/** `days` may include days before `from` (needed for D1 and D7 at the start of the range). */
export function summarize(days: MetricDay[], from: string, to: string): Summary {
  const byDay = new Map(days.map((d) => [d.day, d]));
  const sum = (d: MetricDay | undefined, key: string) => d?.sums[key] ?? 0;
  const inRange = days.filter((d) => d.day >= from && d.day <= to).sort((a, b) => a.day.localeCompare(b.day));

  const daySummaries: DaySummary[] = inRange.map((d) => {
    const sessions = sum(d, "sessions");
    return {
      day: d.day,
      players: sum(d, "dau"),
      newPlayers: sum(d, "new_players"),
      sessions,
      // Without a playtime count that day the average is unknown, not zero.
      sessionMinutes: sessions > 0 && "session_seconds" in d.sums ? round(sum(d, "session_seconds") / sessions / 60, 1) : null,
      playersMax: d.maxes.players_max ?? 0,
      robux: sum(d, "robux"),
      errors: sum(d, "errors"),
      d1: ratio(sum(d, "d1_return"), sum(byDay.get(dayBefore(d.day, 1)), "new_players")),
      d7: ratio(sum(d, "d7_return"), sum(byDay.get(dayBefore(d.day, 7)), "new_players")),
    };
  });

  const totalOf = (key: string) => inRange.reduce((s, d) => s + sum(d, key), 0);
  const sessions = totalOf("sessions");

  // Every other sums key, added over the range, sorted into its group.
  const counts = new Map<string, number>();
  for (const d of inRange) for (const [k, v] of Object.entries(d.sums)) counts.set(k, (counts.get(k) ?? 0) + v);
  const funnels = new Map<string, { index: number; step: string; count: number }[]>();
  const robuxByProduct: Summary["robuxByProduct"] = [];
  const errorsByVersion: Summary["errorsByVersion"] = [];
  const events: Summary["events"] = [];
  for (const [key, count] of counts) {
    const funnel = /^funnel__([a-z0-9_]+?)__(\d{2})_([a-z0-9_]+)$/.exec(key);
    const product = /^robux_p(\d+)$/.exec(key);
    const version = /^errors_v(\d+)$/.exec(key);
    const perVersion = /^(sessions|session_seconds)_v(\d+)$/.exec(key);
    if (perVersion) continue;
    if (funnel) {
      const steps = funnels.get(funnel[1]) ?? [];
      steps.push({ index: Number(funnel[2]), step: funnel[3], count });
      funnels.set(funnel[1], steps);
    } else if (product) robuxByProduct.push({ productId: product[1], robux: count });
    else if (version) errorsByVersion.push({ version: version[1], errors: count });
    else if (!BUILT_IN.has(key) && !key.endsWith("_sum")) events.push({ name: key, count });
  }

  const messages = new Map<string, number>();
  for (const d of inRange) for (const [m, c] of Object.entries(d.errors)) messages.set(m, (messages.get(m) ?? 0) + c);

  return {
    from,
    to,
    days: daySummaries,
    totals: {
      players: totalOf("dau"),
      newPlayers: totalOf("new_players"),
      sessions,
      sessionMinutes: sessions > 0 ? round(totalOf("session_seconds") / sessions / 60, 1) : null,
      robux: totalOf("robux"),
      errors: totalOf("errors"),
    },
    retention: { d1: average(daySummaries.map((d) => d.d1)), d7: average(daySummaries.map((d) => d.d7)) },
    funnels: [...funnels].map(([name, steps]) => {
      steps.sort((a, b) => a.index - b.index);
      const first = steps[0]?.count ?? 0;
      return { name, steps: steps.map((s) => ({ ...s, ofFirst: ratio(s.count, first) })) };
    }),
    robuxByProduct: robuxByProduct.sort((a, b) => b.robux - a.robux),
    errorsByVersion: errorsByVersion.sort((a, b) => Number(b.version) - Number(a.version)),
    versions: versionStats(counts),
    topErrors: [...messages].map(([message, count]) => ({ message, count })).sort((a, b) => b.count - a.count).slice(0, 10),
    events: events.sort((a, b) => b.count - a.count),
  };
}

/** Per-version numbers from the kit's sessions_v<n>, session_seconds_v<n> and errors_v<n>. */
export function versionStats(counts: Map<string, number>): VersionStats[] {
  const versions = new Set<number>();
  for (const key of counts.keys()) {
    const m = /^(?:sessions|session_seconds|errors)_v(\d+)$/.exec(key);
    if (m) versions.add(Number(m[1]));
  }
  return [...versions]
    .sort((a, b) => b - a)
    .map((version) => {
      const sessions = counts.get(`sessions_v${version}`) ?? 0;
      const seconds = counts.get(`session_seconds_v${version}`);
      const errors = counts.get(`errors_v${version}`) ?? 0;
      return {
        version,
        sessions,
        sessionMinutes: sessions > 0 && seconds !== undefined ? round(seconds / sessions / 60, 1) : null,
        errors,
        errorsPerSession: sessions > 0 ? round(errors / sessions) : null,
      };
    });
}
