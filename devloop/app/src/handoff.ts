// Hand-offs between screens: an idea on its way to becoming a game, and the
// first request waiting for the agent on that game's Build step. Session
// storage, so nothing survives closing the app.

const IDEA_KEY = "pilotblox.idea";
const TASK_KEY = "pilotblox.task";

export type IdeaBrief = { title: string; handTo: (path: string) => void };

function read<T>(key: string): T | null {
  try {
    const text = sessionStorage.getItem(key);
    return text ? (JSON.parse(text) as T) : null;
  } catch {
    return null;
  }
}

function write(key: string, value: unknown): void {
  try {
    if (value === null) sessionStorage.removeItem(key);
    else sessionStorage.setItem(key, JSON.stringify(value));
  } catch {
    // storage unavailable: the creator types the name and the request
  }
}

/** Keeps the idea (its title and the request for the agent) until the game is created. */
export function offerIdea(title: string, task: string): void {
  write(IDEA_KEY, { title, task });
}

/** The idea waiting to become a game. */
export function pendingIdea(): IdeaBrief | null {
  const idea = read<{ title: string; task: string }>(IDEA_KEY);
  return idea ? { title: idea.title, handTo: (path) => write(TASK_KEY, { path, task: idea.task }) } : null;
}

export function clearIdea(): void {
  write(IDEA_KEY, null);
}

/** The request written for this game's agent. */
export function pendingTask(path: string): string {
  const waiting = read<{ path: string; task: string }>(TASK_KEY);
  return waiting && waiting.path === path ? waiting.task : "";
}

export function clearTask(): void {
  write(TASK_KEY, null);
}
