// Hand-offs between screens: an idea on its way to becoming a game, and the
// first request waiting for the agent on that game's Build step. Session
// storage, so nothing survives closing the app.

import { core, type ScoredIdea, type SessionKind } from "./core";
import { useEffect, useState } from "react";
import { conceptOfIdea } from "./ideasStore";
import { lastIdeaAudience } from "./audience";
import { readConcept, saveConcept, type Concept } from "./notebook";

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

// Which ideas became games. The link lives in the game itself (`ideaId` in
// its pilotblox.json), so renaming or moving the game keeps it. Before that
// file had it (app 0.1.9), this computer kept idea id -> the game's folder
// in local storage; it is still read to repair older games.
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
 * The idea a game without `ideaId` came from: what this computer remembered
 * for its folder, else the idea whose title and pitch its concept carries
 * (the newest such version: the list comes newest first).
 */
export function matchIdea(path: string, concept: Concept["idea"], remembered: Record<string, string>, ideas: ScoredIdea[]): string | null {
  const byFolder = Object.entries(remembered).find(([, folder]) => folder === path)?.[0];
  if (byFolder) return byFolder;
  if (!concept) return null;
  return ideas.find((i) => i.idea.title === concept.title && i.idea.pitch === concept.pitch)?.id ?? null;
}

/** Idea id -> game folder for these games; links older games and brings back a lost concept. */
async function linkGames(projects: string[], ideas: ScoredIdea[]): Promise<Record<string, string>> {
  const remembered = gamesFromIdeas();
  const pairs = await Promise.all(
    projects.map(async (path): Promise<[string, string] | null> => {
      const settings = await core.projectSettings(path).catch(() => null);
      if (!settings) return null;
      const concept = readConcept(path);
      const id = settings.ideaId ?? matchIdea(path, concept.idea, remembered, ideas);
      if (!id) return null;
      // Written into the game once, so it survives renames and moves from now on.
      if (!settings.ideaId) await core.linkIdea(path, id).catch(() => undefined);
      // The concept is kept per folder on this computer: a moved game gets it back from its idea.
      const idea = ideas.find((i) => i.id === id);
      if (!concept.idea && idea) saveConcept(path, { idea: conceptOfIdea(idea), note: concept.note });
      return [id, path];
    }),
  );
  return Object.fromEntries(pairs.filter((pair): pair is [string, string] => pair !== null));
}

/**
 * Ideas that became games (idea id -> game folder), from the games in the
 * project list: a game removed no longer marks its idea. Updates when a game
 * is made from an idea.
 */
export function useGamesFromIdeas(projects: string[] | null, ideas: ScoredIdea[] | null = null): Record<string, string> {
  const [map, setMap] = useState<Record<string, string>>({});
  const [changed, setChanged] = useState(0);
  useEffect(() => {
    const update = () => setChanged((n) => n + 1);
    window.addEventListener(BUILT_EVENT, update);
    window.addEventListener("storage", update);
    return () => {
      window.removeEventListener(BUILT_EVENT, update);
      window.removeEventListener("storage", update);
    };
  }, []);
  const projectsKey = projects?.join("\n") ?? null;
  const ideasKey = (ideas ?? []).map((i) => i.id).join(",");
  useEffect(() => {
    if (!projects) return;
    let alive = true;
    void linkGames(projects, ideas ?? []).then((next) => alive && setMap(next));
    return () => {
      alive = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [projectsKey, ideasKey, changed]);
  return projects ? map : {};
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
      if (idea.ideaId) {
        const ideaId = idea.ideaId;
        // In the game's own pilotblox.json; the sidebar and the Ideas page update once it is written.
        void core
          .linkIdea(path, ideaId)
          .catch(() => undefined)
          .finally(() => rememberGame(ideaId, path));
      }
      const audience = lastIdeaAudience();
      if (audience) void core.setProjectAudience(path, audience).catch(() => undefined);
      write(TASK_KEY, { path, task: audience ? `${idea.task}\nPlayers: ${audience}` : idea.task, kind: "first_build" });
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
