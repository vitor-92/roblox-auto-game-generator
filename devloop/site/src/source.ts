// Where this visitor came from (U4): the `?ref=` and `utm_*` tags of the link,
// or the site that linked here. The first origin seen is kept in this browser
// for 30 days and sent with the waiting list and the sign-up; a visit is
// counted once per browser session. No cookie, nothing about the person.
import { api } from "./api";

export const TAGS = ["ref", "utm_source", "utm_medium", "utm_campaign", "utm_content", "utm_term"] as const;
export type Source = Partial<Record<(typeof TAGS)[number] | "referrer", string>>;

const KEY = "pilotblox.source";
const VISITED = "pilotblox.visited";
export const KEEP_DAYS = 30;

/** The tags in a link and the host of the page that linked here (not our own). */
export function readSource(search: string, referrer: string, ownHost: string): Source | null {
  const params = new URLSearchParams(search);
  const found: Source = {};
  for (const tag of TAGS) {
    const value = params.get(tag)?.trim();
    if (value) found[tag] = value.slice(0, 64);
  }
  if (!Object.keys(found).length && referrer) {
    try {
      const host = new URL(referrer).hostname;
      if (host && host !== ownHost) found.referrer = host;
    } catch {
      // not a link: no origin
    }
  }
  return Object.keys(found).length ? found : null;
}

/** The first origin seen, unless it is older than 30 days; a new one with tags replaces an expired one. */
export function pickSource(stored: { source: Source; at: number } | null, seen: Source | null, now: number): { source: Source; at: number } | null {
  const fresh = stored && now - stored.at < KEEP_DAYS * 86_400_000 ? stored : null;
  if (fresh) return fresh;
  return seen ? { source: seen, at: now } : null;
}

function stored(): { source: Source; at: number } | null {
  try {
    return JSON.parse(localStorage.getItem(KEY) ?? "null") as { source: Source; at: number } | null;
  } catch {
    return null;
  }
}

/** The origin to send with a sign-up: the one kept in this browser, if any. */
export function currentSource(): Source | undefined {
  return pickSource(stored(), null, Date.now())?.source;
}

/** On page load: keep the origin and count the visit once per browser session. */
export function rememberVisit(): void {
  const seen = readSource(window.location.search, document.referrer, window.location.hostname);
  const kept = pickSource(stored(), seen, Date.now());
  try {
    if (kept) localStorage.setItem(KEY, JSON.stringify(kept));
    if (sessionStorage.getItem(VISITED)) return;
    sessionStorage.setItem(VISITED, "1");
  } catch {
    // storage off: count the visit anyway, once per load
  }
  // The visit counts for this link's origin (or the kept one), even when it is not the first.
  // A local copy of the site (vite dev) does not count, so tests never reach the real numbers.
  if (import.meta.env.DEV) return;
  api.visit(seen ?? kept?.source ?? {}).catch(() => undefined);
}
