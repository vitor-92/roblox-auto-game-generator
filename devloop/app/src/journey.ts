// Where a game is on its journey (idea, build, test, publish, launch, measure,
// grow), worked out from what the core and the server already know. The
// rules are a pure function so they can be tested; the hook gathers the facts.
import { BOARD_FILE, parseBoard } from "./board";
import { useCallback, useEffect, useState } from "react";
import { core } from "./core";
import type { MessageKey } from "./i18n";
import { hasConcept, readPlaytest, testState, type TestState } from "./notebook";
import { parseRoadmap, ROADMAP_FILE } from "./roadmap";
import { JOURNEY, type JourneyStep } from "./routes";

export type Facts = {
  /** The concept is written: the idea the game came from, or the creator's notes. */
  concept: boolean;
  /** The checks and the creator's own play, on this computer. */
  tested: TestState;
  /** Saved changes in the game's history. */
  commits: number;
  /** Steps of the roadmap done, of how many (null without roadmap.json). */
  roadmap?: { done: number; total: number } | null;
  uncommitted: number;
  /** Experience and place ids are set. */
  ids: boolean;
  /** A version went to Roblox from this computer. */
  published: boolean;
  page: boolean;
  icon: boolean;
  /** Made public from the Launch step (absent: not known, as before). */
  isPublic?: boolean;
  telemetry: "none" | "waiting" | "data";
  schedules: number;
  runs: number;
  /** The improvement board: cards done, and whether its schedule is on. */
  board: { done: number; scheduled: boolean };
  signedIn: boolean;
  keySaved: boolean;
};

/** "progress": started but not finished (Build until the whole roadmap is done); it does not hold back the next step. */
export type StepState = "done" | "next" | "progress" | "todo";
export type StepView = { step: JourneyStep; state: StepState; status: MessageKey; params?: Record<string, string | number> };
export type JourneyView = { steps: StepView[]; next: JourneyStep | null; done: number };

const EMPTY: Facts = { concept: false, tested: "none", commits: 0, uncommitted: 0, ids: false, published: false, page: false, icon: false, telemetry: "none", schedules: 0, runs: 0, board: { done: 0, scheduled: false }, signedIn: false, keySaved: false };

/** One line on each step, and which one comes next. */
export function journeyOf(facts: Facts): JourneyView {
  const plan = facts.roadmap;
  const build: { done: boolean; progress?: boolean; key: MessageKey; params?: Record<string, number> } =
    plan && plan.total > 0 && plan.done >= plan.total
      ? { done: true, key: "journey.build.status.done" }
      : plan && plan.total > 0 && (plan.done > 0 || facts.commits >= 2)
        ? { done: false, progress: true, key: "journey.build.status.progress", params: { done: plan.done, total: plan.total } }
        : facts.commits >= 2
          ? { done: false, progress: true, key: "journey.build.status.started" }
          : { done: false, key: "journey.build.status.todo" };
  const status: Record<JourneyStep, { done: boolean; progress?: boolean; key: MessageKey; params?: Record<string, number> }> = {
    // A game that exists has its idea behind it, written down or not.
    idea: { done: true, key: facts.concept ? "journey.idea.status.done" : "journey.idea.status.none" },
    build,
    test:
      facts.tested === "played"
        ? { done: true, key: "journey.test.status.done" }
        : { done: false, key: facts.tested === "checked" ? "journey.test.status.checked" : facts.tested === "failed" ? "journey.test.status.failed" : "journey.test.status.todo" },
    publish:
      facts.ids && (facts.published || facts.telemetry === "data")
        ? { done: true, key: "journey.publish.status.done" }
        : { done: false, key: !facts.keySaved ? "journey.publish.status.key" : facts.ids ? "journey.publish.status.ids" : "journey.publish.status.todo" },
    // The launch ends when the game is public, not when its page is ready.
    launch:
      facts.page && facts.icon && facts.isPublic !== false
        ? { done: true, key: "journey.launch.status.done" }
        : { done: false, key: facts.page && facts.icon ? "journey.launch.status.public" : facts.page ? "journey.launch.status.images" : "journey.launch.status.todo" },
    metrics:
      facts.telemetry === "data"
        ? { done: true, key: "journey.metrics.status.done" }
        : { done: false, key: facts.telemetry === "waiting" ? "journey.metrics.status.waiting" : "journey.metrics.status.todo" },
    grow: facts.schedules > 0 || facts.runs > 0 || facts.board.done > 0 || facts.board.scheduled ? { done: true, key: "journey.grow.status.done" } : { done: false, key: "journey.grow.status.todo" },
  };
  const next = JOURNEY.find((step) => !status[step].done && !status[step].progress) ?? null;
  const steps = JOURNEY.map(
    (step): StepView => ({
      step,
      state: status[step].done ? "done" : step === next ? "next" : status[step].progress ? "progress" : "todo",
      status: status[step].key,
      params: status[step].params,
    }),
  );
  return { steps, next, done: steps.filter((s) => s.state === "done").length };
}

const PUBLISHED_KEY = "pilotblox.published";
const CHANGED = "pilotblox:journey";

/** Whether a version of this game was sent to Roblox from this computer. */
export function publishedHere(path: string): boolean {
  try {
    return Boolean((JSON.parse(localStorage.getItem(PUBLISHED_KEY) ?? "{}") as Record<string, number>)[path]);
  } catch {
    return false;
  }
}

/** Remembers that this computer sent a version of the game to Roblox. */
export function rememberPublished(path: string, version: number): void {
  try {
    const all = JSON.parse(localStorage.getItem(PUBLISHED_KEY) ?? "{}") as Record<string, number>;
    localStorage.setItem(PUBLISHED_KEY, JSON.stringify({ ...all, [path]: version }));
  } catch {
    // storage unavailable: the journey shows the step as open
  }
}

async function gather(path: string): Promise<Facts> {
  // Each fact fails on its own: signed out, the server's answers are missing
  // and those steps stay open.
  const soft = <T>(call: Promise<T>, fallback: T) => call.catch(() => fallback);
  const [history, changes, settings, launch, account, key, id, games, schedules, runs, roadmapFile, boardFile] = await Promise.all([
    soft(core.history(path, 50), []),
    soft(core.workingChanges(path), []),
    soft(core.projectSettings(path), { universeId: null, placeId: null }),
    soft(core.launchOverview(path), null),
    soft(core.accountStatus(), null),
    soft(core.keyStatus(), null),
    soft(core.projectId(path), null),
    soft(core.telemetryList(), { games: [] }),
    soft(core.schedules(), { schedules: [] }),
    soft(core.autonomyRuns(), { runs: [] }),
    soft(core.readProjectFile(path, ROADMAP_FILE), null),
    soft(core.readProjectFile(path, BOARD_FILE), null),
  ]);
  const board = parseBoard(boardFile?.text ?? null);
  const plan = parseRoadmap(roadmapFile?.text ?? null);
  const game = games.games.find((g) => g.projectId === id && !g.revoked);
  return {
    concept: hasConcept(path),
    tested: testState(readPlaytest(path)),
    commits: history.length,
    roadmap: plan ? { done: plan.items.filter((i) => i.done).length, total: plan.items.length } : null,
    uncommitted: changes.length,
    ids: settings.universeId !== null && settings.placeId !== null,
    published: publishedHere(path),
    page: Boolean(launch?.page),
    icon: Boolean(launch?.page?.icon),
    isPublic: Boolean(board.launch?.pasted.includes("go_public")),
    telemetry: !game ? "none" : game.lastDay ? "data" : "waiting",
    schedules: schedules.schedules.filter((s) => s.projectId === id && s.enabled).length,
    runs: runs.runs.filter((r) => r.projectId === id).length,
    board: { done: board.cards.filter((c) => c.column === "done").length, scheduled: board.schedule.enabled },
    signedIn: Boolean(account?.signedIn),
    keySaved: Boolean(key?.saved),
  };
}

/** Tells every journey on screen (the sidebar, the overview) to look again. */
export function journeyChanged(): void {
  window.dispatchEvent(new Event(CHANGED));
}

/** The game's journey, reloaded when `reload` is called. */
export function useJourney(path: string): { facts: Facts | null; journey: JourneyView | null; reload: () => void } {
  const [facts, setFacts] = useState<Facts | null>(null);
  useEffect(() => {
    let alive = true;
    const load = () => gather(path).then((next) => alive && setFacts(next), () => alive && setFacts(EMPTY));
    void load();
    window.addEventListener(CHANGED, load);
    return () => {
      alive = false;
      window.removeEventListener(CHANGED, load);
    };
  }, [path]);
  // The page and the sidebar show the same game: one reload reaches both.
  const reload = useCallback(() => {
    window.dispatchEvent(new Event(CHANGED));
  }, []);
  return { facts, journey: facts ? journeyOf(facts) : null, reload };
}
