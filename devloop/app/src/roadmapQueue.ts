// Running the roadmap in a queue: "Run all" (every open step) or one phase.
// After each run the app looks at the roadmap again and starts the next open
// step, until the scope is done or something says stop: a run that failed or
// was stopped, a credit or spending limit, two runs in a row that ticked
// nothing, or the most runs the creator agreed to. The queue lives on this
// computer (local storage, per game) and goes on while the Build step is open.
import { isCreatorStep, type Phase, type Roadmap, type RoadmapItem } from "./roadmap";

export type Scope = Phase | "all";

export type Queue = {
  scope: Scope;
  /** Runs started by the queue so far. */
  runs: number;
  /** The most runs the creator agreed to (a few per open step). */
  maxRuns: number;
  /** Steps done and listed when the last run started, to tell progress apart from a stall. */
  lastDone: number;
  lastTotal: number;
  /** Runs in a row that ticked nothing. */
  stalls: number;
  /** The run the queue is waiting on: only its end moves the queue on. */
  lastRun?: string;
};

export type StopReason = "finished" | "failed" | "limit" | "stalled" | "max_runs";

/** Runs allowed per open step: a big step may be split and take a few runs. */
const RUNS_PER_STEP = 3;
/** Runs in a row without a new tick before the queue stops. */
const MAX_STALLS = 2;
/** Stops that mean no more runs can go now. */
const LIMIT_STOPS = new Set(["no_credits", "daily_limit", "monthly_limit", "claude_limit", "codex_limit"]);

export function inScope(item: RoadmapItem, scope: Scope): boolean {
  return scope === "all" || item.phase === scope;
}

/** The open steps of the scope, in the roadmap's order (the first test's before growing the game). */
export function openSteps(roadmap: Roadmap, scope: Scope): RoadmapItem[] {
  // The play test is the creator's: the queue never sends the agent to it.
  const open = roadmap.items.filter((i) => !i.done && !isCreatorStep(i) && inScope(i, scope));
  return [...open.filter((i) => i.phase === "first_test"), ...open.filter((i) => i.phase !== "first_test")];
}

export function startQueue(roadmap: Roadmap, scope: Scope): Queue | null {
  const open = openSteps(roadmap, scope).length;
  if (open === 0) return null;
  return { scope, runs: 0, maxRuns: open * RUNS_PER_STEP, lastDone: done(roadmap), lastTotal: roadmap.items.length, stalls: 0 };
}

function done(roadmap: Roadmap): number {
  return roadmap.items.filter((i) => i.done).length;
}

/** The queue is about to start a run on `roadmap`'s next step. */
export function began(queue: Queue, roadmap: Roadmap): Queue {
  return { ...queue, runs: queue.runs + 1, lastDone: done(roadmap), lastTotal: roadmap.items.length };
}

/** After a run: the next step to run, or why the queue stops. */
export function afterRun(
  queue: Queue,
  roadmap: Roadmap,
  run: { status: string; stopCode?: string | null },
): { next: RoadmapItem; queue: Queue } | { stop: StopReason } {
  if (run.stopCode && LIMIT_STOPS.has(run.stopCode)) return { stop: "limit" };
  // The turn limit cut a big step short: the next run picks it up from the unsaved changes.
  if (run.status !== "done" && run.stopCode !== "max_iterations") return { stop: "failed" };
  const next = openSteps(roadmap, queue.scope)[0];
  if (!next) return { stop: "finished" };
  // A tick, or a step split into parts, is progress.
  const moved = done(roadmap) > queue.lastDone || roadmap.items.length !== queue.lastTotal;
  const stalls = moved ? 0 : queue.stalls + 1;
  if (stalls >= MAX_STALLS) return { stop: "stalled" };
  if (queue.runs >= queue.maxRuns) return { stop: "max_runs" };
  return { next, queue: { ...queue, stalls } };
}

// ---- storage (per game, on this computer)

const KEY = "pilotblox.roadmapQueue";
export const QUEUE_EVENT = "pilotblox:roadmap-queue";

function all(): Record<string, Queue> {
  try {
    const value = JSON.parse(localStorage.getItem(KEY) ?? "{}") as unknown;
    return value && typeof value === "object" ? (value as Record<string, Queue>) : {};
  } catch {
    return {};
  }
}

export function readQueue(path: string): Queue | null {
  return all()[path] ?? null;
}

export function writeQueue(path: string, queue: Queue | null): void {
  if (queue && queue.runs === 0) writeQueueEnd(path, null);
  try {
    const next = { ...all() };
    if (queue) next[path] = queue;
    else delete next[path];
    localStorage.setItem(KEY, JSON.stringify(next));
  } catch {
    // storage unavailable: the queue ends with this screen
  }
  window.dispatchEvent(new Event(QUEUE_EVENT));
}

/** The games with a queue going. */
export function queuedPaths(): string[] {
  return Object.keys(all());
}

// Why a game's last queue ended, for the agent card (until a new queue starts).
const END_KEY = "pilotblox.roadmapQueueEnd";

function ends(): Record<string, StopReason> {
  try {
    const value = JSON.parse(localStorage.getItem(END_KEY) ?? "{}") as unknown;
    return value && typeof value === "object" ? (value as Record<string, StopReason>) : {};
  } catch {
    return {};
  }
}

export function readQueueEnd(path: string): StopReason | null {
  return ends()[path] ?? null;
}

export function writeQueueEnd(path: string, reason: StopReason | null): void {
  try {
    const next = { ...ends() };
    if (reason) next[path] = reason;
    else delete next[path];
    localStorage.setItem(END_KEY, JSON.stringify(next));
  } catch {
    // storage unavailable: the card just does not say why
  }
  window.dispatchEvent(new Event(QUEUE_EVENT));
}
