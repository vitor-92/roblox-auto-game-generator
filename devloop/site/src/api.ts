// The PilotBlox API from the browser. The website signs in as a "web" device
// (not one of the 3 computers); its refresh token stays in this browser's
// storage and the short access token only in memory.
export const API = (import.meta.env.VITE_DEVLOOP_API as string | undefined) ?? "https://api.pilotblox.com";

const SESSION_KEY = "pilotblox.session";

export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

type Stored = { deviceId: string; refreshToken: string };
let access: { token: string; until: number } | null = null;

function stored(): Stored | null {
  try {
    const raw = localStorage.getItem(SESSION_KEY);
    return raw ? (JSON.parse(raw) as Stored) : null;
  } catch {
    return null;
  }
}

function keep(tokens: { accessToken: string; refreshToken: string; deviceId: string; expiresIn: number }) {
  access = { token: tokens.accessToken, until: Date.now() + (tokens.expiresIn - 60) * 1000 };
  try {
    localStorage.setItem(SESSION_KEY, JSON.stringify({ deviceId: tokens.deviceId, refreshToken: tokens.refreshToken }));
  } catch {
    // storage blocked: the session lasts until the page closes
  }
}

export function signedIn(): boolean {
  return access !== null || stored() !== null;
}

export function forget() {
  access = null;
  try {
    localStorage.removeItem(SESSION_KEY);
  } catch {
    // nothing stored
  }
}

async function call<T>(method: string, path: string, body?: unknown, token?: string): Promise<T> {
  let res: Response;
  try {
    res = await fetch(API + path, {
      method,
      headers: { ...(body === undefined ? {} : { "content-type": "application/json" }), ...(token ? { authorization: `Bearer ${token}` } : {}) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  } catch {
    throw new ApiError(0, "offline", "network error");
  }
  const text = await res.text();
  const json = (text ? JSON.parse(text) : {}) as Record<string, unknown>;
  if (!res.ok) throw new ApiError(res.status, String(json.error ?? "unknown"), String(json.message ?? res.statusText));
  return json as T;
}

async function token(): Promise<string> {
  if (access && Date.now() < access.until) return access.token;
  const session = stored();
  if (!session) throw new ApiError(401, "invalid_token", "sign in");
  try {
    const tokens = await call<{ accessToken: string; refreshToken: string; deviceId: string; expiresIn: number }>("POST", "/auth/refresh", session);
    keep(tokens);
    return tokens.accessToken;
  } catch (error) {
    if (error instanceof ApiError && error.status === 401) forget();
    throw error;
  }
}

/** A call as the signed-in account. */
export async function authed<T>(method: string, path: string, body?: unknown): Promise<T> {
  return call<T>(method, path, body, await token());
}

export const api = {
  waitlist: (email: string, language: string, source?: Record<string, string>) => call<{ ok: true }>("POST", "/waitlist", { email, language, source }),
  visit: (source: Record<string, string>) => call<{ ok: true }>("POST", "/visit", { source }),
  startSignIn: (email: string) => call<{ ok: true }>("POST", "/auth/start", { email }),
  async verify(email: string, code: string, acceptTerms: boolean, source?: Record<string, string>) {
    keep(await call("POST", "/auth/verify", { email, code, deviceName: browserName(), kind: "web", acceptTerms, source }));
  },
  async signOut() {
    try {
      await authed("POST", "/auth/logout");
    } finally {
      forget();
    }
  },
  me: () => authed<{ email: string; deviceId: string; admin?: boolean; devices: { id: string; name: string; lastSeenAt: string }[] }>("GET", "/me"),
  adminOverview: () =>
    authed<{
      days: number;
      accounts: { total: number; new: number; blocked: number; paying: number };
      totals: { sessions: number; failed: number; costUsd: number; chargedUsd: number; marginUsd: number; unpaidUsd: number };
      perDay: { day: string; sessions: number; failed: number; ideas: number; costUsd: number; chargedUsd: number; marginUsd: number }[];
      guard: { kind: string; n: number }[];
      topAccounts: { account: string; usd: number }[];
      sources?: { source: string; visits: number; waitlist: number; accounts: number; paying: number }[];
      market?: { updated: string | null; days: number | null; stale: boolean };
    }>("GET", "/admin/overview"),
  removeDevice: (id: string) => authed("DELETE", `/devices/${id}`),
  billing: () => authed<{ plan: string; status: string; periodEnd: string | null; enforced?: boolean }>("GET", "/billing"),
  wallet: () => authed<{ enforced: boolean; balanceUsd: number }>("GET", "/wallet"),
  checkout: (plan: string) => authed<{ url: string }>("POST", "/billing/checkout", { plan }),
  cancel: () => authed<{ ok: true }>("POST", "/billing/cancel"),
};

function browserName(): string {
  const ua = navigator.userAgent;
  const browser = /Edg\//.test(ua) ? "Edge" : /Firefox\//.test(ua) ? "Firefox" : /Chrome\//.test(ua) ? "Chrome" : /Safari\//.test(ua) ? "Safari" : "Browser";
  return `${browser} (web)`;
}
