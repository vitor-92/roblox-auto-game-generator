// The improvement board's schedule and the local routines (nightly cycle,
// weekly analysis on the creator's own AI plan): once a minute, while the app is open
// (in the tray too), each game whose board is due runs its scheduled cards.
// It lives on this computer because the work runs here, on the creator's
// own AI plan or the credits, like a run started by hand.
import { useEffect } from "react";
import { routineSchedule, scheduleDue, scheduledCards, withRoutine } from "./board";
import { boardRunner, changeBoard, loadBoard } from "./boardRunner";
import { core } from "./core";

const EVERY_MS = 60_000;

/** The app's language, as the screens keep it. */
function appLanguage(): string {
  try {
    return localStorage.getItem("pilotblox.language") ?? "en";
  } catch {
    return "en";
  }
}

/** Looks once for a due board; starts at most one game's run (the runner does one at a time). */
export async function runDueBoards(now = new Date()): Promise<string | null> {
  if (boardRunner.busy) return null;
  const projects = await core.listProjects().catch(() => []);
  for (const project of projects) {
    if (!project.exists) continue;
    const { board } = await loadBoard(project.path);
    // The nightly cycle and the weekly analysis, on the creator's own AI plan.
    const routine = (board.routines ?? []).find((r) => scheduleDue(routineSchedule(r), now));
    if (routine) {
      await changeBoard(project.path, (b) => withRoutine(b, { ...routine, lastRun: now.toISOString() }));
      void boardRunner.runRoutine(project.path, routine.kind, appLanguage());
      return project.path;
    }
    if (!scheduleDue(board.schedule, now)) continue;
    const cards = scheduledCards(board);
    // Recorded first, so a run that fails is not started again every minute.
    await changeBoard(project.path, (b) => ({ ...b, schedule: { ...b.schedule, lastRun: now.toISOString() } }));
    if (cards.length === 0) continue;
    const audience = (await core.projectSettings(project.path).catch(() => null))?.audience ?? "";
    void boardRunner.runCards(
      project.path,
      cards.map((c) => c.id),
      { audience, language: appLanguage() },
    );
    return project.path;
  }
  return null;
}

/** Mounted once, at the app's shell. */
export function useBoardScheduler() {
  useEffect(() => {
    const timer = setInterval(() => void runDueBoards().catch(() => undefined), EVERY_MS);
    return () => clearInterval(timer);
  }, []);
}
