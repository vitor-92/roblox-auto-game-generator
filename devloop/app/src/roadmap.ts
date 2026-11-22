// The game's roadmap (roadmap.json at the project root): the step-by-step
// plan shown on Build, in two phases, and what the game has today. The agent
// keeps it (server skills); the creator can tick items by hand. Before the
// first build there is no file: the plan comes from the game's concept.
import type { Concept } from "./notebook";

export const ROADMAP_FILE = "roadmap.json";

export type Phase = "first_test" | "grow";
export type RoadmapItem = { id: string; phase: Phase; title: string; detail: string; done: boolean };
export type Feature = { title: string; detail: string };
export type Roadmap = { items: RoadmapItem[]; features: Feature[] };

const text = (value: unknown, max: number) => (typeof value === "string" ? value.trim().slice(0, max) : "");

/** The file as the agent or the creator wrote it; null when it is missing or not a roadmap. Lenient with extra fields. */
export function parseRoadmap(raw: string | null): Roadmap | null {
  if (!raw) return null;
  let data: unknown;
  try {
    data = JSON.parse(raw);
  } catch {
    return null;
  }
  if (!data || typeof data !== "object") return null;
  const { items, features } = data as { items?: unknown; features?: unknown };
  if (!Array.isArray(items)) return null;
  const seen = new Set<string>();
  const list: RoadmapItem[] = [];
  for (const entry of items) {
    if (!entry || typeof entry !== "object") continue;
    const e = entry as Record<string, unknown>;
    const title = text(e.title, 120);
    if (!title) continue;
    let id = text(e.id, 60) || title.toLowerCase().replace(/[^a-z0-9]+/g, "_");
    while (seen.has(id)) id += "_";
    seen.add(id);
    list.push({ id, phase: e.phase === "grow" ? "grow" : "first_test", title, detail: text(e.detail, 600), done: e.done === true });
  }
  const have: Feature[] = Array.isArray(features)
    ? features.flatMap((f) => {
        if (!f || typeof f !== "object") return [];
        const title = text((f as Record<string, unknown>).title, 120);
        return title ? [{ title, detail: text((f as Record<string, unknown>).detail, 600) }] : [];
      })
    : [];
  return { items: list, features: have };
}

export function serializeRoadmap(roadmap: Roadmap): string {
  return JSON.stringify(roadmap, null, 2) + "\n";
}

/** The plan before the first build, from the concept (titles come translated). */
export function defaultRoadmap(concept: Concept, title: (id: string) => string, fallback: (id: string) => string): Roadmap {
  const sections = concept.idea?.sections ?? {};
  const item = (id: string, phase: Phase, section?: string): RoadmapItem => ({
    id,
    phase,
    title: title(id),
    detail: (section && sections[section]?.trim()) || fallback(id),
    done: false,
  });
  return {
    items: [
      item("core_action", "first_test", "coreAction"),
      item("first_minute", "first_test", "firstMinute"),
      item("session_loop", "first_test", "loop"),
      item("play_test", "first_test"),
      item("come_back", "grow", "comeBack"),
      item("play_together", "grow", "social"),
      item("save_progress", "grow"),
      item("monetization", "grow", "monetization"),
      item("phones", "grow"),
      item("polish", "grow"),
      item("launch", "grow"),
    ],
    features: [],
  };
}

/** The roadmap with one item ticked or unticked by the creator. */
export function toggled(roadmap: Roadmap, id: string): Roadmap {
  return { ...roadmap, items: roadmap.items.map((i) => (i.id === id ? { ...i, done: !i.done } : i)) };
}

/** The first item still open: what to do next. */
export function nextItem(roadmap: Roadmap): RoadmapItem | undefined {
  return roadmap.items.find((i) => i.phase === "first_test" && !i.done) ?? roadmap.items.find((i) => !i.done);
}
