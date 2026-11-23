// Game ideas: one model call writes the concept, a second one scores it
// blind against our criteria, and the score is computed here from
// knowledge/criteria.json. Criteria texts, anchors and market notes stay on
// the server; the creator gets the concept, the total, the verdict and one
// sentence per criterion.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import type Anthropic from "@anthropic-ai/sdk";
import { costUsd, tokensOf, type CreateMessage, DEFAULT_MODEL, type StreamMessage, type Tokens } from "./agent.js";
import type { Db } from "./db.js";
import { confidentialNote } from "./guard.js";

const KNOWLEDGE = resolve(import.meta.dirname, "../knowledge");
const SKILLS = resolve(import.meta.dirname, "../skills");
const read = (dir: string, name: string) => readFileSync(resolve(dir, name), "utf8");

type Criterion = { id: string; name: string; weight: number; min?: number };
type Requirement = { id: string; name: string };
export type CriteriaFile = { maxScore: number; requirements: Requirement[]; criteria: Criterion[]; thresholds: { prototype: number; review: number } };

export function loadCriteria(): CriteriaFile {
  return JSON.parse(read(KNOWLEDGE, "criteria.json")) as CriteriaFile;
}

/** Plain English names for the criteria, shown to the creator (not their definitions). */
export const CRITERION_LABELS: Record<string, string> = {
  icon: "Clear icon and hook",
  genre: "Genre with room",
  action: "Fun core action",
  emptyServer: "Works with few players",
  comeBack: "Reasons to come back",
  social: "Playing with others",
  depthCost: "Depth for the effort",
  spend: "Fair ways to spend",
  execution: "Buildable by a small team",
};

export type Idea = {
  title: string;
  pitch: string;
  coreAction: string;
  firstMinute: string;
  loop: string;
  comeBack: string;
  social: string;
  monetization: string;
  risks: string;
};

export type Scores = { requirements: Record<string, boolean>; scores: Record<string, number>; reasons: Record<string, string> };

export type Verdict = "toy_test" | "review" | "revise" | "discard" | "fails_requirement";

export type ScoredIdea = {
  idea: Idea;
  total: number;
  verdict: Verdict;
  criteria: { id: string; label: string; score: number; reason: string }[];
  failedRequirements: string[];
};

/** Weighted 0-100 score, gates and verdict. Pure. */
export function evaluate(criteria: CriteriaFile, scores: Scores): { total: number; verdict: Verdict; failedRequirements: string[] } {
  const failedRequirements = criteria.requirements.filter((r) => scores.requirements[r.id] !== true).map((r) => r.id);
  let total = 0;
  let gateFailed = false;
  for (const c of criteria.criteria) {
    const raw = scores.scores[c.id];
    const s = Number.isFinite(raw) ? Math.max(0, Math.min(criteria.maxScore, Math.round(raw))) : 0;
    total += (c.weight * s) / criteria.maxScore;
    if (c.min !== undefined && s < c.min) gateFailed = true;
  }
  total = Math.round(total);
  let verdict: Verdict;
  if (failedRequirements.length > 0) verdict = "fails_requirement";
  else if (gateFailed) verdict = total >= criteria.thresholds.review ? "revise" : "discard";
  else if (total >= criteria.thresholds.prototype) verdict = "toy_test";
  else if (total >= criteria.thresholds.review) verdict = "review";
  else verdict = "discard";
  return { total, verdict, failedRequirements };
}

const text = (s: string) => ({ type: "string", description: s });

function ideaSchema() {
  return {
    type: "object",
    properties: {
      title: text("Short game title."),
      pitch: text("One line."),
      coreAction: text("What the player does every few seconds."),
      firstMinute: text("What happens in the first minute."),
      loop: text("The session loop."),
      comeBack: text("Why players come back tomorrow."),
      social: text("How players play together."),
      monetization: text("Developer products and passes."),
      risks: text("The main risks."),
    },
    required: ["title", "pitch", "coreAction", "firstMinute", "loop", "comeBack", "social", "monetization", "risks"],
    additionalProperties: false,
  };
}

function scoreSchema(criteria: CriteriaFile) {
  const bools = Object.fromEntries(criteria.requirements.map((r) => [r.id, { type: "boolean" }]));
  const ints = Object.fromEntries(criteria.criteria.map((c) => [c.id, { type: "integer" }]));
  const reasons = Object.fromEntries(criteria.criteria.map((c) => [c.id, { type: "string" }]));
  const obj = (props: Record<string, unknown>) => ({ type: "object", properties: props, required: Object.keys(props), additionalProperties: false });
  return obj({ requirements: obj(bools), scores: obj(ints), reasons: obj(reasons) });
}

function firstJson(message: Anthropic.Beta.BetaMessage): unknown {
  const block = message.content.find((b): b is Anthropic.Beta.BetaTextBlock => b.type === "text");
  if (!block) throw new Error("the model gave no answer");
  return JSON.parse(block.text);
}

/** Languages the app speaks; the concept and the reasons are written in the creator's. */
export const IDEA_LANGUAGES: Record<string, string> = { en: "English", es: "Spanish", pt: "Brazilian Portuguese", zh: "Simplified Chinese" };

/**
 * The players the creator wants (ages and a free note), as one line for the
 * prompts; empty when not given. At most 200 characters, from the app.
 */
export function audienceOf(raw: unknown): string {
  return typeof raw === "string" ? raw.replace(/\s+/g, " ").trim().slice(0, 200) : "";
}

export const audienceLine = (audience: string) => (audience ? `Players the creator wants: ${audience}. Design for them.` : "");

export function languageOf(raw: unknown): string {
  return typeof raw === "string" && raw in IDEA_LANGUAGES ? IDEA_LANGUAGES[raw] : IDEA_LANGUAGES.en;
}

/**
 * An idea at or above this total on the first pass gets two more blind
 * scorers and the median counts (knowledge/BLIND_SCORING.md): near the cut,
 * one reviewer's mood should not decide. Below it, one pass is enough.
 */
export const SECOND_PASS_AT = 48;

/** Automatic improvements one idea may get; after that it is cheaper to write a new idea than to insist. */
export const MAX_REVISIONS = 3;
/** Versions one idea may reach through changes the creator asks for (each one is scored again). */
export const MAX_EDITS = 10;

/**
 * The median of each criterion and the majority of each requirement over
 * several scorers. Each reason comes from a scorer who gave the median. Pure.
 */
export function medianScores(criteria: CriteriaFile, all: Scores[]): Scores {
  const clamp = (raw: number) => (Number.isFinite(raw) ? Math.max(0, Math.min(criteria.maxScore, Math.round(raw))) : 0);
  const requirements = Object.fromEntries(criteria.requirements.map((r) => [r.id, all.filter((s) => s.requirements[r.id] === true).length * 2 > all.length]));
  const scores: Record<string, number> = {};
  const reasons: Record<string, string> = {};
  for (const c of criteria.criteria) {
    const sorted = all.map((s) => clamp(s.scores[c.id])).sort((a, b) => a - b);
    const median = sorted[Math.floor((sorted.length - 1) / 2)];
    scores[c.id] = median;
    reasons[c.id] = (all.find((s) => clamp(s.scores[c.id]) === median) ?? all[0]).reasons[c.id] ?? "";
  }
  return { requirements, scores, reasons };
}

export type Call = (system: string, user: string, schema: Record<string, unknown>, onText?: (text: string) => void) => Promise<unknown>;
export type Spent = { costUsd: number; model: string; tokens: Tokens };

/** Where an idea being written is: the concept, the blind score, the two extra scorers. */
export type IdeaStage = "concept" | "scoring" | "second_opinion";

/**
 * Live progress for the creator's screen: the stage, and the concept's JSON
 * as the model writes it (the caller shows only the finished fields, through
 * `partialFields`, after the leak check). Needs a streaming model call.
 */
export type IdeaLive = { stream?: StreamMessage; onStage: (stage: IdeaStage) => void; onConcept: (text: string) => void };

/** The concept fields, in the order the schema asks for them. */
export const IDEA_FIELDS = ["title", "pitch", "coreAction", "firstMinute", "loop", "comeBack", "social", "monetization", "risks", "changes"] as const;

/**
 * The string fields readable so far in a JSON object still being written:
 * finished values, and the one being written (cut at the last whole
 * character). Pure; anything it cannot read yet is left out.
 */
export function partialFields(text: string, keys: readonly string[] = IDEA_FIELDS): Record<string, string> {
  const out: Record<string, string> = {};
  for (const key of keys) {
    const start = new RegExp(`"${key}"\\s*:\\s*"`).exec(text);
    if (!start) continue;
    let i = start.index + start[0].length;
    let raw = "";
    let closed = false;
    while (i < text.length) {
      const c = text[i];
      if (c === "\\") {
        // An escape cut in the middle is left for the next piece of text.
        const unicode = text[i + 1] === "u";
        const size = unicode ? 6 : 2;
        if (i + size > text.length) break;
        raw += text.slice(i, i + size);
        i += size;
        continue;
      }
      if (c === '"') {
        closed = true;
        break;
      }
      raw += c;
      i += 1;
    }
    try {
      const value = JSON.parse(`"${raw}"`) as string;
      if (value || closed) out[key] = value;
    } catch {
      // not readable yet
    }
  }
  return out;
}

const reference = () => `## Criteria (criteria.json)\n${read(KNOWLEDGE, "criteria.json")}\n\n## Criteria explained (CRITERIA.md)\n${read(KNOWLEDGE, "CRITERIA.md")}\n\n## Market (MARKET.md)\n${read(KNOWLEDGE, "MARKET.md")}`;

/** Model calls that answer in JSON, with what they cost added up. */
function meter(createMessage: CreateMessage, stream?: StreamMessage): { call: Call; spent: Spent } {
  const spent: Spent = { costUsd: 0, model: DEFAULT_MODEL, tokens: { input: 0, output: 0, cacheWrite: 0, cacheRead: 0 } };
  const call: Call = async (system, user, schema, onText) => {
    let written = "";
    const params = {
      model: DEFAULT_MODEL,
      max_tokens: 8000,
      system,
      messages: [{ role: "user", content: user }],
      output_config: { effort: "medium", format: { type: "json_schema", schema } },
      // The system prompt (instructions, criteria, market) is the same for
      // every idea: cached, the next ideas pay about a tenth for it.
      cache_control: { type: "ephemeral" },
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
    } as Anthropic.Beta.Messages.MessageCreateParamsNonStreaming;
    const response =
      onText && stream
        ? await stream(params, (delta) => {
            written += delta;
            onText(written);
          })
        : await createMessage(params);
    const used = tokensOf(response.usage);
    spent.costUsd += costUsd(response.model, used);
    spent.model = response.model;
    for (const key of Object.keys(spent.tokens) as (keyof Tokens)[]) spent.tokens[key] += used[key];
    if (response.stop_reason === "refusal") throw new Error("the model declined this request");
    return firstJson(response);
  };
  return { call, spent };
}

/**
 * One model call answered by the creator's own AI account: the app runs it
 * (Claude Code on the creator's plan) and sends back the JSON. Nothing is
 * charged.
 */
export type OwnAsk = (system: string, user: string, schema: Record<string, unknown>) => Promise<unknown>;
/** Where the model calls of one idea go: PilotBlox's account (charged) or the creator's own. */
export type IdeaSource = CreateMessage | { own: OwnAsk };

export const OWN_IDEA_MODEL = "own-claude";
/** The longest text kept from one field the creator's computer sends back. */
export const MAX_OWN_FIELD = 6_000;

/**
 * An answer from the creator's computer, kept to what the schema asks for:
 * known properties only, strings capped, numbers and booleans checked. It
 * comes from outside, so nothing else gets through. Pure.
 */
export function fitSchema(value: unknown, schema: Record<string, unknown>): unknown {
  switch (schema.type) {
    case "object": {
      const props = (schema.properties ?? {}) as Record<string, Record<string, unknown>>;
      const v = value && typeof value === "object" && !Array.isArray(value) ? (value as Record<string, unknown>) : {};
      return Object.fromEntries(Object.entries(props).map(([key, sub]) => [key, fitSchema(v[key], sub)]));
    }
    case "string":
      return typeof value === "string" ? value.slice(0, MAX_OWN_FIELD) : "";
    case "integer":
    case "number": {
      const n = typeof value === "number" ? value : Number(value);
      return Number.isFinite(n) ? (schema.type === "integer" ? Math.round(n) : n) : 0;
    }
    case "boolean":
      return value === true;
    default:
      return null;
  }
}

/** Calls answered by the creator's own account: nothing spent on ours. */
function ownMeter(ask: OwnAsk): { call: Call; spent: Spent } {
  const spent: Spent = { costUsd: 0, model: OWN_IDEA_MODEL, tokens: { input: 0, output: 0, cacheWrite: 0, cacheRead: 0 } };
  const call: Call = async (system, user, schema) => fitSchema(await ask(system, user, schema), schema);
  return { call, spent };
}

export const metered = (source: IdeaSource, stream?: StreamMessage) => (typeof source === "function" ? meter(source, stream) : ownMeter(source.own));

/**
 * Scores a concept blind: each scorer sees the concept only, never who wrote
 * it, an earlier version or any other score. One pass, and two more with the
 * median when the first lands near or above the cut.
 */
async function blindScore(call: Call, criteria: CriteriaFile, idea: Idea, language: string, live?: IdeaLive): Promise<ScoredIdea> {
  const system = `${read(SKILLS, "idea-score.md")}\n\n${reference()}\n\n${confidentialNote()}`;
  const one = async () => (await call(system, `Concept to score:\n${JSON.stringify(idea, null, 2)}\n\nWrite the reasons in ${language}.`, scoreSchema(criteria))) as Scores;
  live?.onStage("scoring");
  let scores = await one();
  if (evaluate(criteria, scores).total >= SECOND_PASS_AT) {
    live?.onStage("second_opinion");
    scores = medianScores(criteria, [scores, ...(await Promise.all([one(), one()]))]);
  }
  return {
    idea,
    ...evaluate(criteria, scores),
    criteria: criteria.criteria.map((c) => ({ id: c.id, label: CRITERION_LABELS[c.id] ?? c.id, score: scores.scores[c.id] ?? 0, reason: scores.reasons[c.id] ?? "" })),
  };
}

/** Writes and scores one idea. Returns it with the cost of every call. */
export async function newIdea(source: IdeaSource, theme: string | undefined, language = "English", live?: IdeaLive, audience = ""): Promise<ScoredIdea & Spent> {
  const criteria = loadCriteria();
  const { call, spent } = metered(source, live?.stream);
  live?.onStage("concept");
  const idea = (await call(
    `${read(SKILLS, "idea-new.md")}\n\n${reference()}\n\n${confidentialNote()}`,
    [theme?.trim() ? `Theme from the creator: ${theme.trim().slice(0, 500)}` : "No theme: choose one.", audienceLine(audience), `Write every field in ${language}.`].filter(Boolean).join("\n"),
    ideaSchema(),
    live?.onConcept,
  )) as Idea;
  const scored = await blindScore(call, criteria, idea, language, live);
  return { ...scored, ...spent };
}

/**
 * Improves an idea where its score was weakest and scores the new concept
 * blind. The improver sees the old concept and the reviewer's sentences; the
 * new scorers see only the new concept.
 */
export async function reviseIdea(
  source: IdeaSource,
  previous: Pick<ScoredIdea, "idea" | "total" | "criteria" | "failedRequirements">,
  focus: string | undefined,
  language = "English",
  live?: IdeaLive,
  change?: string,
  audience = "",
): Promise<ScoredIdea & Spent & { changes: string }> {
  const criteria = loadCriteria();
  const { call, spent } = metered(source, live?.stream);
  const schema = ideaSchema();
  live?.onStage("concept");
  const revised = (await call(
    `${read(SKILLS, "idea-review.md")}\n\n${reference()}\n\n${confidentialNote()}`,
    [
      `Concept to improve:\n${JSON.stringify(previous.idea, null, 2)}`,
      `Its score: ${previous.total} of 100.`,
      `The reviewer, per criterion (0 to ${criteria.maxScore}):\n${previous.criteria.map((c) => `- ${c.id} (${c.label}): ${c.score}. ${c.reason}`).join("\n")}`,
      previous.failedRequirements.length ? `Failed requirements: ${previous.failedRequirements.join(", ")}.` : "",
      change?.trim() ? `Change the creator asks for: ${change.trim().slice(0, 1000)}` : "",
      focus?.trim() ? `Focus from the creator: ${focus.trim().slice(0, 500)}` : "",
      audienceLine(audience),
      `Write every field in ${language}.`,
    ]
      .filter(Boolean)
      .join("\n\n"),
    { ...schema, properties: { ...schema.properties, changes: text("What changed in the game and why, in two or three plain sentences for the creator.") }, required: [...schema.required, "changes"] },
    live?.onConcept,
  )) as Idea & { changes: string };
  const { changes, ...idea } = revised;
  const scored = await blindScore(call, criteria, idea, language, live);
  return { ...scored, ...spent, changes: String(changes ?? "") };
}

export class IdeaStore {
  constructor(private readonly db: Db) {}

  async save(
    accountId: string,
    scored: ScoredIdea & { costUsd: number },
    allowance: { free: boolean; machine: string | null } = { free: false, machine: null },
    revision: { of: string; changes: string } | null = null,
  ): Promise<string> {
    const [row] = await this.db.query<{ id: string }>(
      "INSERT INTO ideas (account_id, idea, criteria, total, verdict, cost_usd, free, machine_hash, revision_of, changes) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING id",
      [
        accountId,
        JSON.stringify(scored.idea),
        JSON.stringify({ criteria: scored.criteria, failedRequirements: scored.failedRequirements }),
        scored.total,
        scored.verdict,
        scored.costUsd,
        allowance.free,
        allowance.machine,
        revision?.of ?? null,
        revision?.changes ?? null,
      ],
    );
    return row.id;
  }

  /** One of the account's ideas as it was scored, and how many revisions led to it. */
  async one(accountId: string, id: string): Promise<(Pick<ScoredIdea, "idea" | "total" | "criteria" | "failedRequirements"> & { revisions: number }) | null> {
    const [row] = await this.db.query<{ idea: Idea; criteria: { criteria: ScoredIdea["criteria"]; failedRequirements: string[] }; total: number }>(
      "SELECT idea, criteria, total FROM ideas WHERE id = $1 AND account_id = $2 AND verdict <> 'withheld'",
      [id, accountId],
    );
    if (!row) return null;
    const [chain] = await this.db.query<{ n: number }>(
      "WITH RECURSIVE chain AS (SELECT id, revision_of FROM ideas WHERE id = $1 UNION ALL SELECT i.id, i.revision_of FROM ideas i JOIN chain c ON i.id = c.revision_of) SELECT count(*)::int AS n FROM chain",
      [id],
    );
    return { idea: row.idea, total: row.total, criteria: row.criteria.criteria ?? [], failedRequirements: row.criteria.failedRequirements ?? [], revisions: Math.max(0, (chain?.n ?? 1) - 1) };
  }

  /** An idea that was not shown (it leaked the instructions): only its cost is kept. */
  async withhold(accountId: string, costUsd: number, allowance: { free: boolean; machine: string | null } = { free: false, machine: null }): Promise<void> {
    await this.db.query("INSERT INTO ideas (account_id, idea, criteria, total, verdict, cost_usd, free, machine_hash) VALUES ($1, '{}', '{}', 0, 'withheld', $2, $3, $4)", [
      accountId,
      costUsd,
      allowance.free,
      allowance.machine,
    ]);
  }

  async list(accountId: string) {
    const rows = await this.db.query<{ id: string; idea: Idea; criteria: { criteria: ScoredIdea["criteria"]; failedRequirements: string[] }; total: number; verdict: Verdict; created_at: Date; revision_of: string | null; changes: string | null }>(
      "SELECT id, idea, criteria, total, verdict, created_at, revision_of, changes FROM ideas WHERE account_id = $1 AND verdict <> 'withheld' ORDER BY created_at DESC LIMIT 50",
      [accountId],
    );
    return rows.map((r) => ({ id: r.id, idea: r.idea, total: r.total, verdict: r.verdict, ...r.criteria, createdAt: new Date(r.created_at).toISOString(), revisionOf: r.revision_of, changes: r.changes }));
  }

  async count(accountId: string): Promise<number> {
    const rows = await this.db.query<{ n: number }>("SELECT count(*)::int AS n FROM ideas WHERE account_id = $1", [accountId]);
    return rows[0]?.n ?? 0;
  }
}
