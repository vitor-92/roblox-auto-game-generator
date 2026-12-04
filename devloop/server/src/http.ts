// HTTP routes. Bodies are JSON, at most 16 KB; errors are {error: code,
// message}. Nothing here echoes secrets back (codes and tokens are only
// ever returned to the device that asked for them).
import type { IncomingMessage, RequestListener, ServerResponse } from "node:http";
import { Auth, AuthError } from "./auth.js";
import type { BridgeRegistry } from "./bridges.js";
import { SessionError, type SessionManager } from "./manager.js";
import { ScheduleStore, validateSchedule } from "./schedules.js";
import type { Autonomy } from "./autonomy.js";
import { TelemetryError, type Telemetry, RateLimiter } from "./telemetry.js";
import { installTelemetry } from "./kit.js";
import { deleteAccount, exportAccount } from "./lifecycle.js";
import { PlanError, type Entitlements } from "./plans.js";
import type { Wallet } from "./wallet.js";
import type { Licenses } from "./license.js";
import { isReleaseToken, RELEASE_FILE, Updates, validateRelease } from "./updates.js";
import { AdminError, type Admin } from "./admin.js";
import { TopUpError, type TopUps } from "./topups.js";
import { BillingError, verifySignature, type Billing, type Checkout, type Plan } from "./billing.js";

export type BillingDeps = {
  billing: Billing;
  webhookSecret?: string;
  checkout: Checkout | null;
  prices: Record<string, Exclude<Plan, "free">>;
  cancel?: ((subscriptionId: string) => Promise<void>) | null;
  /** Moves the subscription to a bigger plan now (prorated). */
  changePlan?: ((subscriptionId: string, priceId: string) => Promise<void>) | null;
};
import type { Notifier } from "./alerts.js";
import type { Db } from "./db.js";
import { databaseUp } from "./db.js";
import { health, healthStatus } from "./health.js";
import { brief } from "./retention.js";
import { attribution, countVisit } from "./sources.js";

/** Plans from smallest to biggest: an upgrade goes right. */
const PLAN_ORDER = ["free", "creator", "pro", "studio"];

const MAX_BODY = 16 * 1024;

class HttpError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

const AUTH_STATUS: Record<AuthError["code"], number> = {
  invalid_email: 400,
  invalid_device_name: 400,
  terms_required: 400,
  invalid_code: 401,
  invalid_token: 401,
  too_many_codes: 429,
  device_limit: 409,
  not_found: 404,
};

/** Routes a website session may not use: the agent, its schedules and tools run from the app. */
const WEB_FORBIDDEN = new Set(["POST /sessions", "POST /ideas", "POST /images", "POST /autonomy", "POST /schedules"]);

/**
 * The client's address. Railway's proxy appends the real one to
 * X-Forwarded-For, so the last entry is trusted, not the first (which the
 * client can write).
 */
export function clientIp(req: IncomingMessage): string {
  const forwarded = String(req.headers["x-forwarded-for"] ?? "")
    .split(",")
    .map((part) => part.trim())
    .filter(Boolean);
  return forwarded.at(-1) ?? req.socket.remoteAddress ?? "";
}

function send(res: ServerResponse, status: number, body: unknown) {
  res.writeHead(status, { "content-type": "application/json", "cache-control": "no-store" });
  res.end(JSON.stringify(body));
}

/** The body as received (webhook signatures are computed over these exact bytes). */
async function readRaw(req: IncomingMessage, limit = MAX_BODY): Promise<string> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req) {
    size += (chunk as Buffer).length;
    if (size > limit) throw new HttpError(413, "too_large", "request body too large");
    chunks.push(chunk as Buffer);
  }
  return Buffer.concat(chunks).toString("utf8");
}

/** A binary body (an installer upload), up to `limit` bytes. */
async function readBytes(req: IncomingMessage, limit: number): Promise<Buffer> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req) {
    size += (chunk as Buffer).length;
    if (size > limit) throw new HttpError(413, "too_large", "request body too large");
    chunks.push(chunk as Buffer);
  }
  return Buffer.concat(chunks);
}

/** Installers are about 85 MB since FFmpeg ships for the clips; this leaves room. */
const MAX_INSTALLER = 200 * 1024 * 1024;

async function readJson(req: IncomingMessage, limit = MAX_BODY): Promise<Record<string, unknown>> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req) {
    size += (chunk as Buffer).length;
    if (size > limit) throw new HttpError(413, "too_large", "request body too large");
    chunks.push(chunk as Buffer);
  }
  if (size === 0) return {};
  try {
    const value: unknown = JSON.parse(Buffer.concat(chunks).toString("utf8"));
    if (value && typeof value === "object" && !Array.isArray(value)) return value as Record<string, unknown>;
  } catch {
    // fall through
  }
  throw new HttpError(400, "bad_json", "the body must be a JSON object");
}

export type AppDeps = { /** Lets the release script upload installers and add releases (DEVLOOP_RELEASE_TOKEN). */ releaseToken?: string; version: string; db: Db | null; auth: Auth | null; bridges?: BridgeRegistry; manager?: SessionManager; autonomy?: Autonomy; telemetry?: Telemetry; notifier?: Notifier; billing?: BillingDeps; entitlements?: Entitlements; wallet?: Wallet; topUps?: TopUps; licenses?: Licenses; siteOrigins?: string[]; admin?: Admin };

const SESSION_STATUS: Record<SessionError["code"], number> = {
  app_not_connected: 409,
  busy: 409,
  spend_cap: 402,
  not_found: 404,
  invalid_task: 400,
  not_configured: 503,
  account_review: 403,
  blocked: 422,
  daily_limit: 402,
  monthly_limit: 402,
  no_credits: 402,
  billing_blocked: 403,
  too_many_sessions: 409,
  invalid_limits: 400,
  too_many_schedules: 409,
  invalid_schedule: 400,
  review_limit: 409,
  not_roblox_project: 422,
  invalid_image: 400,
  image_refused: 422,
  claude_limit: 429,
  claude_missing: 409,
  claude_signed_out: 409,
  codex_limit: 429,
  codex_missing: 409,
  codex_signed_out: 409,
  own_timeout: 504,
  own_failed: 502,
};

export function app({ releaseToken, version, db, auth, bridges, manager, autonomy, telemetry, notifier, billing, entitlements, wallet, topUps, licenses, siteOrigins = [], admin }: AppDeps): RequestListener {
  const waitlistLimiter = new RateLimiter(5);
  const visitLimiter = new RateLimiter(20);
  const codeLimiter = new RateLimiter(10);
  const ideaLimiter = new RateLimiter(6);
  const imageLimiter = new RateLimiter(10);
  return (req, res) => {
    // The website calls the API from its own origin (bearer token, no cookies).
    const origin = typeof req.headers.origin === "string" ? req.headers.origin : "";
    if (origin && siteOrigins.includes(origin)) {
      res.setHeader("access-control-allow-origin", origin);
      res.setHeader("vary", "origin");
      res.setHeader("access-control-allow-headers", "authorization, content-type");
      res.setHeader("access-control-allow-methods", "GET, POST, DELETE");
      res.setHeader("access-control-max-age", "600");
    }
    if (req.method === "OPTIONS") {
      res.writeHead(origin && siteOrigins.includes(origin) ? 204 : 403);
      res.end();
      return;
    }
    void handle(req, res).catch((error: unknown) => {
      if (error instanceof AuthError) return send(res, AUTH_STATUS[error.code], { error: error.code, message: error.message });
      if (error instanceof SessionError) return send(res, SESSION_STATUS[error.code] ?? 500, { error: error.code, message: error.message });
      if (error instanceof HttpError) return send(res, error.status, { error: error.code, message: error.message });
      if (error instanceof TelemetryError) return send(res, error.status, { error: error.code, message: error.message });
      if (error instanceof BillingError) return send(res, error.status, { error: error.code, message: error.message });
      if (error instanceof TopUpError) return send(res, error.status, { error: error.code, message: error.message });
      if (error instanceof AdminError) return send(res, error.status, { error: error.code, message: error.message });
      if (error instanceof PlanError) return send(res, 402, { error: error.code, feature: error.feature, needed: error.needed, message: error.message });
      console.error("request failed", req.method, req.url, brief(error));
      send(res, 500, { error: "internal", message: "something went wrong" });
    });
  };

  async function handle(req: IncomingMessage, res: ServerResponse) {
    const url = new URL(req.url ?? "/", "http://localhost");
    const route = `${req.method} ${url.pathname}`;

    if (route === "GET /health") {
      const body = health(version, db ? ((await databaseUp(db)) ? "ok" : "down") : "not_configured");
      return send(res, healthStatus(body), body);
    }

    // Paddle's webhooks: verified by signature, not by an account session.
    if (route === "POST /billing/webhook") {
      if (!billing?.webhookSecret) throw new BillingError(503, "not_configured", "billing is not configured on this server");
      const raw = await readRaw(req, 256 * 1024);
      if (!verifySignature(raw, String(req.headers["paddle-signature"] ?? ""), billing.webhookSecret)) throw new BillingError(401, "bad_signature", "the webhook signature does not match");
      let event: unknown;
      try {
        event = JSON.parse(raw);
      } catch {
        throw new BillingError(400, "bad_event", "the webhook body is not JSON");
      }
      return send(res, 200, { result: await billing.billing.handle(event as Parameters<Billing["handle"]>[0]) });
    }

    // Game servers send telemetry with their game's token, not an account session.
    // The app's updater (F5.4): public; the package's signature is what the app trusts.
    const update = /^\/updates\/(windows|linux|darwin)\/([a-z0-9_]+)\/(\d+\.\d+\.\d+)$/.exec(url.pathname);
    if (update && req.method === "GET") {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      const latest = await new Updates(db).latest(update[1], update[2], update[3]);
      if (!latest) {
        res.writeHead(204, { "cache-control": "no-store" });
        res.end();
        return;
      }
      return send(res, 200, latest);
    }

    // Installers, served from the database: the updater's packages and the site's download.
    const download = /^\/downloads\/([A-Za-z0-9_.-]+)$/.exec(url.pathname);
    if (download && (req.method === "GET" || req.method === "HEAD")) {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      const file = await new Updates(db).file(download[1]);
      if (!file) throw new HttpError(404, "not_found", "no such file");
      res.writeHead(200, {
        "content-type": "application/octet-stream",
        "content-length": String(file.content.length),
        "content-disposition": `attachment; filename="${download[1]}"`,
        "cache-control": "public, max-age=31536000, immutable",
        etag: `"${file.sha256}"`,
      });
      res.end(req.method === "HEAD" ? undefined : file.content);
      return;
    }
    if (route === "GET /downloads/latest/windows") {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      const link = await new Updates(db).newestUrl("windows", "x86_64");
      if (!link) throw new HttpError(404, "not_found", "no release yet");
      res.writeHead(302, { location: link, "cache-control": "no-store" });
      res.end();
      return;
    }

    // The release script: upload the installer, then add the release to the feed.
    const upload = /^\/releases\/files\/([A-Za-z0-9_.-]+)$/.exec(url.pathname);
    if ((upload && req.method === "PUT") || route === "POST /releases") {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      if (!isReleaseToken(req.headers.authorization, releaseToken)) throw new HttpError(401, "invalid_token", "the release token is missing or wrong");
      const updates = new Updates(db);
      if (upload) {
        if (!RELEASE_FILE.test(upload[1])) throw new HttpError(400, "bad_name", "not an installer name");
        const content = await readBytes(req, MAX_INSTALLER);
        if (content.length < 1024 || content.subarray(0, 2).toString("latin1") !== "MZ") throw new HttpError(400, "bad_file", "not a Windows installer");
        return send(res, 200, await updates.addFile(upload[1], content));
      }
      const body = await readJson(req, 64 * 1024);
      const file = typeof body.file === "string" && RELEASE_FILE.test(body.file) ? body.file : null;
      if (!file || !(await updates.hasFile(file))) throw new HttpError(400, "bad_file", "upload the installer first");
      const forwarded = String(req.headers["x-forwarded-proto"] ?? "").split(",")[0] || "http";
      const base = process.env.DEVLOOP_PUBLIC_URL ? process.env.DEVLOOP_PUBLIC_URL.replace(/\/$/, "") : `${forwarded}://${req.headers.host}`;
      const release = validateRelease({
        version: typeof body.version === "string" ? body.version : undefined,
        target: typeof body.target === "string" ? body.target : undefined,
        arch: typeof body.arch === "string" ? body.arch : undefined,
        url: `${base}/downloads/${file}`,
        signature: typeof body.signature === "string" ? body.signature : undefined,
        notes: typeof body.notes === "string" ? body.notes : "",
        mandatory: body.mandatory === true,
      });
      if (typeof release === "string") throw new HttpError(400, "bad_release", release);
      await updates.add(release);
      return send(res, 200, release);
    }

    // The public key the app checks license tokens with (the app has it built in; this is for builds and checks).
    if (route === "GET /license/key") {
      if (!licenses) throw new HttpError(503, "not_configured", "licenses are not configured on this server");
      return send(res, 200, { algorithm: "ed25519", publicKey: licenses.publicKey });
    }

    // The waiting list (V2): public, a few sign-ups a minute per address.
    if (route === "POST /waitlist") {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      if (!waitlistLimiter.allow(clientIp(req))) throw new HttpError(429, "rate_limited", "too many sign-ups; try again in a minute");
      const body = await readJson(req, 2048);
      const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
      if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new HttpError(400, "invalid_email", "enter a valid e-mail");
      const language = typeof body.language === "string" && ["en", "es", "pt", "zh"].includes(body.language) ? body.language : "en";
      const origin = attribution(body.source);
      await db.query("INSERT INTO waitlist (email, language, source, utm) VALUES ($1, $2, $3, $4) ON CONFLICT (email) DO NOTHING", [email, language, origin.source, origin.utm ? JSON.stringify(origin.utm) : null]);
      return send(res, 202, { ok: true });
    }

    // A landing visit (U4), counted per day and origin: once per browser session, nothing about the visitor.
    if (route === "POST /visit") {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      if (!visitLimiter.allow(clientIp(req))) throw new HttpError(429, "rate_limited", "too many visits; try again in a minute");
      const body = await readJson(req, 2048);
      await countVisit(db, attribution(body.source).source);
      return send(res, 202, { ok: true });
    }

    if (route === "POST /ingest") {
      if (!telemetry) throw new HttpError(503, "not_configured", "telemetry is not configured on this server");
      return send(res, 202, await telemetry.ingest(req.headers.authorization, await readJson(req, 64 * 1024)));
    }

    if (!auth) throw new HttpError(503, "not_configured", "accounts are not configured on this server");

    if (route === "POST /auth/start") {
      // Codes per address are limited in Auth; this limits one client sending codes to many addresses.
      if (!codeLimiter.allow(clientIp(req))) throw new HttpError(429, "rate_limited", "too many sign-in codes; try again in a minute");
      const body = await readJson(req);
      await auth.start(body.email);
      return send(res, 202, { ok: true });
    }
    if (route === "POST /auth/verify") {
      const body = await readJson(req);
      const { replaced, ...tokens } = await auth.verify(body.email, body.code, body.deviceName, body.machine, body.kind, body.acceptTerms, body.source, body.install);
      // The same app signed in again: its older session's bridge (if still up) gives way.
      if (replaced) bridges?.disconnect(tokens.deviceId, "signed in again");
      return send(res, 200, tokens);
    }
    if (route === "POST /auth/refresh") {
      const body = await readJson(req);
      return send(res, 200, await auth.refresh(body.deviceId, body.refreshToken));
    }

    const principal = await auth.authenticate(req.headers.authorization);
    // The website's sessions manage the account; the agent and its tools belong to the app (F5.11).
    if (principal.kind === "web" && WEB_FORBIDDEN.has(route)) throw new HttpError(403, "app_only", "use the PilotBlox app for this");
    if (route === "GET /me") return send(res, 200, { ...(await auth.me(principal)), admin: admin ? await admin.isAdmin(principal.accountId) : false });
    // The operator's page (F6.1): totals only, for the e-mails in DEVLOOP_ADMIN_EMAILS.
    if (route === "GET /admin/overview") {
      if (!admin) throw new AdminError("this page is for PilotBlox's operators");
      await admin.require(principal.accountId);
      const days = Number(url.searchParams.get("days") ?? 14);
      return send(res, 200, await admin.overview(Number.isInteger(days) && days >= 1 && days <= 90 ? days : 14));
    }
    // LGPD: everything PilotBlox keeps about the account, and deleting it all.
    if (route === "GET /account/export") {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      return send(res, 200, await exportAccount(db, principal.accountId));
    }
    if (route === "POST /account/delete") {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      const body = await readJson(req);
      const me = await auth.me(principal);
      if (typeof body.confirmEmail !== "string" || body.confirmEmail.trim().toLowerCase() !== me.email.toLowerCase()) {
        throw new HttpError(400, "confirm_email", "type the account's e-mail to confirm");
      }
      const devices = await db.query<{ id: string }>("SELECT id FROM devices WHERE account_id = $1", [principal.accountId]);
      await deleteAccount(db, principal.accountId);
      for (const device of devices) bridges?.disconnect(device.id, "account deleted");
      return send(res, 200, { deleted: true });
    }
    if (route === "POST /auth/logout") {
      await auth.revoke(principal, principal.deviceId);
      bridges?.disconnect(principal.deviceId, "signed out");
      return send(res, 200, { ok: true });
    }
    const device = /^\/devices\/([0-9a-f-]{36})$/.exec(url.pathname);
    if (req.method === "DELETE" && device) {
      await auth.revoke(principal, device[1]);
      bridges?.disconnect(device[1], "removed from the account");
      return send(res, 200, { ok: true });
    }
    if (url.pathname === "/schedules" || url.pathname.startsWith("/schedules/")) {
      if (!db) throw new HttpError(503, "not_configured", "the database is not configured");
      const schedules = new ScheduleStore(db);
      if (route === "GET /schedules") return send(res, 200, { schedules: await schedules.list(principal.accountId) });
      if (route === "POST /schedules") {
        await entitlements?.require(principal.accountId, "schedules");
        const input = validateSchedule(await readJson(req));
        if (typeof input === "string") throw new SessionError("invalid_schedule", input);
        return send(res, 201, { id: await schedules.save(principal, input) });
      }
      const one = /^\/schedules\/([0-9a-f-]{36})$/.exec(url.pathname);
      if (one && req.method === "DELETE") {
        if (!(await schedules.remove(principal, one[1]))) throw new HttpError(404, "not_found", "no such schedule");
        return send(res, 200, { ok: true });
      }
    }
    if (route === "POST /billing/cancel") {
      if (!billing?.cancel || !db) throw new BillingError(503, "not_configured", "billing is not configured on this server");
      const [sub] = await db.query<{ paddle_subscription_id: string; status: string }>("SELECT paddle_subscription_id, status FROM subscriptions WHERE account_id = $1", [principal.accountId]);
      if (!sub || sub.status === "canceled") throw new HttpError(404, "not_found", "this account has no subscription to cancel");
      // At the end of the paid period; Paddle's webhook then turns the plan off.
      await billing.cancel(sub.paddle_subscription_id);
      // Pending until then (the webhook confirms it): no upgrades on a subscription that is ending.
      await db.query("UPDATE subscriptions SET cancel_scheduled = true WHERE account_id = $1", [principal.accountId]);
      return send(res, 202, { ok: true });
    }
    // A bigger plan on the same subscription (downgrades and cancelling are on the account page).
    if (route === "POST /billing/upgrade") {
      if (!billing?.changePlan || !db) throw new BillingError(503, "not_configured", "billing is not configured on this server");
      const body = await readJson(req);
      const matching = Object.entries(billing.prices).filter(([, plan]) => plan === body.plan);
      if (matching.length === 0) throw new BillingError(400, "invalid_plan", "choose creator, pro or studio");
      // One price per plan: with several (monthly and yearly) the upgrade could switch the billing interval.
      if (matching.length > 1) throw new BillingError(503, "not_configured", "more than one price is set for this plan; upgrades need exactly one");
      const priceId = matching[0][0];
      const [sub] = await db.query<{ paddle_subscription_id: string; status: string; plan: string; cancel_scheduled: boolean }>(
        "SELECT paddle_subscription_id, status, plan, cancel_scheduled FROM subscriptions WHERE account_id = $1",
        [principal.accountId],
      );
      if (sub?.status === "past_due") throw new BillingError(409, "payment_overdue", "the last payment failed; update the payment method first");
      if (!sub || (sub.status !== "active" && sub.status !== "trialing")) throw new BillingError(409, "invalid_plan", "this account has no active subscription; subscribe first");
      if (sub.cancel_scheduled) throw new BillingError(409, "cancel_pending", "this subscription ends at the end of the period; it cannot be upgraded");
      if (PLAN_ORDER.indexOf(String(body.plan)) <= PLAN_ORDER.indexOf(sub.plan)) throw new BillingError(409, "invalid_plan", "that plan is not bigger than the current one");
      await billing.changePlan(sub.paddle_subscription_id, priceId);
      return send(res, 202, { ok: true });
    }
    if (route === "GET /billing" || route === "POST /billing/checkout") {
      if (!billing) throw new BillingError(503, "not_configured", "billing is not configured on this server");
      if (route === "GET /billing") return send(res, 200, { ...(await billing.billing.access(principal.accountId)), ...(entitlements ? await entitlements.features(principal.accountId) : {}) });
      const body = await readJson(req);
      const current = await billing.billing.access(principal.accountId);
      if (current.status === "active" || current.status === "past_due") throw new BillingError(409, "invalid_plan", "this account already has a subscription; cancel it first");
      const priceId = Object.entries(billing.prices).find(([, plan]) => plan === body.plan)?.[0];
      if (!priceId) throw new BillingError(400, "invalid_plan", "choose creator, pro or studio");
      if (!billing.checkout) throw new BillingError(503, "not_configured", "checkout is not configured on this server");
      const me = await auth.me(principal);
      return send(res, 200, await billing.checkout({ accountId: principal.accountId, email: me.email, priceId }));
    }
    if (route === "GET /notifications" || route === "POST /notifications/read") {
      if (!notifier) throw new HttpError(503, "not_configured", "notices are not configured on this server");
      if (route === "POST /notifications/read") await notifier.markRead(principal.accountId);
      return send(res, 200, await notifier.list(principal.accountId));
    }
    if (url.pathname === "/telemetry" || url.pathname.startsWith("/telemetry/")) {
      if (!telemetry) throw new HttpError(503, "not_configured", "telemetry is not configured on this server");
      if (route === "GET /telemetry") return send(res, 200, { games: await telemetry.list(principal) });
      if (route === "POST /telemetry") {
        const body = await readJson(req);
        await entitlements?.requireGameSlot(principal.accountId, String(body.projectId ?? ""));
        return send(res, 201, await telemetry.createToken(principal, body));
      }
      const one = /^\/telemetry\/([0-9a-f-]{36})(\/days|\/summary)?$/.exec(url.pathname);
      if (one && req.method === "DELETE" && !one[2]) {
        await telemetry.revoke(principal, one[1]);
        return send(res, 200, { ok: true });
      }
      const install = /^\/telemetry\/([0-9a-f-]{36})\/install$/.exec(url.pathname);
      if (install && req.method === "POST") {
        if (principal.kind === "web") throw new HttpError(403, "app_only", "use the PilotBlox app for this");
        await entitlements?.require(principal.accountId, "telemetry");
        const bridge = bridges?.device(principal.deviceId)?.bridge;
        if (!bridge) throw new HttpError(409, "app_not_connected", "this computer is not connected to PilotBlox");
        const game = (await telemetry.list(principal)).find((g) => g.id === install[1] && !g.revoked);
        if (!game) throw new HttpError(404, "not_found", "no such telemetry token");
        const forwarded = String(req.headers["x-forwarded-proto"] ?? "").split(",")[0] || "http";
        const ingestUrl = process.env.DEVLOOP_PUBLIC_URL ? `${process.env.DEVLOOP_PUBLIC_URL.replace(/\/$/, "")}/ingest` : `${forwarded}://${req.headers.host}/ingest`;
        const result = await installTelemetry(bridge, game.projectId, ingestUrl);
        if (!result.ok) throw new HttpError(422, result.code, result.message);
        return send(res, 200, result);
      }
      if (one && req.method === "GET" && one[2]) {
        // Dashboards close with the subscription (the data waits 90 days).
        await entitlements?.require(principal.accountId, "telemetry");
        const to = url.searchParams.get("to") ?? new Date().toISOString().slice(0, 10);
        const from = url.searchParams.get("from") ?? new Date(Date.now() - 29 * 86_400_000).toISOString().slice(0, 10);
        if (!/^\d{4}-\d{2}-\d{2}$/.test(from) || !/^\d{4}-\d{2}-\d{2}$/.test(to)) throw new HttpError(400, "bad_range", "from and to must be YYYY-MM-DD");
        if (one[2] === "/summary") return send(res, 200, await telemetry.summary(principal, one[1], from, to));
        return send(res, 200, { days: await telemetry.days(principal, one[1], from, to) });
      }
    }
    if (url.pathname === "/autonomy" || url.pathname.startsWith("/autonomy/")) {
      if (!autonomy) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      if (route === "GET /autonomy") return send(res, 200, { runs: await autonomy.list(principal) });
      if (route === "POST /autonomy") {
        await entitlements?.require(principal.accountId, "autonomy");
        return send(res, 201, { id: await autonomy.start(principal, await readJson(req)) });
      }
      const stop = /^\/autonomy\/([0-9a-f-]{36})\/stop$/.exec(url.pathname);
      if (stop && req.method === "POST") {
        await autonomy.stop(principal, stop[1]);
        return send(res, 202, { ok: true });
      }
    }
    if (route === "POST /license") {
      if (!licenses) throw new HttpError(503, "not_configured", "licenses are not configured on this server");
      return send(res, 200, await licenses.issue(principal));
    }
    if (route === "GET /wallet") {
      if (!wallet) throw new HttpError(503, "not_configured", "the wallet is not configured on this server");
      return send(res, 200, { ...(await wallet.summary(principal.accountId)), topUps: topUps ? await topUps.summary(principal.accountId) : null });
    }
    if (route === "POST /wallet/topup" || route === "POST /wallet/auto" || route === "POST /wallet/refund") {
      if (!topUps) throw new TopUpError(503, "not_configured", "top-ups are not configured on this server");
      const body = await readJson(req);
      if (route === "POST /wallet/topup") return send(res, 201, await topUps.start(principal.accountId, body.amountUsd, body.acceptUsedCredit));
      if (route === "POST /wallet/refund") return send(res, 200, await topUps.refundUnused(principal.accountId, body.topupId));
      return send(res, 200, await topUps.setAuto(principal.accountId, body));
    }
    if (route === "GET /usage" || route === "POST /limits") {
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      if (route === "GET /usage") return send(res, 200, await manager.usageSummary(principal));
      return send(res, 200, await manager.setLimits(principal, await readJson(req)));
    }
    if (route === "POST /images") {
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      if (!imageLimiter.allow(principal.accountId)) throw new HttpError(429, "rate_limited", "too many images at once; try again in a minute");
      return send(res, 201, await manager.newImage(principal, await readJson(req)));
    }
    const ideaReview = req.method === "POST" ? /^\/ideas\/([0-9a-f-]{36})\/review$/.exec(url.pathname) : null;
    if ((route === "POST /ideas" || ideaReview) && !ideaLimiter.allow(principal.accountId)) throw new HttpError(429, "rate_limited", "too many ideas at once; try again in a minute");
    if (ideaReview) {
      if (principal.kind === "web") throw new HttpError(403, "app_only", "use the PilotBlox app for this");
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      const body = await readJson(req);
      if (body.live === true) return send(res, 202, await manager.startIdeaJob(principal, { kind: "review", id: ideaReview[1], focus: body.focus, language: body.language, change: body.change, own: body.own, audience: body.audience }));
      return send(res, 201, await manager.reviseIdea(principal, ideaReview[1], body.focus, body.language, undefined, body.change));
    }
    // An idea being written: its stage and the fields so far (the app asks about once a second).
    const ideaJob = req.method === "GET" ? /^\/ideas\/jobs\/([0-9a-f-]{36})$/.exec(url.pathname) : null;
    if (ideaJob) {
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      return send(res, 200, await manager.ideaJob(principal, ideaJob[1]));
    }
    // One model call of an idea on the creator's own Claude plan, answered by the app (the JSON Claude Code wrote).
    const ideaStep = req.method === "POST" ? /^\/ideas\/jobs\/([0-9a-f-]{36})\/steps\/([0-9a-f-]{36})$/.exec(url.pathname) : null;
    if (ideaStep) {
      if (principal.kind === "web") throw new HttpError(403, "app_only", "use the PilotBlox app for this");
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      return send(res, 200, await manager.answerIdeaStep(principal, ideaStep[1], ideaStep[2], await readJson(req, 256 * 1024)));
    }
    // A card for the improvement board, rewritten by the model; followed like an idea (GET /ideas/jobs/:id).
    if (route === "POST /cards/polish") {
      if (principal.kind === "web") throw new HttpError(403, "app_only", "use the PilotBlox app for this");
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      if (!ideaLimiter.allow(principal.accountId)) throw new HttpError(429, "rate_limited", "too many requests at once; try again in a minute");
      return send(res, 202, await manager.startPolishJob(principal, await readJson(req)));
    }
    if (route === "POST /ideas" || route === "GET /ideas") {
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      if (route === "GET /ideas") return send(res, 200, { ideas: await manager.ideas(principal) });
      const body = await readJson(req);
      // `live`: answer at once with a job the app follows; otherwise wait for the scored idea (older apps).
      if (body.live === true) return send(res, 202, await manager.startIdeaJob(principal, { kind: "new", theme: body.theme, language: body.language, own: body.own, audience: body.audience }));
      return send(res, 201, await manager.newIdea(principal, body.theme, body.language));
    }
    if (url.pathname === "/sessions" || url.pathname.startsWith("/sessions/")) {
      if (!manager) throw new HttpError(503, "not_configured", "the agent is not configured on this server");
      if (route === "POST /sessions") {
        const body = await readJson(req);
        return send(res, 201, { id: await manager.start(principal, body.task, body.projectId, body.kind, body.parallel) });
      }
      // A run on the creator's own Claude account: the app runs Claude Code and reports here.
      if (route === "POST /sessions/own") {
        const body = await readJson(req);
        return send(res, 201, await manager.startOwn(principal, body.task, body.projectId, body.kind, body.provider, body.parallel));
      }
      const own = /^\/sessions\/([0-9a-f-]{36})\/own\/(report|tool|finish)$/.exec(url.pathname);
      if (own && req.method === "POST") {
        // A report lists every tool call of the run so far (up to 500) and the final text.
        const body = await readJson(req, 256 * 1024);
        if (own[2] === "report") return send(res, 200, await manager.reportOwn(principal, own[1], body));
        if (own[2] === "tool") return send(res, 200, await manager.ownTool(principal, own[1], body.name, body.input));
        await manager.finishOwn(principal, own[1], body);
        return send(res, 200, { ok: true });
      }
      if (route === "GET /sessions") return send(res, 200, { sessions: await manager.list(principal) });
      const one = /^\/sessions\/([0-9a-f-]{36})(\/stop)?$/.exec(url.pathname);
      if (one && req.method === "GET" && !one[2]) return send(res, 200, await manager.progress(principal, one[1]));
      if (one && req.method === "POST" && one[2]) {
        await manager.stop(principal, one[1]);
        return send(res, 202, { ok: true });
      }
    }
    throw new HttpError(404, "not_found", "not found");
  }
}
