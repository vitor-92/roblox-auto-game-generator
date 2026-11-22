// The account's ideas, shared by the Ideas page and the sidebar's submenu.
// Loaded once, then kept up to date as ideas are written here.
import { useEffect, useState } from "react";
import { core, type IdeaVerdict, type ScoredIdea } from "./core";
import type { Concept } from "./notebook";

type State = { ideas: ScoredIdea[] | null; error: unknown };
let state: State = { ideas: null, error: null };
let loading: Promise<void> | null = null;
const listeners = new Set<(s: State) => void>();

function set(next: State) {
  state = next;
  listeners.forEach((listener) => listener(next));
}

export function loadIdeas(): Promise<void> {
  loading ??= core
    .listIdeas()
    .then(
      (list) => set({ ideas: list.ideas, error: null }),
      (error: unknown) => set({ ideas: state.ideas ?? [], error }),
    )
    .finally(() => {
      loading = null;
    });
  return loading;
}

/** A new idea, or a new version of one, goes first in the list. */
export function addIdea(idea: ScoredIdea): void {
  set({ ideas: [idea, ...(state.ideas ?? []).filter((i) => i.id !== idea.id)], error: null });
}

export function useIdeas(): State {
  const [current, setCurrent] = useState(state);
  useEffect(() => {
    listeners.add(setCurrent);
    if (state.ideas === null) void loadIdeas();
    return () => {
      listeners.delete(setCurrent);
    };
  }, []);
  return current;
}

/**
 * Each idea's versions, oldest first: a version points to the one it changed
 * (`revisionOf`). Ideas whose earlier versions fell out of the list start
 * their own chain.
 */
export function versionsOf(id: string, ideas: ScoredIdea[]): ScoredIdea[] {
  const byId = new Map(ideas.map((i) => [i.id, i]));
  let root = byId.get(id);
  if (!root) return [];
  const seen = new Set<string>([root.id]);
  while (root.revisionOf && byId.has(root.revisionOf) && !seen.has(root.revisionOf)) {
    root = byId.get(root.revisionOf)!;
    seen.add(root.id);
  }
  const chain = [root];
  for (;;) {
    const last = chain[chain.length - 1];
    // The list is newest first: the first child found is the newest change of that version.
    const next = ideas.find((i) => i.revisionOf === last.id && !chain.includes(i));
    if (!next) return chain;
    chain.push(next);
  }
}

/** The latest version of each idea, in the list's order (newest first). */
export function latestVersions(ideas: ScoredIdea[]): ScoredIdea[] {
  const changed = new Set(ideas.map((i) => i.revisionOf).filter(Boolean));
  return ideas.filter((i) => !changed.has(i.id));
}

/** The score's color, by verdict (shared by the submenu and the page). */
export const VERDICT_DOT: Record<IdeaVerdict, string> = {
  toy_test: "bg-emerald-500 text-white",
  review: "bg-indigo-500 text-white",
  revise: "bg-amber-400 text-zinc-950",
  discard: "bg-zinc-500 text-white",
  fails_requirement: "bg-rose-500 text-white",
};

export const ideaHref = (id?: string) => (id ? `#/ideas/${id}` : "#/ideas");

/** The idea's parts a game keeps as its concept. */
export const CONCEPT_SECTIONS = ["coreAction", "firstMinute", "loop", "comeBack", "social", "monetization", "risks"] as const;

/** The concept a game made from this idea keeps (step 1 of its journey). */
export function conceptOfIdea(idea: ScoredIdea): NonNullable<Concept["idea"]> {
  return {
    title: idea.idea.title,
    pitch: idea.idea.pitch,
    sections: Object.fromEntries(CONCEPT_SECTIONS.map((section) => [section, idea.idea[section]])),
  };
}
