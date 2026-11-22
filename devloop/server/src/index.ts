// PilotBlox server entry point. Prompts, skills and our secrets live only on
// this side; secrets come from environment variables, never from files.
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { Auth, type Mailer } from "./auth.js";
import { attachBridge } from "./bridge.js";
import { attachAuthenticatedBridges, BridgeRegistry } from "./bridges.js";
import { readConfig } from "./config.js";
import { migrate, postgres, type Db } from "./db.js";
import Anthropic from "@anthropic-ai/sdk";
import type { CreateMessage, StreamMessage } from "./agent.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { ModelQueue } from "./queue.js";
import { Scheduler, ScheduleStore } from "./schedules.js";
import { Autonomy } from "./autonomy.js";
import { brief, DEFAULT_RETENTION_DAYS, purgeOldSessions } from "./retention.js";
import { Telemetry } from "./telemetry.js";
import { AlertWatcher, Notifier } from "./alerts.js";
import { summarize } from "./metrics.js";
import { LiveWatch } from "./watch.js";
import { purgeOldMetrics } from "./lifecycle.js";
import { Billing, paddleCancel, paddleChangePlan, paddleCheckout, paddleCredits, priceMap } from "./billing.js";
import { TopUps } from "./topups.js";
import { Licenses, licenseKeys } from "./license.js";
import { Admin, adminEmails, SpendAlarm } from "./admin.js";
import { Entitlements } from "./plans.js";
import { MICROS, planCredits, Wallet } from "./wallet.js";
import { imagePrices, openAiImages } from "./images.js";
import { DEFAULT_FROM, resendMailer } from "./mail.js";

const VERSION: string = JSON.parse(readFileSync(new URL("../package.json", import.meta.url), "utf8")).version;
const config = readConfig(process.env);
const db: Db | null = config.databaseUrl ? postgres(config.databaseUrl) : null;

// Codes go by e-mail through Resend when RESEND_API_KEY is set; without it
// they go to the log only when allowed (operators read it), otherwise
// sign-in answers that e-mail is not set up.
const mailer: Mailer = process.env.RESEND_API_KEY
  ? resendMailer(process.env.RESEND_API_KEY, process.env.DEVLOOP_MAIL_FROM || DEFAULT_FROM)
  : async (email, code) => {
      if (!config.logLoginCodes) throw new Error("e-mail delivery is not configured");
      console.log(`login code for ${email}: ${code}`);
    };
const auth = db && config.authSecret ? new Auth(db, config.authSecret, mailer) : null;

// Migrations run before the port opens: a failure exits, the health check
// never passes, and Railway keeps the previous deployment serving.
if (db) {
  const applied = await migrate(db);
  console.log(applied.length ? `migrations applied: ${applied.join(", ")}` : "database up to date");
}

const bridges = new BridgeRegistry();

// The agent runs only with our Anthropic key (an environment variable on the
// server); without it, starting a session answers `not_configured`.
const anthropic = process.env.ANTHROPIC_API_KEY ? new Anthropic() : null;
const createMessage: CreateMessage | null = anthropic ? (params) => anthropic.beta.messages.create(params) : null;
// Ideas are written live on the creator's screen: the same call, streamed.
const streamMessage: StreamMessage | null = anthropic
  ? async (params, onText) => {
      const stream = anthropic.beta.messages.stream(params as Parameters<typeof anthropic.beta.messages.stream>[0]);
      stream.on("text", onText);
      return (await stream.finalMessage()) as Awaited<ReturnType<CreateMessage>>;
    }
  : null;
const spendCapUsd = Number(process.env.DEVLOOP_SPEND_CAP_USD ?? "10");
// Game page images run only with our OpenAI key (U5); without it, asking for one answers `not_configured`.
const generateImage = process.env.OPENAI_API_KEY ? openAiImages(process.env.OPENAI_API_KEY) : null;
const imageModel = process.env.DEVLOOP_IMAGE_MODEL?.trim() || "gpt-image-2.5-flare";
// Model calls in flight at once on our Anthropic account (gap 9); the rest wait in line.
const concurrency = Number(process.env.DEVLOOP_MODEL_CONCURRENCY ?? "4");
const queue = new ModelQueue({ global: Number.isInteger(concurrency) && concurrency > 0 ? concurrency : 4 });
// Paddle (sandbox until the operator allows live): prices map, API key and webhook secret from the environment.
const prices = priceMap(process.env.DEVLOOP_PADDLE_PRICES);
const billing = db
  ? { billing: new Billing(db, prices), webhookSecret: process.env.PADDLE_WEBHOOK_SECRET, checkout: paddleCheckout(process.env.PADDLE_SANDBOX_API_KEY), cancel: paddleCancel(process.env.PADDLE_SANDBOX_API_KEY), changePlan: paddleChangePlan(process.env.PADDLE_SANDBOX_API_KEY), prices }
  : undefined;
// Plans are checked only once Paddle is set up (webhook secret); until then the beta runs open.
const entitlements = db ? new Entitlements(db, billing && billing.webhookSecret ? billing.billing : null) : undefined;
// AI credits: charged and required only when plans are (Paddle set up); the welcome credit comes with the first subscription.
const wallet = db ? new Wallet(db, Boolean(entitlements?.enforced)) : undefined;
// A first subscription brings the welcome credit; every paid period, the AI credit its plan includes.
const includedCredits = planCredits(process.env.DEVLOOP_PLAN_CREDITS_USD);
if (billing && wallet)
  billing.billing.onActive = async (tx, accountId, period) => {
    await wallet.welcome(accountId, tx);
    if (period.periodEnd) await wallet.planCredit(accountId, Math.round(includedCredits[period.plan] * MICROS), period.periodEnd, tx);
  };
// Top-ups: Paddle checkout for the credits product, and the optional automatic top-up after a charge.
const topUps =
  db && wallet
    ? new TopUps({ db, wallet, entitlements: entitlements?.enforced ? entitlements : null, paddle: paddleCredits(process.env.PADDLE_SANDBOX_API_KEY, process.env.DEVLOOP_PADDLE_CREDITS_PRODUCT) })
    : undefined;
if (billing && topUps && wallet) {
  billing.billing.onOther = (tx, event) => topUps.handleEvent(tx, event);
  wallet.onCharged = (accountId, balance) => topUps.maybeAuto(accountId, balance);
}
const notifier = db ? new Notifier(db) : undefined;
// License tokens for the app (F4.6): Ed25519, key from DEVLOOP_LICENSE_SEED or derived from AUTH_SECRET.
const licenseKeyPair = licenseKeys(process.env.DEVLOOP_LICENSE_SEED, config.authSecret ?? undefined);
const licenses = db && licenseKeyPair ? new Licenses(db, licenseKeyPair, entitlements) : undefined;
// After a live publish: compare the new version with the last one; roll back if it is worse (gap 6).
const liveWatch = db ? new LiveWatch({ db, notifier, bridgeFor: (deviceId) => bridges.device(deviceId)?.bridge }) : undefined;
liveWatch?.startTimer();
const manager = db
  ? new SessionManager({ db, bridgeFor: (deviceId) => bridges.device(deviceId)?.bridge, createMessage, streamMessage, projectMaps: process.env.DEVLOOP_PROJECT_MAPS === "1", readRanges: process.env.DEVLOOP_READ_RANGES === "1", generateImage, imageModel, imagePrices: imagePrices(process.env), spendCapUsd: Number.isFinite(spendCapUsd) ? spendCapUsd : 10, queue, notifier, liveWatch, entitlements, wallet })
  : undefined;

// Autonomous mode: cycles in a row within the creator's limits.
const autonomy = db && manager ? new Autonomy({ db, manager, usage: manager.usage, bridgeFor: (deviceId) => bridges.device(deviceId)?.bridge }) : undefined;

// Scheduled mode: every minute, start the schedules that came due.
if (db && manager) new Scheduler({ store: new ScheduleStore(db), manager, bridgeFor: (deviceId) => bridges.device(deviceId)?.bridge }).start();

// Session contents (the creator's code) are kept only a few days after a session ends.
if (db) {
  const days = Number(process.env.DEVLOOP_SESSION_RETENTION_DAYS ?? DEFAULT_RETENTION_DAYS);
  const purge = () =>
    void purgeOldMetrics(db)
      .then((n) => n && console.log(`retention: removed ${n} telemetry days older than 90 days`))
      .then(() => purgeOldSessions(db, Number.isFinite(days) && days >= 1 ? days : DEFAULT_RETENTION_DAYS))
      .then((n) => (n.messages || n.toolResults) && console.log(`retention: removed ${n.messages} messages and ${n.toolResults} tool results`))
      .catch((e) => console.error("retention:", brief(e)));
  purge();
  setInterval(purge, 6 * 60 * 60 * 1000).unref();
}

const telemetry = db ? new Telemetry(db) : undefined;
// Operators (F6.1) and the daily AI spend alarm (F6.2).
const operators = adminEmails(process.env.DEVLOOP_ADMIN_EMAILS);
const admin = db ? new Admin(db, operators) : undefined;
if (db && admin && notifier) {
  const limit = Number(process.env.DEVLOOP_DAILY_SPEND_ALARM_USD ?? "20");
  new SpendAlarm(admin, db, notifier, operators, Number.isFinite(limit) && limit > 0 ? limit : 20).start();
}
// Every hour: alerts about the games' numbers (errors up, retention down, no data).
if (db && notifier) new AlertWatcher(db, notifier, summarize).start();
/** The website's origins allowed to call the API from a browser (comma separated, https only, localhost for development). */
function siteOrigins(raw: string | undefined): string[] {
  return (raw ?? "")
    .split(",")
    .map((o) => o.trim().replace(/\/$/, ""))
    .filter((o) => /^https:\/\/[a-z0-9.-]+(:\d+)?$/i.test(o) || /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(o));
}

const server = createServer(app({ releaseToken: process.env.DEVLOOP_RELEASE_TOKEN, version: VERSION, db, auth, bridges, manager, autonomy, telemetry, notifier, billing, entitlements, wallet, topUps, licenses, siteOrigins: siteOrigins(process.env.DEVLOOP_SITE_ORIGINS), admin }));

// Apps connect to /bridge with their access token. Without accounts (no
// database or AUTH_SECRET), the unauthenticated prototype bridge exists only
// when asked for explicitly, and never in production.
if (auth) {
  attachAuthenticatedBridges(server, auth, bridges, undefined, (principal) => {
    void manager?.resumeFor(principal.deviceId).then((n) => n && console.log(`resumed ${n} session(s) for a reconnected device`));
  });
} else if (config.devBridge) {
  attachBridge(server, () => console.log("app connected to /bridge"));
}

server.listen(config.port, () => {
  console.log(`pilotblox-server ${VERSION} listening on :${config.port} (${config.production ? "production" : "development"})`);
});

for (const signal of ["SIGTERM", "SIGINT"] as const) {
  process.once(signal, () => {
    server.close();
    if (db) void db.close().finally(() => process.exit(0));
    else process.exit(0);
  });
}
