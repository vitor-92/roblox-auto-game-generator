// Autonomous mode (F2.14): the agent runs cycles in a row on one game,
// choosing each task itself, until one of the creator's limits stops it:
//
// - the number of cycles in a row without a human (1 to 10, chosen per run);
// - the daily and monthly spending caps (usage.ts) and each cycle's own cap;
// - a cycle that does not finish ("done") stops the run;
// - the checks getting worse than before the run (more failed steps) stops it.
//
// Factory default: nothing goes live and nothing is spent without approval.
// Approval tools still wait for the creator's click in the app; unattended,
// they time out as declined. Each finished cycle is one commit in the
// creator's project, so the daily summary can undo any of them.
import type { Principal } from "./auth.js";
import type { ToolBridge, ToolResult } from "./bridge.js";
import type { Db } from "./db.js";
import { SessionError, type SessionManager } from "./manager.js";
import { PlanError } from "./plans.js";
import type { Usage } from "./usage.js";
import { brief } from "./retention.js";
import { priceUsd } from "./wallet.js";

export const MAX_CYCLES = 10;

export function autonomousTask(seq: number, max: number): string {
  return `Autonomous cycle ${seq} of ${max}: choose the most important task yourself and do it. Keep the change small enough to finish and check in this cycle.`;
}

export type StopReason =
  | "max_cycles"
  | "stopped_by_creator"
  | "checks_worse"
  | "cycle_not_done"
  | "app_not_connected"
  | "unknown_project"
  | "daily_limit"
  | "monthly_limit"
  | "no_credits"
  | "busy"
  | "plan_required"
  | "error";

/** Failed steps in a `run_checks` result; null when the checks could not run. */
export function failedSteps(result: ToolResult): number | null {
  if (!result.ok) return null;
  const steps = (result.output as { steps?: { outcome?: string }[] }).steps;
  return Array.isArray(steps) ? steps.filter((s) => s?.outcome === "failed").length : null;
}

export function validateStart(raw: unknown): { projectId: string; projectName: string; maxCycles: number } | string {
  if (!raw || typeof raw !== "object") return "send projectId, projectName and maxCycles";
  const v = raw as Record<string, unknown>;
  if (typeof v.projectId !== "string" || !/^[0-9a-f]{16,64}$/.test(v.projectId)) return "projectId must be the app's project id";
  if (typeof v.projectName !== "string" || !v.projectName.trim() || v.projectName.length > 100) return "projectName must have 1 to 100 characters";
  if (typeof v.maxCycles !== "number" || !Number.isInteger(v.maxCycles) || v.maxCycles < 1 || v.maxCycles > MAX_CYCLES) return `maxCycles must be 1 to ${MAX_CYCLES}`;
  return { projectId: v.projectId, projectName: v.projectName.trim(), maxCycles: v.maxCycles };
}

export type AutonomyDeps = {
  db: Db;
  manager: Pick<SessionManager, "start" | "settled" | "stop">;
  usage: Pick<Usage, "blocker">;
  bridgeFor: (deviceId: string) => Pick<ToolBridge, "call"> | undefined;
};

export class Autonomy {
  /** Runs going on in this process, with their stop flag and current session. */
  private readonly live = new Map<string, { deviceId: string; stop: boolean; session?: string; done: Promise<void> }>();

  constructor(private readonly deps: AutonomyDeps) {}

  async start(principal: Principal, raw: unknown): Promise<string> {
    const input = validateStart(raw);
    if (typeof input === "string") throw new SessionError("invalid_task", input);
    if ([...this.live.values()].some((e) => e.deviceId === principal.deviceId)) throw new SessionError("busy", "an autonomous run is already going on this computer");
    if (!this.deps.bridgeFor(principal.deviceId)) throw new SessionError("app_not_connected", "this computer is not connected to PilotBlox");
    const blocker = await this.deps.usage.blocker(principal.accountId);
    if (blocker) throw new SessionError(blocker, "a spending limit was reached");
    const [row] = await this.deps.db.query<{ id: string }>(
      "INSERT INTO autonomy_runs (account_id, device_id, project_id, project_name, max_cycles, status) VALUES ($1, $2, $3, $4, $5, 'running') RETURNING id",
      [principal.accountId, principal.deviceId, input.projectId, input.projectName, input.maxCycles],
    );
    const entry: { deviceId: string; stop: boolean; session?: string; done: Promise<void> } = { deviceId: principal.deviceId, stop: false, done: Promise.resolve() };
    entry.done = this.loop(row.id, principal, input.projectId, input.maxCycles, entry)
      .catch(async (error: unknown) => {
        console.error(`autonomy ${row.id}:`, brief(error));
        await this.finish(row.id, "error");
      })
      .finally(() => this.live.delete(row.id));
    this.live.set(row.id, entry);
    return row.id;
  }

  /** The creator pressed stop: the current cycle stops and no new one starts. */
  async stop(principal: Principal, id: string): Promise<void> {
    const rows = await this.deps.db.query("SELECT 1 FROM autonomy_runs WHERE id = $1 AND account_id = $2", [id, principal.accountId]);
    if (rows.length === 0) throw new SessionError("not_found", "no such run");
    const entry = this.live.get(id);
    if (!entry) return;
    entry.stop = true;
    if (entry.session) await this.deps.manager.stop(principal, entry.session).catch(() => undefined);
  }

  /** Waits for a run to end (tests, shutdown). */
  async settled(id: string): Promise<void> {
    await this.live.get(id)?.done;
  }

  /** The account's latest runs with their cycles: the daily summary in the app. */
  async list(principal: Principal) {
    const runs = await this.deps.db.query<{
      id: string;
      project_id: string;
      project_name: string;
      max_cycles: number;
      status: string;
      stop_reason: string | null;
      created_at: Date;
    }>("SELECT id, project_id, project_name, max_cycles, status, stop_reason, created_at FROM autonomy_runs WHERE account_id = $1 ORDER BY created_at DESC LIMIT 20", [principal.accountId]);
    const out = [];
    for (const run of runs) {
      const cycles = await this.deps.db.query<{ seq: number; session_id: string | null; outcome: string | null; run: Record<string, any> | null }>(
        "SELECT c.seq, c.session_id, c.outcome, s.run FROM autonomy_cycles c LEFT JOIN agent_sessions s ON s.id = c.session_id WHERE c.run_id = $1 ORDER BY c.seq",
        [run.id],
      );
      out.push({
        id: run.id,
        projectId: run.project_id,
        projectName: run.project_name,
        maxCycles: run.max_cycles,
        status: run.status,
        stopReason: run.stop_reason,
        createdAt: new Date(run.created_at).toISOString(),
        cycles: cycles.map((c) => ({
          seq: c.seq,
          sessionId: c.session_id,
          outcome: c.outcome,
          summary: String(c.run?.finalText ?? "").slice(0, 600),
          priceUsd: priceUsd(Number(c.run?.costUsd ?? 0)),
          commit: c.run?.commit ?? null,
        })),
      });
    }
    return out;
  }

  private async finish(id: string, reason: StopReason) {
    const status = reason === "max_cycles" ? "done" : "stopped";
    await this.deps.db.query("UPDATE autonomy_runs SET status = $2, stop_reason = $3, updated_at = now() WHERE id = $1 AND status = 'running'", [id, status, reason]);
  }

  private async checks(bridge: Pick<ToolBridge, "call">, id: string, label: string): Promise<number | null> {
    return failedSteps(await bridge.call("run_checks", {}, 180_000, `autonomy-${id}-${label}`));
  }

  private async loop(id: string, principal: Principal, projectId: string, maxCycles: number, entry: { stop: boolean; session?: string }) {
    const bridgeNow = () => this.deps.bridgeFor(principal.deviceId);
    let bridge = bridgeNow();
    if (!bridge) return this.finish(id, "app_not_connected");
    const opened = await bridge.call("select_project", { projectId }, 30_000, `autonomy-${id}-open`);
    if (!opened.ok) return this.finish(id, opened.error.code === "unknown_project" ? "unknown_project" : "error");
    const baseline = await this.checks(bridge, id, "before");
    await this.deps.db.query("UPDATE autonomy_runs SET baseline_failures = $2 WHERE id = $1", [id, baseline]);

    for (let seq = 1; seq <= maxCycles; seq++) {
      if (entry.stop) return this.finish(id, "stopped_by_creator");
      const blocker = await this.deps.usage.blocker(principal.accountId);
      if (blocker) return this.finish(id, blocker);
      bridge = bridgeNow();
      if (!bridge) return this.finish(id, "app_not_connected");

      let sessionId: string;
      try {
        sessionId = await this.deps.manager.start(principal, autonomousTask(seq, maxCycles), projectId);
      } catch (error) {
        if (error instanceof SessionError && ["app_not_connected", "busy", "daily_limit", "monthly_limit", "no_credits"].includes(error.code)) return this.finish(id, error.code as StopReason);
        if (error instanceof PlanError) return this.finish(id, "plan_required");
        throw error;
      }
      entry.session = sessionId;
      await this.deps.manager.settled(sessionId);
      entry.session = undefined;
      const [session] = await this.deps.db.query<{ status: string; run: Record<string, unknown> }>("SELECT status, run FROM agent_sessions WHERE id = $1", [sessionId]);
      const outcome = String(session?.run?.outcome ?? session?.status ?? "unknown");
      await this.deps.db.query("INSERT INTO autonomy_cycles (run_id, seq, session_id, outcome) VALUES ($1, $2, $3, $4)", [id, seq, sessionId, outcome]);
      if (entry.stop) return this.finish(id, "stopped_by_creator");
      if (outcome !== "done") return this.finish(id, "cycle_not_done");

      bridge = bridgeNow();
      if (!bridge) return this.finish(id, "app_not_connected");
      const failures = await this.checks(bridge, id, `after-${seq}`);
      await this.deps.db.query("UPDATE autonomy_cycles SET failures_after = $3 WHERE run_id = $1 AND seq = $2", [id, seq, failures]);
      if (baseline !== null && (failures === null || failures > baseline)) return this.finish(id, "checks_worse");
    }
    return this.finish(id, "max_cycles");
  }
}
