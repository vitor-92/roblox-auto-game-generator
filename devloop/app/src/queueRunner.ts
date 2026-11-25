// Runs the roadmap's queue (Run all / Run phase) for every game that has one,
// from the app itself: the queue moves on whatever screen is open (or with
// the window in the tray), not only while the Build step is on screen. The
// agent card only shows it. Each run names its own game, so the queues of two
// games move at the same time (the server allows one run per game, two per account).
import { askForStep, rememberAsked, writeDraftRoadmap } from "./components/Roadmap";
import { core, type SessionStatus } from "./core";
import type { MessageKey } from "./i18n";
import { parseRoadmap, ROADMAP_FILE, type Roadmap, type RoadmapItem } from "./roadmap";
import { afterRun, began, openSteps, QUEUE_EVENT, queuedPaths, readQueue, writeQueue, writeQueueEnd, type Queue } from "./roadmapQueue";

const OPEN: SessionStatus[] = ["queued", "running", "waiting_tool", "waiting_approval", "paused"];
const POLL_MS = 4000;

type Translate = (key: MessageKey, params?: Record<string, string | number>) => string;

const readPlan = async (path: string): Promise<Roadmap | null> =>
  parseRoadmap((await core.readProjectFile(path, ROADMAP_FILE).catch(() => null))?.text ?? null);

/** Starts the queue's run on `item`; the queue ends when the run cannot start. */
async function startStep(path: string, q: Queue, roadmap: Roadmap, item: RoadmapItem, started: boolean, t: Translate) {
  const next = began(q, roadmap);
  writeQueue(path, next);
  try {
    await core.setAgentProject(path);
    rememberAsked(path, item.id);
    const ask = askForStep(path, item, started, t);
    if (ask.kind === "first_build") await writeDraftRoadmap(path, t);
    const { id } = await core.startSession(ask.task, ask.kind, path);
    writeQueue(path, { ...next, lastRun: id });
  } catch {
    writeQueue(path, null);
    writeQueueEnd(path, "failed");
  }
}

/** One look at one game's queue: start its first step, or move on after its run ended. */
async function step(path: string, t: Translate) {
  const q = readQueue(path);
  if (!q) return;
  if (q.lastRun) {
    const run = await core.sessionProgress(q.lastRun).catch(() => null);
    if (!run || OPEN.includes(run.status)) return;
    const roadmap = await readPlan(path);
    const out = roadmap ? afterRun(q, roadmap, run) : ({ stop: "failed" } as const);
    if ("stop" in out) {
      writeQueue(path, null);
      writeQueueEnd(path, out.stop);
    } else if (roadmap) {
      await startStep(path, out.queue, roadmap, out.next, true, t);
    }
    return;
  }
  if (q.runs > 0) return;
  // A new queue. A new game has only the plan from its idea: it goes into roadmap.json first, and
  // its first step is the first version. A roadmap.json left by a first version that never ran
  // (or failed) does not count as started.
  const file = await core.readProjectFile(path, ROADMAP_FILE).catch(() => null);
  if (!file) await writeDraftRoadmap(path, t);
  const roadmap = await readPlan(path);
  const projectId = await core.projectId(path).catch(() => null);
  const ran = await core
    .listSessions()
    .then((list) => list.sessions.some((s) => s.projectId === projectId && s.status === "done"))
    .catch(() => false);
  const started = file !== null && (Boolean(roadmap?.items.some((i) => i.done)) || ran);
  const first = roadmap ? openSteps(roadmap, q.scope)[0] : undefined;
  if (roadmap && first) await startStep(path, q, roadmap, first, started, t);
  else {
    writeQueue(path, null);
    writeQueueEnd(path, "failed");
  }
}

let timer: ReturnType<typeof setInterval> | null = null;
let busy = false;
let translate: Translate | null = null;

async function tick() {
  if (busy || !translate) return;
  busy = true;
  try {
    for (const path of queuedPaths()) await step(path, translate);
  } finally {
    busy = false;
  }
}

/** Starts (once) the app-wide runner; `t` writes the requests in the app's language. */
export function startQueueRunner(t: Translate): () => void {
  translate = t;
  if (!timer) {
    timer = setInterval(() => void tick(), POLL_MS);
    window.addEventListener(QUEUE_EVENT, () => void tick());
  }
  void tick();
  return () => undefined;
}
