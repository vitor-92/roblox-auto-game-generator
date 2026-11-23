// The players a game is for: an age range and a short note, kept in the
// game's pilotblox.json as one line ("9-12 · likes pets") that goes as is to
// the AI (ideas, the first version, the improvement board).

export const AGES = ["any", "6-9", "9-12", "13-16", "17+"] as const;
export type Age = (typeof AGES)[number];
export type Audience = { age: Age; note: string };

const SEPARATOR = " · ";
const LAST_KEY = "pilotblox.ideaAudience";

/** The line kept and sent; empty when nothing was said. */
export function formatAudience({ age, note }: Audience): string {
  const text = note.replace(/\s+/g, " ").trim();
  const ages = age === "any" ? "" : `${age} years old`;
  return [ages, text].filter(Boolean).join(SEPARATOR).slice(0, 200);
}

/** The line read back into the picker. Lenient: an unknown line is all note. */
export function parseAudience(line: string | null | undefined): Audience {
  const text = (line ?? "").trim();
  const match = /^(6-9|9-12|13-16|17\+) years old(?: · (.*))?$/s.exec(text);
  if (match) return { age: match[1] as Age, note: (match[2] ?? "").trim() };
  return { age: "any", note: text };
}

/** The audience last chosen on the Ideas page, for the next idea and the game made from it. */
export function lastIdeaAudience(): string {
  try {
    return localStorage.getItem(LAST_KEY) ?? "";
  } catch {
    return "";
  }
}

export function rememberIdeaAudience(line: string): void {
  try {
    if (line) localStorage.setItem(LAST_KEY, line);
    else localStorage.removeItem(LAST_KEY);
  } catch {
    // storage unavailable: the choice lasts this screen
  }
}
