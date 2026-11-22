// Accounts, login codes, devices and tokens.
//
// - Login is passwordless: a 6-digit code goes to the e-mail address; the
//   same flow creates the account the first time.
// - Access tokens are short (15 min), signed with HMAC-SHA256 over AUTH_SECRET,
//   and carry the account and device. Nothing about them is stored.
// - Each device gets a long random refresh token, stored only as a SHA-256
//   hash and rotated on every use; revoking the device ends its access.
import { createHash, createHmac, randomBytes, randomInt, timingSafeEqual } from "node:crypto";
import type { Db } from "./db.js";
import { attribution } from "./sources.js";

export const ACCESS_TTL_SECONDS = 15 * 60;
export const CODE_TTL_SECONDS = 10 * 60;
/** How long the previous refresh token still works after a rotation (a lost answer must not sign the creator out). */
export const REFRESH_GRACE_SECONDS = 5 * 60;
export const MAX_CODE_ATTEMPTS = 5;
export const MAX_CODES_PER_HOUR = 5;
export const MAX_DEVICES = 3;
/** Browsers signed in to the website at once; the oldest is signed out first. */
export const MAX_WEB_SESSIONS = 3;
/** The terms and privacy policy in force (same as LEGAL_VERSION in site/src/legal.ts). */
export const TERMS_VERSION = "2026-11-21";

export class AuthError extends Error {
  constructor(
    readonly code:
      | "invalid_email"
      | "too_many_codes"
      | "invalid_code"
      | "device_limit"
      | "invalid_token"
      | "invalid_device_name"
      | "terms_required"
      | "not_found",
    message: string,
  ) {
    super(message);
  }
}

/** Sends the login code. In development it only logs; never log codes in production. */
export type Mailer = (email: string, code: string) => Promise<void>;

export type Clock = () => Date;

export type Tokens = { accessToken: string; refreshToken: string; deviceId: string; expiresIn: number };
export type Principal = { accountId: string; deviceId: string; kind?: "app" | "web"; /** The device's session number (it goes up when the device signs in again). */ epoch?: number };

const sha256 = (text: string) => createHash("sha256").update(text).digest("hex");
const base64url = (data: Buffer | string) => Buffer.from(data).toString("base64url");

export function normalizeEmail(raw: unknown): string {
  const email = typeof raw === "string" ? raw.trim().toLowerCase() : "";
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new AuthError("invalid_email", "that is not a valid e-mail address");
  return email;
}

export class Auth {
  constructor(
    private readonly db: Db,
    private readonly secret: string,
    private readonly mailer: Mailer,
    private readonly now: Clock = () => new Date(),
  ) {
    if (secret.length < 32) throw new Error("AUTH_SECRET must have at least 32 characters");
  }

  /** Step 1: send a code. Same answer whether or not the account exists. */
  async start(rawEmail: unknown): Promise<void> {
    const email = normalizeEmail(rawEmail);
    const hourAgo = new Date(this.now().getTime() - 3600_000);
    const recent = await this.db.query<{ n: number }>(
      "SELECT count(*)::int AS n FROM login_codes WHERE email = $1 AND created_at > $2",
      [email, hourAgo],
    );
    if ((recent[0]?.n ?? 0) >= MAX_CODES_PER_HOUR) throw new AuthError("too_many_codes", "too many codes requested; wait an hour");
    const code = String(randomInt(0, 1_000_000)).padStart(6, "0");
    const expires = new Date(this.now().getTime() + CODE_TTL_SECONDS * 1000);
    await this.db.query("INSERT INTO login_codes (email, code_hash, created_at, expires_at) VALUES ($1, $2, $3, $4)", [
      email,
      sha256(`${email}:${code}`),
      this.now(),
      expires,
    ]);
    await this.mailer(email, code);
  }

  /** Step 2: the code signs in (creating the account the first time) and registers this device. */
  async verify(
    rawEmail: unknown,
    rawCode: unknown,
    rawDeviceName: unknown,
    rawMachine?: unknown,
    rawKind?: unknown,
    rawAcceptTerms?: unknown,
    rawSource?: unknown,
    rawInstall?: unknown,
  ): Promise<Tokens & { replaced?: boolean }> {
    // The app's own install id (per OS user): with the machine, it tells "this same app again" apart from a clone.
    const install = typeof rawInstall === "string" && /^[0-9a-f]{32,64}$/.test(rawInstall) ? rawInstall : null;
    // Accepting the terms (18+, used credit not refundable...) is required to create an account.
    const acceptTerms = rawAcceptTerms === true;
    // The website signs in as a "web" device: not one of the 3 computers.
    const web = rawKind === "web";
    // A hash of the computer's own id (from the app), for the free plan's limit per computer.
    const machine = typeof rawMachine === "string" && /^[0-9a-f]{64}$/.test(rawMachine) ? rawMachine : null;
    const email = normalizeEmail(rawEmail);
    const code = typeof rawCode === "string" ? rawCode.trim() : "";
    const deviceName = typeof rawDeviceName === "string" ? rawDeviceName.trim().slice(0, 80) : "";
    if (!deviceName) throw new AuthError("invalid_device_name", "name this computer");
    const now = this.now();

    // The code is checked in its own transaction, so a wrong guess is
    // counted even though the request fails (a rollback would undo it).
    const accepted = await this.db.transaction(async (tx) => {
      const rows = await tx.query<{ id: number; code_hash: string; attempts: number }>(
        "SELECT id, code_hash, attempts FROM login_codes WHERE email = $1 AND used_at IS NULL AND expires_at > $2 ORDER BY id DESC LIMIT 1 FOR UPDATE",
        [email, now],
      );
      const pending = rows[0];
      if (!pending || pending.attempts >= MAX_CODE_ATTEMPTS) return false;
      if (!/^\d{6}$/.test(code) || !safeEqual(pending.code_hash, sha256(`${email}:${code}`))) {
        await tx.query("UPDATE login_codes SET attempts = attempts + 1 WHERE id = $1", [pending.id]);
        return false;
      }
      // A new account must accept the terms. Checked only after a right code (so it
      // does not tell who has an account), and the code stays valid for the retry.
      if (!acceptTerms && (await tx.query("SELECT 1 FROM accounts WHERE email = $1", [email])).length === 0) return "terms" as const;
      await tx.query("UPDATE login_codes SET used_at = $2 WHERE id = $1", [pending.id, now]);
      return true;
    });
    if (accepted === "terms") throw new AuthError("terms_required", "accept the terms of use and the privacy policy to create an account");
    if (!accepted) throw new AuthError("invalid_code", "the code is wrong or expired; ask for a new one");

    return this.db.transaction(async (tx) => {
      const created = await tx.query<{ id: string }>("INSERT INTO accounts (email) VALUES ($1) ON CONFLICT (email) DO NOTHING RETURNING id", [email]);
      const account = (await tx.query<{ id: string }>("SELECT id FROM accounts WHERE email = $1", [email]))[0];
      if (created.length) {
        // Where the new account came from (U4): the site's tags, else the waiting list's.
        const given = rawSource === undefined ? null : attribution(rawSource);
        const listed = (await tx.query<{ source: string | null; utm: unknown }>("SELECT source, utm FROM waitlist WHERE email = $1", [email]))[0];
        const origin = given && given.source !== "direct" ? given : listed?.source ? listed : given;
        if (origin) await tx.query("UPDATE accounts SET source = $2, utm = $3 WHERE id = $1", [account.id, origin.source, origin.utm ? JSON.stringify(origin.utm) : null]);
      }
      if (acceptTerms) await tx.query("UPDATE accounts SET terms_version = $2, terms_accepted_at = $3 WHERE id = $1", [account.id, TERMS_VERSION, now]);
      if (web) {
        // Keep the newest web sessions: sign out the oldest beyond the limit.
        await tx.query(
          `UPDATE devices SET revoked_at = $2 WHERE id IN (
             SELECT id FROM devices WHERE account_id = $1 AND kind = 'web' AND revoked_at IS NULL ORDER BY last_seen_at DESC OFFSET $3)`,
          [account.id, now, MAX_WEB_SESSIONS - 1],
        );
      } else {
        // Signing in again with the same app on the same computer keeps its device (same id, history
        // and runs) with a new session; the old session's tokens and bridge stop.
        if (machine && install) {
          const [same] = await tx.query<{ id: string; session_epoch: number }>(
            "SELECT id, session_epoch FROM devices WHERE account_id = $1 AND kind = 'app' AND machine_hash = $2 AND install_hash = $3 AND revoked_at IS NULL ORDER BY last_seen_at DESC LIMIT 1",
            [account.id, machine, sha256(install)],
          );
          if (same) {
            const refreshToken = base64url(randomBytes(32));
            const epoch = same.session_epoch + 1;
            await tx.query(
              "UPDATE devices SET name = $2, refresh_hash = $3, prev_refresh_hash = NULL, refreshed_at = NULL, last_seen_at = $4, session_epoch = $5 WHERE id = $1",
              [same.id, deviceName, sha256(refreshToken), now, epoch],
            );
            return { ...this.tokens({ accountId: account.id, deviceId: same.id, epoch }, refreshToken), replaced: true };
          }
        }
        const active = await tx.query<{ n: number }>(
          "SELECT count(*)::int AS n FROM devices WHERE account_id = $1 AND kind = 'app' AND revoked_at IS NULL",
          [account.id],
        );
        if ((active[0]?.n ?? 0) >= MAX_DEVICES) {
          throw new AuthError("device_limit", `this account already has ${MAX_DEVICES} computers; remove one first`);
        }
      }
      const refreshToken = base64url(randomBytes(32));
      const device = (
        await tx.query<{ id: string }>(
          "INSERT INTO devices (account_id, name, refresh_hash, created_at, last_seen_at, machine_hash, kind, install_hash) VALUES ($1, $2, $3, $4, $4, $5, $6, $7) RETURNING id",
          [account.id, deviceName, sha256(refreshToken), now, web ? null : machine, web ? "web" : "app", web || !install ? null : sha256(install)],
        )
      )[0];
      return this.tokens({ accountId: account.id, deviceId: device.id }, refreshToken);
    });
  }

  /** Swaps a refresh token for new tokens; the old refresh token stops working. */
  async refresh(rawDeviceId: unknown, rawRefreshToken: unknown): Promise<Tokens> {
    const deviceId = typeof rawDeviceId === "string" ? rawDeviceId : "";
    const refreshToken = typeof rawRefreshToken === "string" ? rawRefreshToken : "";
    if (!/^[0-9a-f-]{36}$/.test(deviceId) || !refreshToken) throw new AuthError("invalid_token", "sign in again");
    return this.db.transaction(async (tx) => {
      const rows = await tx.query<{ account_id: string; refresh_hash: string; prev_refresh_hash: string | null; refreshed_at: Date | null; session_epoch: number }>(
        "SELECT account_id, refresh_hash, prev_refresh_hash, refreshed_at, session_epoch FROM devices WHERE id = $1 AND revoked_at IS NULL FOR UPDATE",
        [deviceId],
      );
      const device = rows[0];
      const presented = sha256(refreshToken);
      const current = device ? safeEqual(device.refresh_hash, presented) : false;
      // The token rotated just before, but its answer never reached the app: still good for a few minutes.
      const previous =
        !current &&
        !!device?.prev_refresh_hash &&
        !!device.refreshed_at &&
        this.now().getTime() - new Date(device.refreshed_at).getTime() < REFRESH_GRACE_SECONDS * 1000 &&
        safeEqual(device.prev_refresh_hash, presented);
      if (!device || (!current && !previous)) throw new AuthError("invalid_token", "sign in again");
      // Worth a look in the logs: a lost answer, or a copied token used within the grace.
      if (previous) console.warn(`auth: previous refresh token used for device ${deviceId.slice(0, 8)}`);
      const next = base64url(randomBytes(32));
      // The token that was current becomes the previous one (a used previous token never works twice).
      await tx.query("UPDATE devices SET refresh_hash = $2, prev_refresh_hash = $3, refreshed_at = $4, last_seen_at = $4 WHERE id = $1", [deviceId, sha256(next), device.refresh_hash, this.now()]);
      return this.tokens({ accountId: device.account_id, deviceId, epoch: device.session_epoch }, next);
    });
  }

  /** Checks an access token and that its device is still active. */
  async authenticate(header: string | undefined): Promise<Principal> {
    const token = header?.startsWith("Bearer ") ? header.slice(7) : "";
    const principal = this.readAccessToken(token);
    const rows = await this.db.query<{ kind: "app" | "web"; session_epoch: number }>("SELECT kind, session_epoch FROM devices WHERE id = $1 AND account_id = $2 AND revoked_at IS NULL", [
      principal.deviceId,
      principal.accountId,
    ]);
    // An access token of a session the device replaced by signing in again no longer works.
    if (rows.length === 0 || (principal.epoch ?? 0) !== rows[0].session_epoch) throw new AuthError("invalid_token", "sign in again");
    return { ...principal, kind: rows[0].kind };
  }

  async me(principal: Principal) {
    const account = (await this.db.query<{ email: string; terms_version: string | null }>("SELECT email, terms_version FROM accounts WHERE id = $1", [principal.accountId]))[0];
    const devices = await this.db.query<{ id: string; name: string; created_at: Date; last_seen_at: Date; kind: string }>(
      "SELECT id, name, created_at, last_seen_at, kind FROM devices WHERE account_id = $1 AND revoked_at IS NULL ORDER BY created_at",
      [principal.accountId],
    );
    return {
      email: account?.email ?? "",
      // The terms this account accepted, and the ones in force (ask again when they differ).
      termsVersion: account?.terms_version ?? null,
      termsCurrent: TERMS_VERSION,
      deviceId: principal.deviceId,
      // The computers (the app lists these); browsers signed in to the website apart.
      devices: devices.filter((d) => d.kind === "app").map((d) => ({ id: d.id, name: d.name, createdAt: new Date(d.created_at).toISOString(), lastSeenAt: new Date(d.last_seen_at).toISOString() })),
      webSessions: devices.filter((d) => d.kind === "web").map((d) => ({ id: d.id, name: d.name, createdAt: new Date(d.created_at).toISOString(), lastSeenAt: new Date(d.last_seen_at).toISOString() })),
    };
  }

  /** Signs a device out (this one or another of the same account). */
  async revoke(principal: Principal, deviceId: string): Promise<void> {
    const rows = await this.db.query(
      "UPDATE devices SET revoked_at = $3 WHERE id = $1 AND account_id = $2 AND revoked_at IS NULL RETURNING id",
      [deviceId, principal.accountId, this.now()],
    );
    if (rows.length === 0) throw new AuthError("not_found", "no such computer on this account");
  }

  private tokens(principal: Principal, refreshToken: string): Tokens {
    return { accessToken: this.signAccessToken(principal), refreshToken, deviceId: principal.deviceId, expiresIn: ACCESS_TTL_SECONDS };
  }

  signAccessToken(principal: Principal): string {
    const payload = base64url(
      JSON.stringify({ a: principal.accountId, d: principal.deviceId, e: Math.floor(this.now().getTime() / 1000) + ACCESS_TTL_SECONDS, ...(principal.epoch ? { s: principal.epoch } : {}) }),
    );
    return `${payload}.${this.sign(payload)}`;
  }

  readAccessToken(token: string): Principal {
    const [payload, signature, extra] = token.split(".");
    if (!payload || !signature || extra !== undefined || !safeEqual(signature, this.sign(payload))) throw new AuthError("invalid_token", "sign in again");
    let body: { a?: unknown; d?: unknown; e?: unknown; s?: unknown };
    try {
      body = JSON.parse(Buffer.from(payload, "base64url").toString("utf8"));
    } catch {
      throw new AuthError("invalid_token", "sign in again");
    }
    if (typeof body.a !== "string" || typeof body.d !== "string" || typeof body.e !== "number") throw new AuthError("invalid_token", "sign in again");
    if (body.e * 1000 <= this.now().getTime()) throw new AuthError("invalid_token", "session expired");
    return { accountId: body.a, deviceId: body.d, epoch: typeof body.s === "number" ? body.s : 0 };
  }

  private sign(payload: string): string {
    return createHmac("sha256", this.secret).update(payload).digest("base64url");
  }
}

function safeEqual(a: string, b: string): boolean {
  const x = Buffer.from(a);
  const y = Buffer.from(b);
  return x.length === y.length && timingSafeEqual(x, y);
}
