// Builds the portfolio and game views the web app shows: repository state,
// metrics (only for games that are out: private-test or live) and the
// decision engine's recommendation.

import { readFileSync } from "node:fs";
import { join } from "node:path";
import type {
  DayMetrics,
  Idea,
  IdeasOverview,
  Knowledge,
  GameDetail,
  GameOverview,
  PortfolioOverview,
  Slot,
} from "../shared/types.js";
import { readMetrics } from "./cloud.js";
import { decide, pickFocus, type Rules } from "./decision.js";
import { readCriteria, readIdeas, readKnowledge } from "./ideas.js";
import { summarize } from "./metrics.js";
import { ROOT, readGamePlan, readGameState, readPortfolioState, readSlots } from "./repo.js";

const CACHE_MS = 10 * 60 * 1000;
const cache = new Map<string, { at: number; days: DayMetrics[] }>();

export function readRules(): Rules {
  return JSON.parse(readFileSync(join(ROOT, "platform", "rules.json"), "utf8")) as Rules;
}

function hasPlayers(slot: Slot): boolean {
  return slot.status === "private-test" || slot.status === "live";
}

export function clearCache() {
  cache.clear();
}

async function metricsFor(slot: Slot, days: number): Promise<{ days: DayMetrics[]; error: string | null }> {
  if (!hasPlayers(slot) || !slot.gameKey) return { days: [], error: null };
  const key = `${slot.slot}:${days}`;
  const cached = cache.get(key);
  if (cached && Date.now() - cached.at < CACHE_MS) return { days: cached.days, error: null };
  try {
    const result = await readMetrics(slot, days);
    cache.set(key, { at: Date.now(), days: result });
    return { days: result, error: null };
  } catch (error) {
    return { days: [], error: error instanceof Error ? error.message : String(error) };
  }
}

async function overview(slot: Slot, rules: Rules, days: number): Promise<GameOverview & { days: DayMetrics[] }> {
  const state = readGameState(slot.slot);
  const metrics = await metricsFor(slot, days);
  const summary = hasPlayers(slot) && !metrics.error ? summarize(metrics.days) : null;
  return {
    slot,
    state,
    summary,
    metricsError: metrics.error,
    recommendation: decide(slot, state, summary, rules),
    days: metrics.days,
  };
}

export async function portfolio(): Promise<PortfolioOverview> {
  const rules = readRules();
  const games = await Promise.all(readSlots().map((slot) => overview(slot, rules, rules.windowDays)));
  const robuxWindow = games.reduce((total, game) => total + (game.summary?.robux ?? 0), 0);
  const robux30d = Math.round((robuxWindow / rules.windowDays) * 30);
  const focus = pickFocus(games);
  return {
    generatedAt: new Date().toISOString(),
    games: games.map(({ days: _days, ...game }) => game),
    focus: focus ? (({ days: _days, ...game }) => game)(focus) : null,
    portfolio: readPortfolioState(),
    finance: {
      robux30d,
      earnedRobux30d: Math.round(robux30d * rules.creatorShare),
      devExMinimum: rules.devExMinimum,
      monthlyGoalUsd: rules.monthlyGoalUsd,
      devExRate: rules.devExRate,
    },
  };
}

export async function gameDetail(slotId: string, days: number): Promise<GameDetail | null> {
  const slot = readSlots().find((entry) => entry.slot === slotId);
  if (!slot) return null;
  const game = await overview(slot, readRules(), days);
  return { ...game, plan: readGamePlan(slot.slot) };
}

// Prompts hand the work to the repository's skills (.claude/skills), which
// carry the full procedure: reading criteria and market, blind scoring by a
// fresh agent, updating the idea file and recording the decision.
const NEW_IDEA_PROMPT = "/idea-new";

function prototypePrompt(idea: Idea, chosenNow: boolean): string {
  const choose = chosenNow ? `Escolhi ${idea.name} para protótipo: mude o status para chosen em portfolio/ideas/${idea.file} e registre a decisão. Depois construa` : `Construa`;
  return `${choose} o protótipo de ${idea.name} (portfolio/ideas/${idea.file}, escolhida): use um slot empty ou dead de portfolio/slots.json ou crie um universo novo (regra no CLAUDE.md); monte games/<nn>-${idea.id}/ a partir de toys/${idea.id}/, com PLAN.md, STATE.md, testes e o M1 jogável; registre o slot e publique como versão salva.`;
}

function reviewPrompt(idea: Idea, criteria: ReturnType<typeof readCriteria>): string {
  if (idea.failedGates.length > 0) return `/idea-review ${idea.id} ${idea.failedGates.join(" e ").toLowerCase()}`;
  // Focus on the criteria losing the most points (weight x distance to the
  // most a concept can score on paper).
  const top = criteria.paperMax ?? criteria.maxScore ?? 3;
  const weakest = [...criteria.criteria]
    .sort((a, b) => b.weight * (top - (idea.scores[b.id] ?? 0)) - a.weight * (top - (idea.scores[a.id] ?? 0)))
    .slice(0, 2)
    .map((criterion) => criterion.name.toLowerCase());
  return `/idea-review ${idea.id} ${weakest.join(" e ")}`;
}

// The next steps for an idea, in order. The panel shows the first one the
// user has not marked done, so marking a step done reveals the next; once
// Claude has done the work, the idea file changes and the list starts later.
export function ideaSteps(idea: Idea, criteria: ReturnType<typeof readCriteria>, _freeSlots: string[]): string[] {
  if (idea.status === "rejected") return [];
  // A game already in a slot is followed from its game page.
  if (idea.status === "prototype") return [];
  if (idea.status === "chosen") return [prototypePrompt(idea, false)];
  if (idea.verdict === "blocked") {
    const names = idea.failedRequirements.map((id) => criteria.requirements.find((r) => r.id === id)?.name ?? id);
    return [`/idea-review ${idea.id} requisito falhando: ${names.join(", ")}`];
  }
  if (idea.verdict === "prototype" || idea.toy !== "none") {
    // Since criteria v3 the top band earns a toy test, and the test decides.
    const toy = `Faça o teste de brinquedo de ${idea.name} (portfolio/CRITERIA.md, "Teste de brinquedo"): só a ação de 30 segundos de portfolio/ideas/${idea.file}, em formas cinzas, em toys/${idea.id}/, pronta para eu jogar 20 minutos no celular. Sem loja, sem progressão, sem slot novo. Registre o resultado na ficha.`;
    const result = `Joguei o brinquedo de ${idea.name} (toys/${idea.id}/). Como foi: [escreva aqui quanto tempo jogou, se quis continuar, se os controles responderam, o que travou ou deu erro]. Registre o resultado na seção "Teste de brinquedo" de portfolio/ideas/${idea.file} pela regra de portfolio/CRITERIA.md (passou: ação central vai a 4) e rode /idea-review ${idea.id} com o que o teste mostrou.`;
    const failed = `O brinquedo de ${idea.name} não passou (portfolio/ideas/${idea.file}). Diga se vale mudar a ação central e testar de novo, ou recomende descartar, com o motivo e o que vale guardar como tema.`;
    if (idea.toy === "failed") return [failed];
    if (idea.toy === "passed") return [prototypePrompt(idea, true)];
    if (idea.toy === "built") return [result, prototypePrompt(idea, true)];
    return [toy, result, prototypePrompt(idea, true)];
  }
  return [reviewPrompt(idea, criteria)];
}

// The first step, or null (kept for callers that want one prompt).
export function ideaPrompt(idea: Idea, criteria: ReturnType<typeof readCriteria>, freeSlots: string[]): string | null {
  return ideaSteps(idea, criteria, freeSlots)[0] ?? null;
}

export function ideasOverview(): IdeasOverview & { prompts: Record<string, string[]> } {
  const criteria = readCriteria();
  const ideas = readIdeas();
  const freeSlots = readSlots()
    .filter((slot) => slot.status === "empty" || slot.status === "dead")
    .map((slot) => slot.slot);
  const prompts: Record<string, string[]> = {};
  for (const idea of ideas) prompts[idea.id] = ideaSteps(idea, criteria, freeSlots);
  return { criteria, ideas, freeSlots, newIdeaPrompt: NEW_IDEA_PROMPT, prompts };
}

export function knowledge(): Knowledge {
  return { ...readKnowledge(), criteria: readCriteria() };
}
