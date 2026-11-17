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

const NEW_IDEA_PROMPT =
  "Proponha 3 ideias de projeto novas para o portfólio seguindo portfolio/CRITERIA.md e os dados de portfolio/MARKET.md. " +
  "Para cada uma, crie portfolio/ideas/<id>.md a partir de portfolio/ideas/TEMPLATE.md, com requisitos, viabilidade e previsão. " +
  "As notas não são suas: lance um agente novo que receba só a ficha e as âncoras do CRITERIA.md e pontue às cegas, com uma linha de justificativa por nota (nota 3 só com prova). " +
  "Considere as lições do portfólio no fim do CRITERIA.md. Não escreva código de jogo.";

// What to do with an idea: a prompt for the next step, or null.
export function ideaPrompt(idea: Idea, criteria: ReturnType<typeof readCriteria>, freeSlots: string[]): string | null {
  if (idea.status === "rejected" || idea.status === "prototype") return null;
  if (idea.verdict === "blocked") {
    return `A ideia ${idea.name} (portfolio/ideas/${idea.file}) falha nos requisitos ${idea.failedRequirements.join(", ")} de portfolio/CRITERIA.md. Proponha mudanças no conceito que resolvam isso, ou recomende descartar.`;
  }
  if (idea.verdict === "prototype") {
    const slot = idea.slot ?? freeSlots[0];
    return slot
      ? `Comece o protótipo de ${idea.name} no ${slot}: escreva games/${slot}/PLAN.md detalhado a partir de portfolio/ideas/${idea.file}, com M1 e M2 enxutos para o público 16+, atualize portfolio/slots.json e marque a ideia como prototype. Não publique ao vivo.`
      : `${idea.name} tem nota de protótipo, mas não há slot livre. Compare com os jogos atuais e recomende qual slot reciclar, ou se devo criar um universo novo.`;
  }
  const weakest = [...criteria.criteria]
    .sort((a, b) => (idea.scores[a.id] ?? 0) * b.weight - (idea.scores[b.id] ?? 0) * a.weight)
    .slice(0, 2)
    .map((criterion) => criterion.name.toLowerCase());
  if (idea.verdict === "review") {
    const gates = idea.failedGates.length > 0 ? ` O pilar ${idea.failedGates.join(" e ")} está abaixo do portão.` : "";
    return `A ideia ${idea.name} (portfolio/ideas/${idea.file}) tem nota ${idea.score}, na faixa de revisar.${gates} Proponha mudanças no conceito para melhorar ${weakest.join(" e ")}. Depois peça a um agente novo que reavalie as notas às cegas com as âncoras de portfolio/CRITERIA.md e atualize o arquivo.`;
  }
  return `A ideia ${idea.name} (portfolio/ideas/${idea.file}) tem nota ${idea.score}, abaixo da faixa de revisar. Diga se vale salvar algo dela como tema para outra ideia e marque como rejected com o motivo.`;
}

export function ideasOverview(): IdeasOverview & { prompts: Record<string, string | null> } {
  const criteria = readCriteria();
  const ideas = readIdeas();
  const freeSlots = readSlots()
    .filter((slot) => slot.status === "empty" || slot.status === "dead")
    .map((slot) => slot.slot);
  const prompts: Record<string, string | null> = {};
  for (const idea of ideas) prompts[idea.id] = ideaPrompt(idea, criteria, freeSlots);
  return { criteria, ideas, freeSlots, newIdeaPrompt: NEW_IDEA_PROMPT, prompts };
}

export function knowledge(): Knowledge {
  return { ...readKnowledge(), criteria: readCriteria() };
}
