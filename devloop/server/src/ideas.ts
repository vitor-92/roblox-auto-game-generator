// Game ideas: one model call writes the concept, a second one scores it
// blind against our criteria, and the score is computed here from
// knowledge/criteria.json. Criteria texts, anchors and market notes stay on
// the server; the creator gets the concept, the total, the verdict and one
// sentence per criterion.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import type Anthropic from "@anthropic-ai/sdk";
import { costUsd, tokensOf, type CreateMessage, DEFAULT_MODEL, type Tokens } from "./agent.js";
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

/** Writes and scores one idea. Returns it with the cost of both calls. */
/** Languages the app speaks; the concept and the reasons are written in the creator's. */
export const IDEA_LANGUAGES: Record<string, string> = { en: "English", es: "Spanish", pt: "Brazilian Portuguese", zh: "Simplified Chinese" };

export function languageOf(raw: unknown): string {
  return typeof raw === "string" && raw in IDEA_LANGUAGES ? IDEA_LANGUAGES[raw] : IDEA_LANGUAGES.en;
}

export async function newIdea(createMessage: CreateMessage, theme: string | undefined, language = "English"): Promise<ScoredIdea & { costUsd: number; model: string; tokens: Tokens }> {
  const criteria = loadCriteria();
  const reference = `## Criteria (criteria.json)\n${read(KNOWLEDGE, "criteria.json")}\n\n## Criteria explained (CRITERIA.md)\n${read(KNOWLEDGE, "CRITERIA.md")}\n\n## Market (MARKET.md)\n${read(KNOWLEDGE, "MARKET.md")}`;
  let cost = 0;
  let model: string = DEFAULT_MODEL;
  const tokens: Tokens = { input: 0, output: 0, cacheWrite: 0, cacheRead: 0 };
  const call = async (system: string, user: string, schema: Record<string, unknown>) => {
    const response = await createMessage({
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
    } as Anthropic.Beta.Messages.MessageCreateParamsNonStreaming);
    const used = tokensOf(response.usage);
    cost += costUsd(response.model, used);
    model = response.model;
    for (const key of Object.keys(tokens) as (keyof Tokens)[]) tokens[key] += used[key];
    if (response.stop_reason === "refusal") throw new Error("the model declined this request");
    return firstJson(response);
  };

  const idea = (await call(
    `${read(SKILLS, "idea-new.md")}\n\n${reference}\n\n${confidentialNote()}`,
    `${theme?.trim() ? `Theme from the creator: ${theme.trim().slice(0, 500)}` : "No theme: choose one."}\nWrite every field in ${language}.`,
    ideaSchema(),
  )) as Idea;

  // Blind: the scorer sees the concept only, never who wrote it or any earlier score.
  const scores = (await call(`${read(SKILLS, "idea-score.md")}\n\n${reference}\n\n${confidentialNote()}`, `Concept to score:\n${JSON.stringify(idea, null, 2)}\n\nWrite the reasons in ${language}.`, scoreSchema(criteria))) as Scores;
  const result = evaluate(criteria, scores);
  return {
    idea,
    ...result,
    criteria: criteria.criteria.map((c) => ({ id: c.id, label: CRITERION_LABELS[c.id] ?? c.id, score: scores.scores[c.id] ?? 0, reason: scores.reasons[c.id] ?? "" })),
    costUsd: cost,
    model,
    tokens,
  };
}

export class IdeaStore {
  constructor(private readonly db: Db) {}

  async save(accountId: string, scored: ScoredIdea & { costUsd: number }, allowance: { free: boolean; machine: string | null } = { free: false, machine: null }): Promise<string> {
    const [row] = await this.db.query<{ id: string }>(
      "INSERT INTO ideas (account_id, idea, criteria, total, verdict, cost_usd, free, machine_hash) VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id",
      [accountId, JSON.stringify(scored.idea), JSON.stringify({ criteria: scored.criteria, failedRequirements: scored.failedRequirements }), scored.total, scored.verdict, scored.costUsd, allowance.free, allowance.machine],
    );
    return row.id;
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
    const rows = await this.db.query<{ id: string; idea: Idea; criteria: { criteria: ScoredIdea["criteria"]; failedRequirements: string[] }; total: number; verdict: Verdict; created_at: Date }>(
      "SELECT id, idea, criteria, total, verdict, created_at FROM ideas WHERE account_id = $1 AND verdict <> 'withheld' ORDER BY created_at DESC LIMIT 50",
      [accountId],
    );
    return rows.map((r) => ({ id: r.id, idea: r.idea, total: r.total, verdict: r.verdict, ...r.criteria, createdAt: new Date(r.created_at).toISOString() }));
  }

  async count(accountId: string): Promise<number> {
    const rows = await this.db.query<{ n: number }>("SELECT count(*)::int AS n FROM ideas WHERE account_id = $1", [accountId]);
    return rows[0]?.n ?? 0;
  }
}
