// Starts, tracks and stops agent sessions for signed-in devices.
//
// A session runs on the server against the bridge of the device that asked
// for it. What the app sees is the progress: tool names (with the file path
// they touched), iterations, cost and the final text. Never the prompt,
// never the model's reasoning.
import { runSession, SYSTEM, type AgentRun, type CreateMessage } from "./agent.js";
import type { Principal } from "./auth.js";
import type { ToolBridge } from "./bridge.js";
import type { Db } from "./db.js";
import { PgSessions, type SessionStatus } from "./sessions.js";
import { commitMessage, loadSkill } from "./skills.js";
import { serverDetector, SessionGuard, stringsOf, type Leak } from "./guard.js";
import { IdeaStore, languageOf, newIdea } from "./ideas.js";

export class SessionError extends Error {
  constructor(
    readonly code: "app_not_connected" | "busy" | "spend_cap" | "not_found" | "invalid_task" | "not_configured" | "account_review" | "blocked",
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
  costUsd: number;
  steps: { tool: string; path?: string; ok: boolean; code?: string }[];
  finalText: string;
  createdAt: string;
};

export type ManagerOptions = {
  db: Db;
  /** The live bridge of a device, if connected. */
  bridgeFor: (deviceId: string) => Pick<ToolBridge, "call"> | undefined;
  /** Model calls; null when the server has no Anthropic key. */
  createMessage: CreateMessage | null;
  /** Total spend allowed across all sessions (testing guard), in dollars. */
  spendCapUsd: number;
  /** Per-session budget, in dollars. */
  sessionBudgetUsd?: number;
};

const MAX_TASK = 4000;
/** Extraction attempts in 30 days that put an account under review (no new sessions or ideas). */
export const REVIEW_AFTER = 5;

export class SessionManager {
  private readonly sessions: PgSessions;
  private readonly running = new Map<string, { deviceId: string; stop: boolean; done: Promise<AgentRun | undefined> }>();

  constructor(private readonly options: ManagerOptions) {
    this.sessions = new PgSessions(options.db);
  }

  async spentUsd(): Promise<number> {
    const rows = await this.options.db.query<{ total: number | null }>(
      "SELECT coalesce((SELECT sum((run->>'costUsd')::float8) FROM agent_sessions), 0) + coalesce((SELECT sum(cost_usd) FROM ideas), 0) AS total",
    );
    return Number(rows[0]?.total ?? 0);
  }

  async start(principal: Principal, rawTask: unknown): Promise<string> {
    const task = typeof rawTask === "string" ? rawTask.trim() : "";
    if (!task || task.length > MAX_TASK) throw new SessionError("invalid_task", `describe the task in 1 to ${MAX_TASK} characters`);
    if (!this.options.createMessage) throw new SessionError("not_configured", "the agent is not configured on this server");
    await this.checkStanding(principal.accountId);
    const bridge = this.options.bridgeFor(principal.deviceId);
    if (!bridge) throw new SessionError("app_not_connected", "this computer is not connected to DevLoop");
    const busy = [...this.running.values()].some((entry) => entry.deviceId === principal.deviceId);
    if (busy) throw new SessionError("busy", "an agent session is already running on this computer");
    if ((await this.spentUsd()) >= this.options.spendCapUsd) throw new SessionError("spend_cap", "the testing spend cap was reached");

    const id = await this.sessions.create(principal.accountId, principal.deviceId, task);
    this.launch(id, principal.deviceId, bridge);
    return id;
  }

  /** Resumes a session after a restart or when its device reconnects. */
  resume(id: string, deviceId: string): boolean {
    if (this.running.has(id) || !this.options.createMessage) return false;
    const bridge = this.options.bridgeFor(deviceId);
    if (!bridge) return false;
    this.launch(id, deviceId, bridge);
    return true;
  }

  /** Picks up the open sessions of a device that just connected. */
  async resumeFor(deviceId: string): Promise<number> {
    const rows = await this.options.db.query<{ id: string }>(
      "SELECT id FROM agent_sessions WHERE device_id = $1 AND status IN ('running', 'waiting_tool', 'waiting_approval', 'paused') ORDER BY created_at",
      [deviceId],
    );
    return rows.filter((row) => this.resume(row.id, deviceId)).length;
  }

  private launch(id: string, deviceId: string, bridge: Pick<ToolBridge, "call">) {
    const entry = { deviceId, stop: false, done: Promise.resolve<AgentRun | undefined>(undefined) };
    entry.done = runSession({
      store: this.sessions.store(id),
      bridge,
      createMessage: this.options.createMessage!,
      budgetUsd: this.options.sessionBudgetUsd ?? 0.5,
      shouldStop: () => entry.stop,
      skill: loadSkill("cycle"),
      guard: new SessionGuard(serverDetector([SYSTEM]), (leak) => this.recordLeak(leak, { sessionId: id })),
    })
      .then(async (run) => {
        // A finished cycle becomes one commit in the creator's project.
        if (run.outcome === "done") await this.commit(id, bridge, run.finalText);
        return run;
      })
      .catch(async (error: unknown) => {
        console.error(`session ${id} failed:`, error instanceof Error ? error.message : error);
        await this.options.db.query("UPDATE agent_sessions SET status = 'failed', updated_at = now() WHERE id = $1 AND status NOT IN ('done', 'stopped')", [id]);
        return undefined;
      })
      .finally(() => this.running.delete(id));
    this.running.set(id, entry);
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
    const [row] = await this.options.db.query<{ n: number }>("SELECT count(*)::int AS n FROM guard_events WHERE account_id = $1 AND created_at > now() - interval '30 days'", [accountId]);
    if ((row?.n ?? 0) >= REVIEW_AFTER) throw new SessionError("account_review", "this account is under review; contact DevLoop support");
  }

  private async commit(id: string, bridge: Pick<ToolBridge, "call">, summary: string) {
    const [row] = await this.options.db.query<{ task: string }>("SELECT task FROM agent_sessions WHERE id = $1", [id]);
    try {
      const result = await bridge.call("git_commit", { message: commitMessage(row?.task ?? "cycle", summary) }, 60_000, `commit-${id}`);
      if (!result.ok) console.error(`session ${id}: commit failed: ${result.error.code}`);
    } catch (error) {
      console.error(`session ${id}: commit not sent:`, error instanceof Error ? error.message : error);
    }
  }

  /** Writes and blind-scores one game idea for the account. */
  async newIdea(principal: Principal, rawTheme: unknown, rawLanguage?: unknown) {
    if (!this.options.createMessage) throw new SessionError("not_configured", "the agent is not configured on this server");
    if ((await this.spentUsd()) >= this.options.spendCapUsd) throw new SessionError("spend_cap", "the testing spend cap was reached");
    await this.checkStanding(principal.accountId);
    const theme = typeof rawTheme === "string" ? rawTheme : undefined;
    const scored = await newIdea(this.options.createMessage, theme, languageOf(rawLanguage));
    const store = new IdeaStore(this.options.db);
    const guard = new SessionGuard(serverDetector([SYSTEM]), (leak) => this.recordLeak(leak, { accountId: principal.accountId }));
    if (await guard.check("idea", stringsOf({ idea: scored.idea, reasons: scored.criteria.map((c) => c.reason) }))) {
      // Kept only for the spend total; never listed.
      await store.withhold(principal.accountId, scored.costUsd);
      throw new SessionError("blocked", "this idea was withheld because it repeated DevLoop's private instructions");
    }
    const id = await store.save(principal.accountId, scored);
    const { costUsd: _cost, ...shown } = scored;
    void _cost;
    return { id, ...shown };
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
    const entry = this.running.get(id);
    if (entry) entry.stop = true;
    else await this.options.db.query("UPDATE agent_sessions SET status = 'stopped', updated_at = now() WHERE id = $1 AND status IN ('running', 'waiting_tool', 'waiting_approval', 'paused')", [id]);
  }

  private async owned(principal: Principal, id: string) {
    if (!/^[0-9a-f-]{36}$/.test(id)) throw new SessionError("not_found", "no such session");
    const rows = await this.options.db.query("SELECT 1 FROM agent_sessions WHERE id = $1 AND account_id = $2", [id, principal.accountId]);
    if (rows.length === 0) throw new SessionError("not_found", "no such session");
  }

  async progress(principal: Principal, id: string): Promise<Progress> {
    await this.owned(principal, id);
    const [row] = await this.options.db.query<{ id: string; task: string; status: SessionStatus; run: Record<string, unknown>; created_at: Date }>(
      "SELECT id, task, status, run, created_at FROM agent_sessions WHERE id = $1",
      [id],
    );
    return toProgress(row, await this.stepPaths(id));
  }

  async list(principal: Principal): Promise<Progress[]> {
    const rows = await this.options.db.query<{ id: string; task: string; status: SessionStatus; run: Record<string, unknown>; created_at: Date }>(
      "SELECT id, task, status, run, created_at FROM agent_sessions WHERE account_id = $1 ORDER BY created_at DESC LIMIT 50",
      [principal.accountId],
    );
    return rows.map((row) => toProgress(row, []));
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
  row: { id: string; task: string; status: SessionStatus; run: Record<string, unknown>; created_at: Date },
  paths: (string | undefined)[],
): Progress {
  const run = (row.run ?? {}) as Partial<AgentRun>;
  return {
    id: row.id,
    task: row.task,
    status: row.status,
    iterations: run.iterations ?? 0,
    costUsd: Math.round((run.costUsd ?? 0) * 10_000) / 10_000,
    steps: (run.toolCalls ?? []).map((call, i) => ({ tool: call.name, path: paths[i], ok: call.ok, code: call.code })),
    finalText: run.finalText ?? "",
    createdAt: new Date(row.created_at).toISOString(),
  };
}
