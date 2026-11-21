// What the creator wrote down about a game on this computer: its concept
// (step 1) and the result of the last test (step 3). Local storage, keyed by
// the game's folder; nothing here goes to the server.

export type Concept = {
  /** The scored idea the game was created from, when there was one. */
  idea: { title: string; pitch: string; sections: Record<string, string> } | null;
  /** The creator's own words. */
  note: string;
};

/** What the creator checks by playing, in order. */
export const PLAY_ITEMS = ["opens", "core", "shop", "saves", "phone"] as const;
export type PlayItem = (typeof PLAY_ITEMS)[number];

export type Playtest = { checks: "passed" | "failed" | null; played: PlayItem[] };
export type TestState = "none" | "failed" | "checked" | "played";

const CONCEPT_KEY = "pilotblox.concept";
const PLAYTEST_KEY = "pilotblox.playtest";

function read<T>(key: string, path: string): T | null {
  try {
    return (JSON.parse(localStorage.getItem(key) ?? "{}") as Record<string, T>)[path] ?? null;
  } catch {
    return null;
  }
}

function write(key: string, path: string, value: unknown): void {
  try {
    const all = JSON.parse(localStorage.getItem(key) ?? "{}") as Record<string, unknown>;
    localStorage.setItem(key, JSON.stringify({ ...all, [path]: value }));
  } catch {
    // storage unavailable: the step stays open
  }
}

export function readConcept(path: string): Concept {
  return read<Concept>(CONCEPT_KEY, path) ?? { idea: null, note: "" };
}

export function saveConcept(path: string, concept: Concept): void {
  write(CONCEPT_KEY, path, concept);
}

export function hasConcept(path: string): boolean {
  const concept = readConcept(path);
  return concept.idea !== null || concept.note.trim() !== "";
}

export function readPlaytest(path: string): Playtest {
  return read<Playtest>(PLAYTEST_KEY, path) ?? { checks: null, played: [] };
}

export function savePlaytest(path: string, playtest: Playtest): void {
  write(PLAYTEST_KEY, path, playtest);
}

/** How far the test went: the checks first, then playing every item. */
export function testState(playtest: Playtest): TestState {
  if (playtest.checks === "failed") return "failed";
  if (playtest.checks !== "passed") return "none";
  return PLAY_ITEMS.every((item) => playtest.played.includes(item)) ? "played" : "checked";
}
