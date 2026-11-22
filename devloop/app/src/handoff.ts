// Hand-offs between screens: an idea on its way to becoming a game, and the
// first request waiting for the agent on that game's Build step. Session
// storage, so nothing survives closing the app.

import type { SessionKind } from "./core";
import { useEffect, useState } from "react";
import { saveConcept, type Concept } from "./notebook";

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
export function offerIdea(title: string, task: string, idea: Concept["idea"], ideaId?: string): void {
  write(IDEA_KEY, { title, task, idea, ideaId });
}

// Which ideas became games on this computer: idea id -> the game's folder.
// Local storage (unlike the hand-off above), so it outlives the app.
const BUILT_KEY = "pilotblox.ideaGames";

export function gamesFromIdeas(): Record<string, string> {
  try {
    const all = JSON.parse(localStorage.getItem(BUILT_KEY) ?? "{}") as unknown;
    return all && typeof all === "object" ? (all as Record<string, string>) : {};
  } catch {
    return {};
  }
}

const BUILT_EVENT = "pilotblox:ideagames";

function rememberGame(ideaId: string, path: string): void {
  try {
    localStorage.setItem(BUILT_KEY, JSON.stringify({ ...gamesFromIdeas(), [ideaId]: path }));
    // The Ideas page and the sidebar show it at once.
    window.dispatchEvent(new Event(BUILT_EVENT));
  } catch {
    // storage unavailable: the idea just does not show its game
  }
}

/**
 * Ideas that became games, kept to games still in the project list (a game
 * removed or deleted no longer marks its idea). Updates when a game is made.
 */
export function useGamesFromIdeas(projects: string[] | null): Record<string, string> {
  const [map, setMap] = useState(gamesFromIdeas);
  useEffect(() => {
    const update = () => setMap(gamesFromIdeas());
    window.addEventListener(BUILT_EVENT, update);
    window.addEventListener("storage", update);
    return () => {
      window.removeEventListener(BUILT_EVENT, update);
      window.removeEventListener("storage", update);
    };
  }, []);
  if (!projects) return {};
  const known = new Set(projects);
  return Object.fromEntries(Object.entries(map).filter(([, path]) => known.has(path)));
}

/** The game of the newest version of an idea that has one (versions oldest first). */
export function gameOfIdea(versionIds: string[], games: Record<string, string>): string | undefined {
  for (let i = versionIds.length - 1; i >= 0; i -= 1) {
    const game = games[versionIds[i]];
    if (game) return game;
  }
  return undefined;
}

/** The idea waiting to become a game. */
export function pendingIdea(): IdeaBrief | null {
  const idea = read<{ title: string; task: string; idea: Concept["idea"]; ideaId?: string }>(IDEA_KEY);
  if (!idea) return null;
  return {
    title: idea.title,
    // The new game keeps the idea as its concept (step 1) and opens Build with the request written.
    handTo: (path) => {
      saveConcept(path, { idea: idea.idea ?? null, note: "" });
      if (idea.ideaId) rememberGame(idea.ideaId, path);
      write(TASK_KEY, { path, task: idea.task, kind: "first_build" });
    },
  };
}

export function clearIdea(): void {
  write(IDEA_KEY, null);
}

/** Writes a request for this game's agent, to be found on its Build step. */
export function offerTask(path: string, task: string, kind: SessionKind = "cycle"): void {
  write(TASK_KEY, { path, task, kind });
}

/** The request written for this game's agent, and what kind of run it asks for. */
export function pendingTask(path: string): { task: string; kind: SessionKind } {
  const waiting = read<{ path: string; task: string; kind?: SessionKind }>(TASK_KEY);
  return waiting && waiting.path === path ? { task: waiting.task, kind: waiting.kind ?? "cycle" } : { task: "", kind: "cycle" };
}

export function clearTask(): void {
  write(TASK_KEY, null);
}
