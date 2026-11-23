// Cards of a game's improvement board (Grow): the app keeps the board in
// the game's folder; the server only rewrites a card the creator wrote into
// a task clear enough for one work cycle. The instructions stay here.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { confidentialNote } from "./guard.js";
import { audienceLine, audienceOf, languageOf, metered, type IdeaSource, type Spent } from "./ideas.js";

const SKILLS = resolve(import.meta.dirname, "../skills");

export type CardDraft = { title: string; detail: string; why: string; size: "S" | "M" | "L"; human: boolean };
export type PolishInput = { text: string; game: string; audience: string; language: string };

export const MAX_CARD_TEXT = 2000;

/** What the app sends to improve a card, checked; null when there is no text. Pure. */
export function readPolishInput(raw: Record<string, unknown>): PolishInput | null {
  const text = typeof raw.text === "string" ? raw.text.trim() : "";
  if (!text || text.length > MAX_CARD_TEXT) return null;
  const game = typeof raw.game === "string" ? raw.game.trim().slice(0, 600) : "";
  return { text, game, audience: audienceOf(raw.audience), language: languageOf(raw.language) };
}

const str = (description: string) => ({ type: "string", description });

export const CARD_SCHEMA = {
  type: "object",
  properties: {
    title: str("At most eight words, starting with a verb."),
    detail: str("Two to four sentences: what, where, how to see it worked."),
    why: str("One sentence: why it matters for the players."),
    size: { type: "string", enum: ["S", "M", "L"] },
    human: { type: "boolean" },
  },
  required: ["title", "detail", "why", "size", "human"],
  additionalProperties: false,
};

/** The model's card, kept to sane lengths. Pure. */
export function toDraft(raw: unknown): CardDraft {
  const v = (raw && typeof raw === "object" ? raw : {}) as Record<string, unknown>;
  const s = (x: unknown, max: number) => (typeof x === "string" ? x.trim().slice(0, max) : "");
  const size = v.size === "S" || v.size === "L" ? v.size : "M";
  return { title: s(v.title, 120), detail: s(v.detail, 1500), why: s(v.why, 400), size, human: v.human === true };
}

/** Rewrites one card with one model call; returns it with what the call cost. */
export async function polishCard(source: IdeaSource, input: PolishInput): Promise<{ card: CardDraft } & Spent> {
  const { call, spent } = metered(source);
  const user = [
    `Card from the creator:\n${input.text}`,
    input.game ? `The game: ${input.game}` : "",
    audienceLine(input.audience),
    `Write every field in ${input.language}.`,
  ]
    .filter(Boolean)
    .join("\n\n");
  const raw = await call(`${readFileSync(resolve(SKILLS, "card-polish.md"), "utf8")}\n\n${confidentialNote()}`, user, CARD_SCHEMA);
  return { card: toDraft(raw), ...spent };
}
