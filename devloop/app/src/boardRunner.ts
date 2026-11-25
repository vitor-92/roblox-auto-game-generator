// Runs the improvement board's cards, one after another, and the board's
// check. One runner for the whole app (one agent run at a time), alive while
// the app is (in the tray too), so a scheduled run does not need the Grow
// screen open. Every board change re-reads the file first: the agent may have
// added cards to it during the run.
import {
  autonomousTask,
  routineTask,
  withAutonomy,
  type LocalAutonomy,
  type LocalCycle,
  type Routine,
  BOARD_FILE,
  checkTask,
  cardTask,
  emptyBoard,
  finishCard,
  LIMIT_CODES,
  outcomeOf,
  parseBoard,
  releaseStale,
  serializeBoard,
  setRunId,
  startCard,
  type Board,
  type RunContext,
} from "./board";
import { core, type SessionProgress, type SessionStatus } from "./core";

const OPEN: SessionStatus[] = ["queued", "running", "waiting_tool", "waiting_approval", "paused"];
const POLL_MS = 3000;

/** Reads the game's board (an empty one when there is none). */
export async function loadBoard(path: string): Promise<{ board: Board; hash: string | null }> {
  const file = await core.readProjectFile(path, BOARD_FILE).catch(() => null);
  return { board: parseBoard(file?.text ?? null), hash: file?.hash ?? null };
}

/**
 * Reads, changes and writes the board, again from the start if the file
 * changed in between. The board stays out of git: the first write adds it
 * to the game's .gitignore.
 */
export async function changeBoard(path: string, change: (board: Board) => Board): Promise<Board> {
  for (let attempt = 0; ; attempt++) {
    const { board, hash } = await loadBoard(path);
    const next = change(board);
    try {
      await core.writeProjectFile(path, BOARD_FILE, serializeBoard(next), hash);
      if (!hash) await ignoreBoard(path);
      return next;
    } catch (error) {
      if (attempt >= 2) throw error;
    }
  }
}

async function ignoreBoard(path: string) {
  const file = await core.readProjectFile(path, ".gitignore").catch(() => null);
  const text = file?.text ?? "";
  if (text.split(/\r?\n/).some((line) => line.trim() === BOARD_FILE || line.trim() === `/${BOARD_FILE}`)) return;
  const next = `${text}${text && !text.endsWith("\n") ? "\n" : ""}# PilotBlox improvement board (kept out of git so undoing a card never conflicts)\n/${BOARD_FILE}\n`;
  await core.writeProjectFile(path, ".gitignore", next, file?.hash ?? null).catch(() => undefined);
}

/** A live publish: finished cards up to now are in players' hands. Only for a game that has a board. */
export async function noteLivePublish(path: string, now = new Date()): Promise<void> {
  const { hash } = await loadBoard(path);
  if (hash) await changeBoard(path, (b) => ({ ...b, lastLivePublish: now.toISOString() }));
}

export type RunnerState = {
  /** The game being worked on, when a run is on. */
  path: string | null;
  /** Cards of the board, its check, local autonomous cycles, or a local scheduled routine. */
  kind: "cards" | "check" | "autonomy" | "routine" | null;
  /** Card ids left to do after the current one. */
  queue: string[];
  current: string | null;
  sessionId: string | null;
  /** Why the runner stopped last time (a limit, the agent busy...), for the screen. */
  stopped: { code: string; message: string } | null;
};

type Listener = (state: RunnerState) => void;

class BoardRunner {
  state: RunnerState = { path: null, kind: null, queue: [], current: null, sessionId: null, stopped: null };
  private listeners = new Set<Listener>();
  private stopRequested = false;

  subscribe(listener: Listener): () => void {
    this.listeners.add(listener);
    listener(this.state);
    return () => this.listeners.delete(listener);
  }

  private set(patch: Partial<RunnerState>) {
    this.state = { ...this.state, ...patch };
    for (const listener of this.listeners) listener(this.state);
  }

  get busy(): boolean {
    return this.state.kind !== null;
  }

  /** A card left "In progress" by a run nobody follows any more (the app closed) goes to Blocked. */
  async releaseIfIdle(path: string, reason: string): Promise<void> {
    if (this.state.path === path && this.busy) return;
    const { board } = await loadBoard(path);
    if (board.cards.some((c) => c.running)) await changeBoard(path, (b) => releaseStale(b, reason));
  }

  /** Refuses when another run of the agent is going on in this game (from the Build screen, say); other games may run. */
  private async agentFree(path: string): Promise<boolean> {
    const [id, list] = await Promise.all([core.projectId(path).catch(() => null), core.listSessions().catch(() => ({ sessions: [] as SessionProgress[] }))]);
    return !list.sessions.some((s) => OPEN.includes(s.status) && (id === null || s.projectId === id));
  }

  stop() {
    this.stopRequested = true;
    if (this.state.sessionId) void core.stopSession(this.state.sessionId).catch(() => undefined);
    this.set({ queue: [] });
  }

  /** Does the cards, in this order; stops at a plan or credit limit, or when asked. */
  async runCards(path: string, ids: string[], context: RunContext): Promise<void> {
    if (this.busy || ids.length === 0) return;
    if (!(await this.agentFree(path))) {
      this.set({ stopped: { code: "agent_busy", message: "" } });
      return;
    }
    this.stopRequested = false;
    this.set({ path, kind: "cards", queue: [...ids], current: null, sessionId: null, stopped: null });
    await core.setAgentProject(path).catch(() => undefined);
    try {
      while (this.state.queue.length > 0 && !this.stopRequested) {
        const [id, ...rest] = this.state.queue;
        this.set({ queue: rest, current: id, sessionId: null });
        const limit = await this.runOne(path, id, context);
        if (limit) {
          this.set({ queue: [], stopped: { code: limit, message: "" } });
          break;
        }
      }
    } finally {
      this.set({ path: null, kind: null, queue: [], current: null, sessionId: null });
    }
  }

  /** One card: lock it, run the agent, check the game, then Done or Blocked. Returns a limit code when no more cards can run now. */
  private async runOne(path: string, id: string, context: RunContext): Promise<string | null> {
    const before = await changeBoard(path, (b) => startCard(b, id));
    const card = before.cards.find((c) => c.id === id);
    if (!card) return null;
    const head = (await core.history(path, 1).catch(() => []))[0]?.id ?? null;
    let sessionId: string;
    try {
      sessionId = (await core.startSession(cardTask(card, context), "card", path)).id;
    } catch (error) {
      const code = (error as { code?: string }).code ?? "failed";
      const message = (error as { message?: string }).message ?? String(error);
      await changeBoard(path, (b) => finishCard(b, id, { kind: "blocked", reason: message, code }));
      return LIMIT_CODES.has(code) ? code : null;
    }
    this.set({ sessionId });
    await changeBoard(path, (b) => setRunId(b, id, sessionId));
    const run = await this.follow(sessionId);
    const stoppedByCreator = this.stopRequested;
    let failedChecks: string[] = [];
    let commit: { id: string; short_id: string } | undefined;
    if (run.status === "done") {
      const checks = await core.runChecks(path).catch(() => []);
      failedChecks = checks.filter((s) => s.outcome === "failed").map((s) => s.kind);
      // The run's commit lands right after it ends.
      for (let i = 0; i < 5 && !commit; i++) {
        const top = (await core.history(path, 1).catch(() => []))[0];
        if (top && top.id !== head) commit = top;
        else await new Promise((r) => setTimeout(r, 2000));
      }
    }
    const outcome = outcomeOf(run, failedChecks, stoppedByCreator);
    if (outcome.kind === "done" && commit) Object.assign(outcome, { commit: commit.id, shortId: commit.short_id });
    await changeBoard(path, (b) => finishCard(b, id, outcome));
    const code = outcome.kind === "blocked" ? outcome.code : undefined;
    return code && LIMIT_CODES.has(code) ? code : null;
  }

  /** The board's check: the agent appends cards to the backlog. */
  async runCheck(path: string, context: RunContext): Promise<void> {
    if (this.busy) return;
    if (!(await this.agentFree(path))) {
      this.set({ stopped: { code: "agent_busy", message: "" } });
      return;
    }
    this.stopRequested = false;
    this.set({ path, kind: "check", queue: [], current: null, sessionId: null, stopped: null });
    try {
      await core.setAgentProject(path).catch(() => undefined);
      const { board } = await loadBoard(path);
      // The board must exist (and be out of git) before the agent appends to it.
      if (!board.cards.length) await changeBoard(path, (b) => b);
      const sessionId = (await core.startSession(checkTask(board, context), "board_check", path)).id;
      this.set({ sessionId });
      const run = await this.follow(sessionId);
      if (run.status !== "done" && !this.stopRequested) this.set({ stopped: { code: run.stopCode ?? "failed", message: run.finalText.slice(0, 300) } });
    } catch (error) {
      this.set({ stopped: { code: (error as { code?: string }).code ?? "failed", message: (error as { message?: string }).message ?? "" } });
    } finally {
      this.set({ path: null, kind: null, sessionId: null });
    }
  }

  /** Failed check steps now, or null when the checks could not run. */
  private async failedChecks(path: string): Promise<number | null> {
    const checks = await core.runChecks(path).catch(() => null);
    return checks ? checks.filter((s) => s.outcome === "failed").length : null;
  }

  /** The commit a run made after `head`, once it lands (it comes right after the run ends). */
  private async commitAfter(path: string, head: string | null) {
    for (let i = 0; i < 5; i++) {
      const top = (await core.history(path, 1).catch(() => []))[0];
      if (top && top.id !== head) return top;
      await new Promise((r) => setTimeout(r, 2000));
    }
    return null;
  }

  /**
   * Autonomous cycles on this computer (the creator's own AI plan): the agent
   * chooses each task. Stops at the number of cycles, when a cycle does not
   * finish, when the checks get worse than before the run, at a plan limit,
   * or when asked. Each cycle is one commit, recorded in the board's
   * `autonomy` list so the screen can undo it.
   */
  async runAutonomy(path: string, maxCycles: number, language = "en"): Promise<void> {
    if (this.busy) return;
    if (!(await this.agentFree(path))) {
      this.set({ stopped: { code: "agent_busy", message: "" } });
      return;
    }
    this.stopRequested = false;
    this.set({ path, kind: "autonomy", queue: [], current: null, sessionId: null, stopped: null });
    const run: LocalAutonomy = { id: `local-${Date.now().toString(36)}`, maxCycles, status: "running", stopReason: null, createdAt: new Date().toISOString(), cycles: [] };
    const save = () => changeBoard(path, (b) => withAutonomy(b, run)).catch(() => undefined);
    try {
      await core.setAgentProject(path).catch(() => undefined);
      await save();
      const before = await this.failedChecks(path);
      for (let seq = 1; seq <= maxCycles; seq++) {
        if (this.stopRequested) {
          run.stopReason = "stopped_by_creator";
          break;
        }
        const head = (await core.history(path, 1).catch(() => []))[0]?.id ?? null;
        let progress: SessionProgress;
        try {
          const { id } = await core.startSession(autonomousTask(seq, maxCycles, language), "cycle", path);
          this.set({ sessionId: id });
          progress = await this.follow(id);
        } catch (error) {
          run.stopReason = (error as { code?: string }).code ?? "error";
          break;
        }
        const commit = progress.status === "done" ? await this.commitAfter(path, head) : null;
        const cycle: LocalCycle = {
          seq,
          sessionId: progress.id,
          outcome: progress.status === "done" ? "done" : "stopped",
          summary: progress.finalText.slice(0, 1200),
          commit: commit ? { id: commit.id, shortId: commit.short_id, summary: commit.summary } : null,
        };
        run.cycles.push(cycle);
        await save();
        if (progress.status !== "done") {
          run.stopReason = this.stopRequested ? "stopped_by_creator" : progress.stopCode && LIMIT_CODES.has(progress.stopCode) ? progress.stopCode : "cycle_not_done";
          break;
        }
        const after = await this.failedChecks(path);
        if (before !== null && after !== null && after > before) {
          run.stopReason = "checks_worse";
          break;
        }
        if (seq === maxCycles) run.stopReason = "max_cycles";
      }
    } finally {
      run.status = run.stopReason === "max_cycles" ? "done" : "stopped";
      run.stopReason ??= "stopped_by_creator";
      await save();
      this.set({ path: null, kind: null, sessionId: null });
    }
  }

  /** The nightly cycle or the weekly analysis, on this computer. */
  async runRoutine(path: string, kind: Routine["kind"], language = "en"): Promise<void> {
    if (this.busy || !(await this.agentFree(path))) return;
    this.stopRequested = false;
    this.set({ path, kind: "routine", queue: [], current: null, sessionId: null, stopped: null });
    try {
      await core.setAgentProject(path).catch(() => undefined);
      const { id } = await core.startSession(routineTask(kind, language), kind, path);
      this.set({ sessionId: id });
      await this.follow(id);
    } catch (error) {
      this.set({ stopped: { code: (error as { code?: string }).code ?? "failed", message: (error as { message?: string }).message ?? "" } });
    } finally {
      this.set({ path: null, kind: null, sessionId: null });
    }
  }

  private async follow(sessionId: string): Promise<SessionProgress> {
    for (;;) {
      await new Promise((r) => setTimeout(r, POLL_MS));
      const progress = await core.sessionProgress(sessionId).catch(() => null);
      if (progress && !OPEN.includes(progress.status)) return progress;
    }
  }
}

export const boardRunner = new BoardRunner();

/** A fresh board for a game that has none yet (shown before the first write). */
export const blankBoard = emptyBoard;
