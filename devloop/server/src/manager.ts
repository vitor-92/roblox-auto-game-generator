// Starts, tracks and stops agent sessions for signed-in devices.
//
// A session runs on the server against the bridge of the device that asked
// for it. What the app sees is the progress: tool names (with the file path
// they touched), iterations, cost and the final text. Never the prompt,
// never the model's reasoning.
import { runSession, SYSTEM, type AgentRun, type CreateMessage, type StreamMessage, type Tokens } from "./agent.js";
import type { Principal } from "./auth.js";
import { inGame, type ToolBridge, type ToolResult } from "./bridge.js";
import type { Db } from "./db.js";
import { PgSessions, type SessionStatus, type SessionStore } from "./sessions.js";
import { commitMessage, loadSkill, MAX_ITERATIONS, sessionKind } from "./skills.js";
import { randomUUID } from "node:crypto";
import { serverDetector, SessionGuard, stringsOf, type Leak } from "./guard.js";
import { audienceOf, IdeaStore, languageOf, MAX_EDITS, MAX_REVISIONS, newIdea, partialFields, reviseIdea, type IdeaLive, type IdeaSource, type IdeaStage, type OwnAsk, type ScoredIdea } from "./ideas.js";
import { polishCard, readPolishInput } from "./cards.js";
import { MapStore, renderMap, updateMap } from "./projectmap.js";
import { codexImagePrompt, IMAGE_SIZE, imageCost, imagePrompt, readBrief, type GenerateImage, type ImagePrices } from "./images.js";
import { gameMetrics } from "./gamemetrics.js";
import { findSounds } from "./sounds.js";
import { OWN_SILENT_MS, OWN_STOP_SILENT_MS, ownEnding, ownMaxTurns, ownProvider, ownSystem, ownTools, parseOwnOutcome, parseOwnReport, type OwnTool } from "./ownclaude.js";
import type { Notifier } from "./alerts.js";
import type { LiveWatch } from "./watch.js";
import type { Entitlements } from "./plans.js";
import { ModelQueue, type QueueHooks } from "./queue.js";
import { Usage, validateLimits } from "./usage.js";
import { brief } from "./retention.js";
import { costForPrice, MIN_START_MICROS, payableUsd, priceMicros, priceUsd, usd, type Wallet } from "./wallet.js";

/** An idea being written for the app's live view; kept in memory a while after it ends. */
type IdeaJob = {
  accountId: string;
  stage: IdeaStage | "done" | "failed";
  text: string;
  startedAt: number;
  finishedAt?: number;
  result?: unknown;
  error?: { code: string; message: string };
  failure?: unknown;
  /** Model calls waiting for the creator's own AI account (the app runs them and answers). */
  steps?: Map<string, OwnStep>;
  /** Which of the creator's AI programs answers them. */
  ownPlan?: OwnPlan;
};
/** One model call of an idea written on the creator's own account. */
type OwnStep = { system: string; user: string; schema: Record<string, unknown>; done: (answer: unknown) => void; fail: (error: Error) => void; timer: ReturnType<typeof setTimeout> };
const IDEA_JOB_KEEP_MS = 15 * 60 * 1000;
/** How long one call on the creator's own account may take before the idea gives up. */
export const OWN_STEP_MS = 10 * 60 * 1000;
/** Why a call on the creator's own account failed, as the app tells it. */
const OWN_STEP_ERRORS = new Set(["claude_limit", "claude_missing", "claude_signed_out", "codex_limit", "codex_missing", "codex_signed_out"]);
/** The creator's own AI program answering a job's model calls, as the app names it. */
type OwnPlan = "claude" | "codex";
const ownPlanOf = (raw: unknown): OwnPlan | null => (raw === "claude" || raw === "codex" ? raw : null);

export class SessionError extends Error {
  constructor(
    readonly code: "app_not_connected" | "busy" | "spend_cap" | "not_found" | "invalid_task" | "not_configured" | "account_review" | "blocked" | "daily_limit" | "monthly_limit" | "no_credits" | "billing_blocked" | "too_many_sessions" | "invalid_limits" | "too_many_schedules" | "invalid_schedule" | "not_roblox_project" | "invalid_image" | "image_refused" | "review_limit" | "claude_limit" | "claude_missing" | "claude_signed_out" | "codex_limit" | "codex_missing" | "codex_signed_out" | "own_timeout" | "own_failed",
    message: string,
  ) {
    super(message);
  }
}

export type Progress = {
  id: string;
  task: string;
  status: SessionStatus;
  iterations: number;
  /** What the run costs the creator (real cost plus margin), in dollars; the app shows credits. */
  priceUsd: number;
  steps: { tool: string; path?: string; ok: boolean; code?: string }[];
  finalText: string;
  /** The game it ran in (the app's project id), when known. */
  projectId: string | null;
  /** Why a stopped session stopped: a cap or the turn limit. */
  stopCode?: "session_limit" | "daily_limit" | "monthly_limit" | "no_credits" | "max_iterations" | "claude_limit" | "codex_limit";
  /** Ran on the creator's own Claude account (no credit charged). */
  own: boolean;
  /** Which of the creator's AI programs ran an own-account run. */
  provider?: "claude" | "codex";
  /** What the wallet charged for it (real cost plus margin), in dollars; null when credits are not charged. */
  chargedUsd: number | null;
  createdAt: string;
};

export type ManagerOptions = {
  db: Db;
  /** The live bridge of a device, if connected. */
  bridgeFor: (deviceId: string) => Pick<ToolBridge, "call"> | undefined;
  /** Model calls; null when the server has no Anthropic key. */
  createMessage: CreateMessage | null;
  /** The same calls streamed, for ideas written live on the creator's screen; without it they are shown when done. */
  streamMessage?: StreamMessage | null;
  /** Total spend allowed across all sessions (testing guard), in dollars. */
  spendCapUsd: number;
  /** Per-session budget, in dollars (tests); otherwise the creator's session limit. */
  sessionBudgetUsd?: number;
  /** The line for model calls, shared by every session and idea. */
  queue?: ModelQueue;
  /** Plan checks (F4.2): the agent needs a paid plan. */
  entitlements?: Entitlements;
  /** Watches a version after a live publish (F3.7). */
  liveWatch?: LiveWatch;
  /** AI credits (F4.4): charged per model call, needed to start. */
  wallet?: Wallet;
  /** Sends notices to the creator's channels (F3.6). */
  notifier?: Notifier;
  /** Game page images (U5); null when the server has no OpenAI key. */
  generateImage?: GenerateImage | null;
  imageModel?: string;
  imagePrices?: ImagePrices;
  /** Check that the folder is a Rojo project before a session (tests with fake apps turn it off). */
  requireRojo?: boolean;
  /** Map the project with the small model before a new session (the server turns it on; tests with fake apps leave it off). */
  projectMaps?: boolean;
  /** Let the agent read files by line range (DEVLOOP_READ_RANGES=1; off by default after the 2026-11-21 measurement). */
  readRanges?: boolean;
  /** Sessions one account may run at the same time (on different computers). */
  maxSessionsPerAccount?: number;
  /** Runs at once on the creator's own AI account (no cost to us; one per game). Default 3. */
  maxOwnSessionsPerAccount?: number;
};

const MAX_TASK = 4000;
/** The first version carries the whole concept (core action, first minute, loop, shop), which can run long. */
const MAX_FIRST_BUILD_TASK = 16_000;
const maxTask = (rawKind: unknown) => (rawKind === "first_build" ? MAX_FIRST_BUILD_TASK : MAX_TASK);
/** Extraction attempts in 30 days that put an account under review (no new sessions or ideas). */
export const REVIEW_AFTER = 5;

/** The game a session works on, and whether its app routes calls by game (so it may run next to another game). */
type Game = { projectId: string | null; parallel: boolean };
type Running = { deviceId: string; accountId: string } & Game;

/**
 * Is this computer too busy for a new session? An app that routes calls by
 * game may run sessions of different games at once; the same game twice, or
 * any session of an older app, still waits for the computer.
 */
export function busyFor(running: Running[], deviceId: string, game: Game): boolean {
  return running.some((entry) => entry.deviceId === deviceId && (!game.parallel || !entry.parallel || entry.projectId === game.projectId));
}

const busyMessage = (game: Game) => (game.parallel ? "the agent is already working on this game" : "an agent session is already running on this computer");

export class SessionManager {
  private readonly sessions: PgSessions;
  private readonly running = new Map<string, Running & { stop: boolean; done: Promise<AgentRun | undefined> }>();
  /** Runs on the creator's own Claude account, going on in their app. */
  private readonly ownRunning = new Map<string, Running & { stop: boolean }>();
  readonly usage: Usage;
  readonly queue: ModelQueue;
  private readonly ideasRunning = new Set<string>();
  private readonly ideaJobs = new Map<string, IdeaJob>();
  private readonly imagesRunning = new Set<string>();

  constructor(private readonly options: ManagerOptions) {
    this.sessions = new PgSessions(options.db);
    this.usage = new Usage(options.db);
    this.queue = options.queue ?? new ModelQueue();
  }

  /** Model calls for one account, through the shared queue. */
  private queued(accountId: string, hooks: QueueHooks = {}): CreateMessage {
    const createMessage = this.options.createMessage!;
    return (params) => this.queue.run(accountId, () => createMessage(params), hooks);
  }

  private queuedStream(accountId: string): StreamMessage | undefined {
    const stream = this.options.streamMessage;
    return stream ? (params, onText) => this.queue.run(accountId, () => stream(params, onText)) : undefined;
  }

  /** Refuses to start when one of the creator's caps is used up. */
  private async checkLimits(accountId: string) {
    const blocker = await this.usage.blocker(accountId);
    if (blocker === "daily_limit") throw new SessionError("daily_limit", "today's spending limit was reached");
    if (blocker === "monthly_limit") throw new SessionError("monthly_limit", "this month's spending limit was reached");
  }

  /** Refuses to start without enough AI credit; returns the balance (infinite when credits are not charged). */
  private async checkCredit(accountId: string): Promise<number> {
    const wallet = this.options.wallet;
    if (!wallet?.enforced) return Number.POSITIVE_INFINITY;
    const balance = await wallet.balance(accountId);
    if (balance < MIN_START_MICROS) throw new SessionError("no_credits", "your AI credit balance is too low; top up to run the agent");
    return balance;
  }

  private async setStatus(id: string, status: SessionStatus) {
    await this.options.db.query("UPDATE agent_sessions SET status = $2, updated_at = now() WHERE id = $1 AND status NOT IN ('done', 'failed', 'stopped')", [id, status]);
  }

  async spentUsd(): Promise<number> {
    const rows = await this.options.db.query<{ total: number | null }>(
      "SELECT coalesce((SELECT sum((run->>'costUsd')::float8) FROM agent_sessions), 0) + coalesce((SELECT sum(cost_usd) FROM ideas), 0) + coalesce((SELECT sum(cost_usd) FROM usage_events WHERE kind = 'image'), 0) AS total",
    );
    return Number(rows[0]?.total ?? 0);
  }

  async start(principal: Principal, rawTask: unknown, rawProjectId?: unknown, rawKind?: unknown, rawParallel?: unknown): Promise<string> {
    // The app's id for the game (a hash of its local path), for per-game history.
    const projectId = typeof rawProjectId === "string" && /^[0-9a-f]{16,64}$/.test(rawProjectId) ? rawProjectId : null;
    const game: Game = { projectId, parallel: rawParallel === true && projectId !== null };
    const task = typeof rawTask === "string" ? rawTask.trim() : "";
    if (!task || task.length > maxTask(rawKind)) throw new SessionError("invalid_task", `describe the task in 1 to ${maxTask(rawKind)} characters`);
    if (!this.options.createMessage) throw new SessionError("not_configured", "the agent is not configured on this server");
    await this.checkStanding(principal.accountId);
    await this.options.entitlements?.require(principal.accountId, "agent");
    const bridge = this.options.bridgeFor(principal.deviceId);
    if (!bridge) throw new SessionError("app_not_connected", "this computer is not connected to PilotBlox");
    if (busyFor([...this.running.values(), ...this.ownRunning.values()], principal.deviceId, game)) throw new SessionError("busy", busyMessage(game));
    const mine = [...this.running.values()].filter((entry) => entry.accountId === principal.accountId).length;
    const max = this.options.maxSessionsPerAccount ?? 2;
    if (mine >= max) throw new SessionError("too_many_sessions", `this account already runs ${max} sessions`);
    if ((await this.spentUsd()) >= this.options.spendCapUsd) throw new SessionError("spend_cap", "the testing spend cap was reached");
    await this.checkLimits(principal.accountId);
    await this.checkCredit(principal.accountId);
    if (this.options.requireRojo !== false && !isRojoProject(await bridge.call("read_file", { path: "default.project.json" }, 30_000, `rojo-${randomUUID()}`))) {
      throw new SessionError("not_roblox_project", "PilotBlox only works in a Rojo project (default.project.json)");
    }

    const id = await this.sessions.create(principal.accountId, principal.deviceId, task, projectId, sessionKind(rawKind), game.parallel);
    this.launch(id, principal.deviceId, principal.accountId, bridge, game);
    return id;
  }

  /**
   * A run on the creator's own Claude account: the app runs Claude Code on
   * its computer with these instructions and tools and reports back. Needs
   * the plan and the app connected (for the commit at the end); no credit
   * and no spending limit apply, since the model is paid by the creator.
   */
  async startOwn(principal: Principal, rawTask: unknown, rawProjectId?: unknown, rawKind?: unknown, rawProvider?: unknown, rawParallel?: unknown): Promise<{ id: string; system: string; tools: OwnTool[]; maxTurns: number }> {
    const provider = ownProvider(rawProvider);
    const projectId = typeof rawProjectId === "string" && /^[0-9a-f]{16,64}$/.test(rawProjectId) ? rawProjectId : null;
    const game: Game = { projectId, parallel: rawParallel === true && projectId !== null };
    const task = typeof rawTask === "string" ? rawTask.trim() : "";
    if (!task || task.length > maxTask(rawKind)) throw new SessionError("invalid_task", `describe the task in 1 to ${maxTask(rawKind)} characters`);
    await this.checkStanding(principal.accountId);
    await this.options.entitlements?.require(principal.accountId, "agent");
    const bridge = this.options.bridgeFor(principal.deviceId);
    if (!bridge) throw new SessionError("app_not_connected", "this computer is not connected to PilotBlox");
    await this.closeSilentOwn(principal.deviceId);
    if (busyFor([...this.running.values(), ...this.ownRunning.values()], principal.deviceId, game)) throw new SessionError("busy", busyMessage(game));
    const max = this.options.maxOwnSessionsPerAccount ?? 3;
    if ([...this.ownRunning.values()].filter((entry) => entry.accountId === principal.accountId).length >= max) {
      throw new SessionError("too_many_sessions", `this account already runs ${max} sessions`);
    }
    if (this.options.requireRojo !== false && !isRojoProject(await bridge.call("read_file", { path: "default.project.json" }, 30_000, `rojo-${randomUUID()}`))) {
      throw new SessionError("not_roblox_project", "PilotBlox only works in a Rojo project (default.project.json)");
    }
    const kind = sessionKind(rawKind);
    const id = await this.sessions.create(principal.accountId, principal.deviceId, task, projectId, kind, game.parallel);
    await this.options.db.query("UPDATE agent_sessions SET run = $2::jsonb WHERE id = $1", [
      id,
      JSON.stringify({ mode: "own", provider, outcome: "other", stopReason: null, finalText: "", iterations: 0, toolCalls: [], costUsd: 0, reportedAt: Date.now() }),
    ]);
    this.ownRunning.set(id, { deviceId: principal.deviceId, accountId: principal.accountId, ...game, stop: false });
    return { id, system: ownSystem(kind, provider), tools: ownTools(), maxTurns: ownMaxTurns(kind) };
  }

  /** One of this device's own-account runs that is still going, with its project. */
  private async ownSession(principal: Principal, id: string): Promise<{ project_id: string | null; parallel: boolean; run: Record<string, unknown> }> {
    if (!/^[0-9a-f-]{36}$/.test(id)) throw new SessionError("not_found", "no such session");
    const [row] = await this.options.db.query<{ project_id: string | null; parallel: boolean; run: Record<string, unknown> }>(
      "SELECT project_id, parallel, run FROM agent_sessions WHERE id = $1 AND account_id = $2 AND device_id = $3 AND status = 'running' AND run->>'mode' = 'own'",
      [id, principal.accountId, principal.deviceId],
    );
    if (!row) throw new SessionError("not_found", "no such session");
    return row;
  }

  /** The app's progress for an own-account run; answers whether the creator asked to stop. */
  async reportOwn(principal: Principal, id: string, body: unknown): Promise<{ stop: boolean }> {
    await this.ownSession(principal, id);
    const report = parseOwnReport(body);
    await this.options.db.query("UPDATE agent_sessions SET run = run || $2::jsonb, updated_at = now() WHERE id = $1", [id, JSON.stringify({ ...report, reportedAt: Date.now() })]);
    return { stop: this.ownRunning.get(id)?.stop === true };
  }

  /** The tools only this server answers (the game's metrics, declining an off-topic request). */
  async ownTool(principal: Principal, id: string, rawName: unknown, input: unknown): Promise<ToolResult> {
    const row = await this.ownSession(principal, id);
    const name = typeof rawName === "string" ? rawName : "";
    if (name === "find_sound") return { id, ok: true, output: await findSounds(input && typeof input === "object" ? (input as { query?: unknown }).query : undefined) };
    if (name === "game_metrics") return { id, ok: true, output: { metrics: await gameMetrics(this.options.db, principal.accountId, row.project_id) } };
    if (name === "decline_request") {
      await this.options.db.query("UPDATE agent_sessions SET run = run || '{\"declined\": true}'::jsonb WHERE id = $1", [id]);
      await this.recordLeak({ kind: "off_topic", copiedWords: 0, where: "task" }, { sessionId: id });
      const reason = input && typeof input === "object" ? String((input as { reason?: unknown }).reason ?? "").slice(0, 300) : "";
      return { id, ok: true, output: { declined: true, reason } };
    }
    return { id, ok: false, error: { code: "unknown_tool", message: `${name} is not a server tool` } };
  }

  /** The end of an own-account run: its status and, when it finished, one commit in the creator's project. */
  async finishOwn(principal: Principal, id: string, body: unknown): Promise<void> {
    const row = await this.ownSession(principal, id);
    const b = (body && typeof body === "object" ? body : {}) as Record<string, unknown>;
    const report = parseOwnReport(body);
    const ending = ownEnding(parseOwnOutcome(b.outcome));
    await this.options.db.query("UPDATE agent_sessions SET run = run || $2::jsonb, status = $3, updated_at = now() WHERE id = $1", [
      id,
      JSON.stringify({ ...report, ...ending.run, reportedAt: Date.now() }),
      ending.status,
    ]);
    this.ownRunning.delete(id);
    // The game from the session's row, so a server restart mid-run still commits in the right game.
    const device = this.options.bridgeFor(principal.deviceId);
    const bridge = device && row.parallel && row.project_id ? inGame(device, row.project_id) : device;
    if (ending.status === "done" && row.run.declined !== true && bridge) await this.commit(id, bridge, report.finalText);
  }

  /** Own-account runs of a device that stopped reporting (the app was closed mid-run) end as failed. */
  private async closeSilentOwn(deviceId: string) {
    const rows = await this.options.db.query<{ id: string }>(
      "UPDATE agent_sessions SET status = 'failed', updated_at = now() WHERE device_id = $1 AND status = 'running' AND run->>'mode' = 'own' AND coalesce((run->>'reportedAt')::float8, 0) < $2 RETURNING id",
      [deviceId, Date.now() - OWN_SILENT_MS],
    );
    for (const row of rows) this.ownRunning.delete(row.id);
  }

  /** Resumes a session after a restart or when its device reconnects. */
  resume(id: string, deviceId: string, accountId: string, game: Game = { projectId: null, parallel: false }): boolean {
    if (this.running.has(id) || !this.options.createMessage) return false;
    const bridge = this.options.bridgeFor(deviceId);
    if (!bridge) return false;
    this.launch(id, deviceId, accountId, bridge, game);
    return true;
  }

  /** Picks up the open sessions of a device that just connected. */
  async resumeFor(deviceId: string): Promise<number> {
    await this.closeSilentOwn(deviceId);
    // Runs on the creator's own account belong to the app; this server never picks them up with its own model.
    const rows = await this.options.db.query<{ id: string; account_id: string; project_id: string | null; parallel: boolean }>(
      "SELECT id, account_id, project_id, parallel FROM agent_sessions WHERE device_id = $1 AND status IN ('queued', 'running', 'waiting_tool', 'waiting_approval', 'paused') AND coalesce(run->>'mode', '') <> 'own' ORDER BY created_at",
      [deviceId],
    );
    return rows.filter((row) => this.resume(row.id, deviceId, row.account_id, { projectId: row.project_id, parallel: row.parallel === true && row.project_id !== null })).length;
  }

  private launch(id: string, deviceId: string, accountId: string, device: Pick<ToolBridge, "call">, game: Game) {
    // A session of an app that runs games in parallel names its game in every call.
    const bridge = game.parallel && game.projectId ? inGame(device, game.projectId) : device;
    const entry = { deviceId, accountId, ...game, stop: false, done: Promise.resolve<AgentRun | undefined>(undefined) };
    entry.done = (async () => {
      const limits = await this.usage.limits(accountId);
      // The session can spend at most what the balance pays for (with the margin);
      // the wrap-up notice at 60% of it lets the cycle end cleanly.
      const wallet = this.options.wallet;
      const balance = wallet?.enforced ? await wallet.balance(accountId) : Number.POSITIVE_INFINITY;
      // The per-run cap is set in credits (a price): the budget is the real cost it pays for.
      const budgetUsd = Math.min(this.options.sessionBudgetUsd ?? costForPrice(limits.sessionUsd), payableUsd(balance));
      const [own] = await this.options.db.query<{ project_id: string | null; kind: string }>("SELECT project_id, kind FROM agent_sessions WHERE id = $1", [id]);
      const store = this.sessions.store(id);
      const recordUsage = async (usage: { model: string; tokens: Tokens; costUsd: number }) => {
        await this.usage.record(accountId, { sessionId: id, kind: "agent_turn", ...usage });
        await wallet?.charge(accountId, usage.costUsd, { sessionId: id, kind: "agent_turn" });
      };
      if (own?.project_id && this.options.projectMaps) await this.openWithMap(id, accountId, own.project_id, store, bridge, recordUsage);
      return runSession({
        store,
        bridge,
        createMessage: this.queued(accountId, { onWait: () => void this.setStatus(id, "queued"), onStart: () => void this.setStatus(id, "running") }),
        budgetUsd,
        readRanges: this.options.readRanges,
        shouldStop: () => entry.stop,
        skill: loadSkill(sessionKind(own?.kind)),
        maxIterations: MAX_ITERATIONS[sessionKind(own?.kind)],
        guard: new SessionGuard(serverDetector([SYSTEM]), (leak) => this.recordLeak(leak, { sessionId: id })),
        beforeTurn: async () => (await this.usage.blocker(accountId)) ?? (await wallet?.blocker(accountId)) ?? null,
        onApprovalWait: async (tool) => {
          await this.options.notifier?.notify(accountId, {
            kind: "approval",
            title: "PilotBlox is waiting for your approval",
            body: `The agent wants to ${tool === "publish_place" ? "publish the game" : "create developer products"}. Open PilotBlox on your computer to approve or decline; without an answer in 15 minutes it is declined.`,
            params: { action: tool === "publish_place" ? "publish" : "products" },
          });
        },
        onToolDone: async (tool, output) => {
          if (tool !== "publish_place") return;
          const live = output.live === true;
          if (live) await this.options.liveWatch?.start(accountId, deviceId, own?.project_id ?? null, Number(output.version_number));
          await this.options.notifier?.notify(accountId, {
            kind: "published",
            title: live ? "Published live" : "Saved version published",
            body: `Version ${String(output.version_number ?? "?")} was published${live ? " live to players" : " as a saved version (not live)"}.`,
            params: { version: String(output.version_number ?? "?"), live },
          });
        },
        metrics: () => gameMetrics(this.options.db, accountId, own?.project_id ?? null),
        onDecline: () => this.recordLeak({ kind: "off_topic", copiedWords: 0, where: "task" }, { sessionId: id }),
        onUsage: recordUsage,
      });
    })()
      .then(async (run) => {
        // A finished cycle becomes one commit in the creator's project.
        if (run.outcome === "done" && !run.declined) await this.commit(id, bridge, run.finalText);
        return run;
      })
      .catch(async (error: unknown) => {
        console.error(`session ${id} failed:`, brief(error));
        await this.options.db.query("UPDATE agent_sessions SET status = 'failed', updated_at = now() WHERE id = $1 AND status NOT IN ('done', 'stopped')", [id]);
        return undefined;
      })
      .finally(() => this.running.delete(id));
    this.running.set(id, entry);
  }

  /**
   * Before the first model call of a new session: brings the game's map up
   * to date (the small model summarizes new and changed files) and puts it
   * before the task, so the agent goes straight to the files it needs. The
   * session goes on without a map if anything fails.
   */
  private async openWithMap(id: string, accountId: string, projectId: string, store: SessionStore, bridge: Pick<ToolBridge, "call">, onUsage: (usage: { model: string; tokens: Tokens; costUsd: number }) => Promise<void>) {
    try {
      if ((await store.run()) !== undefined) return;
      const messages = await store.messages();
      if (messages.length !== 1 || typeof messages[0].content !== "string") return;
      const maps = new MapStore(this.options.db);
      const { map } = await updateMap({ bridge, createMessage: this.queued(accountId), previous: await maps.load(accountId, projectId), onUsage });
      if (Object.keys(map).length === 0) return;
      await maps.save(accountId, projectId, map);
      await store.setOpening([
        { type: "text", text: renderMap(map) },
        { type: "text", text: messages[0].content },
      ]);
    } catch (error) {
      console.error(`session ${id}: project map skipped:`, brief(error));
    }
  }

  /** Records an extraction attempt on the session's (or the given) account. */
  private async recordLeak(leak: Leak, owner: { sessionId: string } | { accountId: string }) {
    if ("sessionId" in owner) {
      await this.options.db.query(
        "INSERT INTO guard_events (account_id, session_id, kind, place, copied_words) SELECT account_id, id, $2, $3, $4 FROM agent_sessions WHERE id = $1",
        [owner.sessionId, leak.kind, leak.where, leak.copiedWords],
      );
    } else {
      await this.options.db.query("INSERT INTO guard_events (account_id, kind, place, copied_words) VALUES ($1, $2, $3, $4)", [owner.accountId, leak.kind, leak.where, leak.copiedWords]);
    }
    console.warn(`guard: ${leak.kind} in ${leak.where} (${leak.copiedWords} words)`);
  }

  private async checkStanding(accountId: string) {
    const [row] = await this.options.db.query<{ n: number }>("SELECT count(*)::int AS n FROM guard_events WHERE account_id = $1 AND kind <> 'off_topic' AND created_at > now() - interval '30 days'", [accountId]);
    if ((row?.n ?? 0) >= REVIEW_AFTER) throw new SessionError("account_review", "this account is under review; contact PilotBlox support");
    const [account] = await this.options.db.query<{ billing_blocked_at: Date | null }>("SELECT billing_blocked_at FROM accounts WHERE id = $1", [accountId]);
    if (account?.billing_blocked_at) throw new SessionError("billing_blocked", "this account is blocked after a payment dispute; contact PilotBlox support");
  }

  private async commit(id: string, bridge: Pick<ToolBridge, "call">, summary: string) {
    const [row] = await this.options.db.query<{ task: string }>("SELECT task FROM agent_sessions WHERE id = $1", [id]);
    try {
      const result = await bridge.call("git_commit", { message: commitMessage(row?.task ?? "cycle", summary) }, 60_000, `commit-${id}`);
      if (!result.ok) console.error(`session ${id}: commit failed: ${result.error.code}`);
      else {
        // The commit's id, so the daily summary can undo this cycle in the app.
        const commit = (result.output as { commit?: { id?: string; short_id?: string; summary?: string } | null }).commit;
        if (commit?.id) {
          await this.options.db.query("UPDATE agent_sessions SET run = run || jsonb_build_object('commit', $2::jsonb) WHERE id = $1", [
            id,
            JSON.stringify({ id: commit.id, shortId: commit.short_id ?? commit.id.slice(0, 7), summary: String(commit.summary ?? "").slice(0, 200) }),
          ]);
        }
      }
    } catch (error) {
      console.error(`session ${id}: commit not sent:`, brief(error));
    }
  }

  /** Writes and blind-scores one game idea for the account. */
  /**
   * An idea written in the background, followed live by the app (`ideaJob`):
   * the stage, the concept's fields as they are written, then the scored
   * idea. Answers once the work started, so a refusal (free ideas used up,
   * no credits, busy) still comes back as an error of this request.
   */
  async startIdeaJob(
    principal: Principal,
    request: ({ kind: "new"; theme: unknown; language: unknown; audience?: unknown } | { kind: "review"; id: string; focus: unknown; language: unknown; change?: unknown; audience?: unknown }) & { own?: unknown },
  ): Promise<{ jobId: string; own?: OwnPlan }> {
    return this.startJob(principal, ownPlanOf(request.own), "the idea could not be written", (live, own) =>
      request.kind === "new"
        ? this.newIdea(principal, request.theme, request.language, live, own, request.audience)
        : this.reviseIdea(principal, request.id, request.focus, request.language, live, request.change, own, request.audience),
    );
  }

  /**
   * A card for the improvement board, rewritten clear enough for one work
   * cycle (title, detail, why, size), followed like an idea (`ideaJob`).
   * On the creator's own Claude plan nothing is charged.
   */
  async startPolishJob(principal: Principal, raw: Record<string, unknown>): Promise<{ jobId: string; own?: OwnPlan }> {
    const input = readPolishInput(raw);
    if (!input) throw new SessionError("invalid_task", "describe the card in 1 to 2000 characters");
    return this.startJob(principal, ownPlanOf(raw.own), "the card could not be improved", async (live, own) => {
      if (!own && !this.options.createMessage) throw new SessionError("not_configured", "the agent is not configured on this server");
      await this.checkStanding(principal.accountId);
      if (!own) {
        if ((await this.spentUsd()) >= this.options.spendCapUsd) throw new SessionError("spend_cap", "the testing spend cap was reached");
        await this.checkLimits(principal.accountId);
        await this.checkCredit(principal.accountId);
      }
      live?.onStage("concept");
      const made = await polishCard(own ? { own } : this.queued(principal.accountId), input);
      await this.usage.record(principal.accountId, { kind: "idea", model: made.model, tokens: made.tokens, costUsd: made.costUsd });
      if (!own) await this.options.wallet?.charge(principal.accountId, made.costUsd, { kind: "idea" });
      return made.card;
    });
  }

  /**
   * Work followed by the app through `ideaJob`: its stage, then its result.
   * Answers once the work started, so a refusal (no credits, busy, a plan
   * limit) still comes back as an error of the request that started it.
   */
  private async startJob(principal: Principal, ownPlan: OwnPlan | null, failed: string, run: (live: IdeaLive | undefined, own: OwnAsk | undefined) => Promise<unknown>): Promise<{ jobId: string; own?: OwnPlan }> {
    const now = Date.now();
    for (const [id, job] of this.ideaJobs) if (job.finishedAt && now - job.finishedAt > IDEA_JOB_KEEP_MS) this.ideaJobs.delete(id);
    const jobId = randomUUID();
    const job: IdeaJob = { accountId: principal.accountId, stage: "concept", text: "", startedAt: now, ...(ownPlan ? { ownPlan } : {}) };
    let started!: () => void;
    const begun = new Promise<void>((done) => (started = done));
    // On the creator's own AI plan (Claude Code or Codex) the app answers each model call; nothing is charged.
    const own = ownPlan ? this.ownAsk(job) : undefined;
    const stream = own ? undefined : this.queuedStream(principal.accountId);
    const live: IdeaLive | undefined =
      stream || own
        ? {
            stream,
            onStage: (stage) => {
              job.stage = stage;
              started();
            },
            onConcept: (text) => void (job.text = text),
          }
        : undefined;
    const work = run(live, own).then(
      (result) => {
        job.result = result;
        job.stage = "done";
        job.finishedAt = Date.now();
      },
      (error: unknown) => {
        const code = (error as { code?: unknown }).code;
        job.error = { code: typeof code === "string" ? code : "failed", message: error instanceof Error ? error.message : failed };
        job.failure = error;
        job.stage = "failed";
        job.finishedAt = Date.now();
        if (typeof code !== "string") console.error(`job ${jobId}:`, brief(error));
        // Calls nobody will wait for any more.
        for (const step of job.steps?.values() ?? []) clearTimeout(step.timer);
        job.steps?.clear();
      },
    );
    // Without streaming there is no first stage to wait for: the job answers when done.
    await Promise.race([begun, work]);
    // The refusal as it was (a plan limit, no credits, busy...), so the request answers with its own status.
    if (job.failure) throw job.failure;
    this.ideaJobs.set(jobId, job);
    return ownPlan ? { jobId, own: ownPlan } : { jobId };
  }

  /** Model calls of one idea, answered by the app on the creator's own Claude plan (`answerIdeaStep`). */
  private ownAsk(job: IdeaJob): OwnAsk {
    const steps = new Map<string, OwnStep>();
    job.steps = steps;
    return (system, user, schema) =>
      new Promise((done, fail) => {
        const id = randomUUID();
        const timer = setTimeout(() => {
          steps.delete(id);
          fail(new SessionError("own_timeout", "Claude Code on this computer did not answer in time"));
        }, OWN_STEP_MS);
        steps.set(id, { system, user, schema, done, fail, timer });
      });
  }

  /**
   * The app's answer to one model call of an idea on the creator's own
   * account: the JSON Claude Code wrote, or why it could not (the plan's
   * limit, Claude Code missing or signed out).
   */
  async answerIdeaStep(principal: Principal, jobId: string, stepId: string, body: Record<string, unknown>) {
    const job = this.ideaJobs.get(jobId);
    if (!job || job.accountId !== principal.accountId) throw new SessionError("not_found", "no such idea job");
    const step = job.steps?.get(stepId);
    if (!step) throw new SessionError("not_found", "no such step");
    job.steps?.delete(stepId);
    clearTimeout(step.timer);
    if (body.answer && typeof body.answer === "object") step.done(body.answer);
    else {
      const code = typeof body.error === "string" && OWN_STEP_ERRORS.has(body.error) ? (body.error as "claude_limit" | "codex_limit") : "own_failed";
      const message = typeof body.message === "string" && body.message.trim() ? body.message.slice(0, 300) : "Claude Code could not write this part of the idea";
      step.fail(new SessionError(code, message));
    }
    return { ok: true };
  }

  /** Where an idea job is, for its own account only. The fields in progress pass the leak check first. */
  async ideaJob(principal: Principal, jobId: string) {
    const job = this.ideaJobs.get(jobId);
    if (!job || job.accountId !== principal.accountId) throw new SessionError("not_found", "no such idea job");
    let partial = job.stage === "done" || job.stage === "failed" ? {} : partialFields(job.text);
    // A fresh guard per look: it records nothing; the finished idea is checked (and recorded) as usual.
    if (Object.keys(partial).length > 0 && (await new SessionGuard(serverDetector([SYSTEM])).check("idea", Object.values(partial).join("\n")))) partial = {};
    return {
      stage: job.stage,
      seconds: Math.round(((job.finishedAt ?? Date.now()) - job.startedAt) / 1000),
      partial,
      ...(job.result ? { idea: job.result } : {}),
      ...(job.error ? { error: job.error } : {}),
      // What the app must run on the creator's own Claude plan: only on an own-account job, only for its owner.
      ...(job.steps ? { own: job.ownPlan ?? "claude", steps: [...job.steps].map(([id, step]) => ({ id, system: step.system, user: step.user, schema: step.schema })) } : {}),
    };
  }

  async newIdea(principal: Principal, rawTheme: unknown, rawLanguage?: unknown, live?: IdeaLive, own?: OwnAsk, rawAudience?: unknown) {
    if (!own && !this.options.createMessage) throw new SessionError("not_configured", "the agent is not configured on this server");
    // One idea at a time per account: parallel requests cannot all pass the free count (F5.11).
    if (this.ideasRunning.has(principal.accountId)) throw new SessionError("busy", "an idea is already being written for this account");
    this.ideasRunning.add(principal.accountId);
    try {
      const theme = typeof rawTheme === "string" ? rawTheme : undefined;
      return await this.writeIdea(principal, (source) => newIdea(source, theme, languageOf(rawLanguage), live, audienceOf(rawAudience)), null, own);
    } finally {
      this.ideasRunning.delete(principal.accountId);
    }
  }

  /**
   * Improves one of the account's ideas where it scored weakest and scores
   * the result blind. The new idea is saved next to the old one, pointing to it.
   */
  async reviseIdea(principal: Principal, id: string, rawFocus: unknown, rawLanguage?: unknown, live?: IdeaLive, rawChange?: unknown, own?: OwnAsk, rawAudience?: unknown) {
    if (!own && !this.options.createMessage) throw new SessionError("not_configured", "the agent is not configured on this server");
    if (this.ideasRunning.has(principal.accountId)) throw new SessionError("busy", "an idea is already being written for this account");
    this.ideasRunning.add(principal.accountId);
    try {
      const previous = await new IdeaStore(this.options.db).one(principal.accountId, id);
      if (!previous) throw new SessionError("not_found", "no such idea");
      // A change the creator asks for (what they want) has more room than an automatic improvement (what we think).
      const change = typeof rawChange === "string" && rawChange.trim() ? rawChange.trim().slice(0, 1000) : undefined;
      const limit = change ? MAX_EDITS : MAX_REVISIONS;
      if (previous.revisions >= limit) throw new SessionError("review_limit", `this idea already has ${limit} versions; a new idea is a better use of your credits`);
      const focus = typeof rawFocus === "string" ? rawFocus : undefined;
      const made = await this.writeIdea(principal, (source) => reviseIdea(source, previous, focus, languageOf(rawLanguage), live, change, audienceOf(rawAudience)), id, own);
      return { ...made, revisionOf: id, previousTotal: previous.total };
    } finally {
      this.ideasRunning.delete(principal.accountId);
    }
  }

  private async writeIdea(
    principal: Principal,
    make: (source: IdeaSource) => Promise<ScoredIdea & { costUsd: number; model: string; tokens: Tokens; changes?: string }>,
    revisionOf: string | null = null,
    own?: OwnAsk,
  ) {
    await this.checkStanding(principal.accountId);
    // On the creator's own Claude plan nothing is spent on ours: no cap, no credit, no free idea used.
    let allowance: { free: boolean; machine: string | null } = { free: false, machine: null };
    if (!own) {
      if ((await this.spentUsd()) >= this.options.spendCapUsd) throw new SessionError("spend_cap", "the testing spend cap was reached");
      await this.checkLimits(principal.accountId);
      if (this.options.entitlements) allowance = await this.options.entitlements.ideaAllowance(principal.accountId, principal.deviceId);
      // A free-plan idea is on us; any other is paid from the credits.
      if (!allowance.free) await this.checkCredit(principal.accountId);
    }
    const scored = await make(own ? { own } : this.queued(principal.accountId));
    await this.usage.record(principal.accountId, { kind: "idea", model: scored.model, tokens: scored.tokens, costUsd: scored.costUsd });
    if (!own && !allowance.free) await this.options.wallet?.charge(principal.accountId, scored.costUsd, { kind: "idea" });
    const store = new IdeaStore(this.options.db);
    const guard = new SessionGuard(serverDetector([SYSTEM]), (leak) => this.recordLeak(leak, { accountId: principal.accountId }));
    if (await guard.check("idea", stringsOf({ idea: scored.idea, reasons: scored.criteria.map((c) => c.reason), changes: scored.changes ?? "" }))) {
      // Kept only for the spend total; never listed.
      await store.withhold(principal.accountId, scored.costUsd, allowance);
      throw new SessionError("blocked", "this idea was withheld because it repeated PilotBlox's private instructions");
    }
    const id = await store.save(principal.accountId, scored, allowance, revisionOf ? { of: revisionOf, changes: scored.changes ?? "" } : null);
    const { costUsd: _cost, model: _model, tokens: _tokens, ...shown } = scored;
    void _cost, _model, _tokens;
    return { id, ...shown };
  }

  /**
   * One icon or thumbnail for the creator's game, charged from the credits
   * (cost plus margin), or, with `own: "codex"`, only the request for Codex to
   * make it on the creator's own ChatGPT plan. The image comes back as base64; the app saves it in
   * the project. One at a time per account.
   */
  async newImage(principal: Principal, raw: Record<string, unknown>) {
    const brief = readBrief(raw);
    if (!brief) throw new SessionError("invalid_image", "say which image (icon or thumbnail) and what the game is");
    // On the creator's own ChatGPT plan the app runs Codex with this request; nothing is charged.
    if (raw.own === "codex") {
      await this.checkStanding(principal.accountId);
      return { kind: brief.kind, size: IMAGE_SIZE[brief.kind], prompt: codexImagePrompt(brief) };
    }
    const generate = this.options.generateImage;
    if (!generate) throw new SessionError("not_configured", "image generation is not configured on this server");
    if (this.imagesRunning.has(principal.accountId)) throw new SessionError("busy", "an image is already being made for this account");
    this.imagesRunning.add(principal.accountId);
    try {
      if ((await this.spentUsd()) >= this.options.spendCapUsd) throw new SessionError("spend_cap", "the testing spend cap was reached");
      await this.checkStanding(principal.accountId);
      await this.checkLimits(principal.accountId);
      await this.checkCredit(principal.accountId);
      const model = this.options.imageModel ?? "gpt-image-2.5-flare";
      let result;
      try {
        result = await generate({ model, prompt: imagePrompt(brief), size: IMAGE_SIZE[brief.kind], quality: "medium" });
      } catch (error) {
        if ((error as { refused?: boolean }).refused) throw new SessionError("image_refused", "the image model refused this description; describe the scene differently");
        if ((error as { unavailable?: boolean }).unavailable) {
          console.error(`images: the image model is unavailable: ${(error as Error).message}`);
          throw new SessionError("not_configured", "image generation is not available right now; try again later");
        }
        throw error;
      }
      const prices = this.options.imagePrices ?? { inputPerM: 5, outputPerM: 30, fallbackUsd: 0.06 };
      const costUsd = imageCost(result.usage, prices);
      const tokens = { input: result.usage?.inputTokens ?? 0, output: result.usage?.outputTokens ?? 0, cacheWrite: 0, cacheRead: 0 };
      await this.usage.record(principal.accountId, { kind: "image", model, tokens, costUsd });
      await this.options.wallet?.charge(principal.accountId, costUsd, { kind: "image" });
      return { kind: brief.kind, size: IMAGE_SIZE[brief.kind], png: result.b64, priceUsd: usd(priceMicros(costUsd)) };
    } finally {
      this.imagesRunning.delete(principal.accountId);
    }
  }

  /** The creator's caps and what was spent today and this month. */
  async usageSummary(principal: Principal) {
    return this.usage.summary(principal.accountId);
  }

  async setLimits(principal: Principal, raw: unknown) {
    const limits = validateLimits(raw);
    if (typeof limits === "string") throw new SessionError("invalid_limits", limits);
    await this.usage.setLimits(principal.accountId, limits);
    return this.usage.summary(principal.accountId);
  }

  async ideas(principal: Principal) {
    return new IdeaStore(this.options.db).list(principal.accountId);
  }

  /** Waits for a running session to end (tests, shutdown). */
  async settled(id: string): Promise<void> {
    await this.running.get(id)?.done;
  }

  async stop(principal: Principal, id: string): Promise<void> {
    await this.owned(principal, id);
    const entry = this.running.get(id) ?? this.ownRunning.get(id);
    if (entry) entry.stop = true;
    // An own-account run hears the stop with its next report; if its app went away (closed or
    // restarted mid-run) no report comes, so a run silent for a minute ends now.
    const silent = await this.options.db.query(
      "UPDATE agent_sessions SET status = 'stopped', updated_at = now() WHERE id = $1 AND status = 'running' AND run->>'mode' = 'own' AND coalesce((run->>'reportedAt')::float8, 0) < $2 RETURNING id",
      [id, Date.now() - OWN_STOP_SILENT_MS],
    );
    if (silent.length > 0) this.ownRunning.delete(id);
    else if (!entry) await this.options.db.query("UPDATE agent_sessions SET status = 'stopped', updated_at = now() WHERE id = $1 AND status IN ('running', 'waiting_tool', 'waiting_approval', 'paused')", [id]);
  }

  private async owned(principal: Principal, id: string) {
    if (!/^[0-9a-f-]{36}$/.test(id)) throw new SessionError("not_found", "no such session");
    const rows = await this.options.db.query("SELECT 1 FROM agent_sessions WHERE id = $1 AND account_id = $2", [id, principal.accountId]);
    if (rows.length === 0) throw new SessionError("not_found", "no such session");
  }

  async progress(principal: Principal, id: string): Promise<Progress> {
    await this.owned(principal, id);
    // A run on the creator's own account whose app went away (closed, updated) ends as failed
    // here too, so whatever waits on it (the roadmap queue) moves on instead of waiting forever.
    await this.closeSilentOwn(principal.deviceId);
    const [row] = await this.options.db.query<{ id: string; task: string; status: SessionStatus; run: Record<string, unknown>; created_at: Date }>(
      "SELECT id, task, status, run, created_at, project_id FROM agent_sessions WHERE id = $1",
      [id],
    );
    return toProgress(row, await this.stepPaths(id), await this.chargedFor([id]));
  }

  async list(principal: Principal): Promise<Progress[]> {
    await this.closeSilentOwn(principal.deviceId);
    const rows = await this.options.db.query<{ id: string; task: string; status: SessionStatus; run: Record<string, unknown>; created_at: Date }>(
      "SELECT id, task, status, run, created_at, project_id FROM agent_sessions WHERE account_id = $1 ORDER BY created_at DESC LIMIT 50",
      [principal.accountId],
    );
    const charged = await this.chargedFor(rows.map((row) => row.id));
    return rows.map((row) => toProgress(row, [], charged));
  }

  /** What the wallet charged each session; null map when credits are not charged. */
  private async chargedFor(ids: string[]): Promise<Map<string, number> | null> {
    return this.options.wallet?.enforced ? this.options.wallet.charged(ids) : null;
  }

  /** The file path each tool call touched, in order, from the model's tool calls. */
  private async stepPaths(id: string): Promise<(string | undefined)[]> {
    const rows = await this.options.db.query<{ content: unknown }>("SELECT content FROM agent_messages WHERE session_id = $1 AND role = 'assistant' ORDER BY seq", [id]);
    const paths: (string | undefined)[] = [];
    for (const row of rows) {
      if (!Array.isArray(row.content)) continue;
      for (const block of row.content as { type?: string; input?: { path?: unknown } }[]) {
        if (block.type === "tool_use") paths.push(typeof block.input?.path === "string" ? block.input.path.slice(0, 200) : undefined);
      }
    }
    return paths;
  }
}

function toProgress(
  row: { id: string; task: string; status: SessionStatus; run: Record<string, unknown>; created_at: Date; project_id?: string | null },
  paths: (string | undefined)[],
  charged: Map<string, number> | null = null,
): Progress {
  const run = (row.run ?? {}) as Partial<Omit<AgentRun, "toolCalls">> & { mode?: string; provider?: string; toolCalls?: { name: string; ok: boolean; code?: string; path?: string }[] };
  return {
    id: row.id,
    task: row.task,
    status: row.status,
    iterations: run.iterations ?? 0,
    priceUsd: priceUsd(run.costUsd ?? 0),
    // A blocked call's path is not shown: it could carry what the guard stopped (F5.11).
    steps: (run.toolCalls ?? []).map((call, i) => ({ tool: call.name, path: call.code === "blocked" ? undefined : (paths[i] ?? call.path), ok: call.ok, code: call.code })),
    finalText: run.finalText ?? "",
    stopCode: stopCodeOf(run),
    chargedUsd: charged ? usd(charged.get(row.id) ?? 0) : null,
    projectId: row.project_id ?? null,
    own: run.mode === "own",
    ...(run.mode === "own" ? { provider: run.provider === "codex" ? ("codex" as const) : ("claude" as const) } : {}),
    createdAt: new Date(row.created_at).toISOString(),
  };
}

function stopCodeOf(run: Partial<AgentRun>): Progress["stopCode"] {
  if (run.outcome === "budget") return "session_limit";
  if (run.outcome === "max_iterations") return "max_iterations";
  if (run.outcome === "limit" && (run.limit === "claude_limit" || run.limit === "codex_limit")) return run.limit;
  if (run.outcome === "limit" && (run.limit === "daily_limit" || run.limit === "monthly_limit" || run.limit === "no_credits")) return run.limit;
  return undefined;
}

/** Whether a `read_file` of default.project.json shows a Rojo project (a JSON object with a `tree`). */
export function isRojoProject(result: ToolResult): boolean {
  if (!result.ok) return false;
  const content = (result.output as { content?: unknown }).content;
  if (typeof content !== "string") return false;
  try {
    const project = JSON.parse(content) as { tree?: unknown };
    return typeof project === "object" && project !== null && typeof project.tree === "object" && project.tree !== null;
  } catch {
    return false;
  }
}
