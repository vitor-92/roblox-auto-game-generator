// Decision engine: applies the portfolio rules (rules.json, mirroring
// portfolio/PLAN.md) to one game and returns what to do next, why, and a
// prompt ready to paste into Claude Code. Pure, so it is unit tested.

import type { GameState, MetricsSummary, Recommendation, Slot } from "../shared/types.js";

export interface Rules {
  windowDays: number;
  minSessions: number;
  minimum: { d1: number; d7: number; sessionMinutes: number; payerRate: number };
  goal: { d1: number; d7: number; sessionMinutes: number; payerRate: number };
  maxRounds: number;
  maxErrorsPerSession: number;
  devExRate: number;
  devExMinimum: number;
  creatorShare: number;
  monthlyGoalUsd: number;
}

const percent = (value: number | null) => (value === null ? "?" : `${Math.round(value * 1000) / 10}%`);
const minutes = (value: number | null) => (value === null ? "?" : `${value} min`);

function nextTask(state: GameState | null): string | null {
  return state?.tasks.find((task) => !task.done)?.text ?? null;
}

// Task line trimmed for a one-line reason.
function shortTask(text: string): string {
  const plain = text.replace(/`/g, "");
  return plain.length > 140 ? plain.slice(0, 137) + "..." : plain;
}

// Bugs the team marked as low priority ("Baixo: ...") stay listed but do
// not take the portfolio's focus.
export function urgentBugs(state: GameState | null): string[] {
  return (state?.bugs ?? []).filter((bug) => !/^baixo\b/i.test(bug));
}

type Draft = Omit<Recommendation, "steps"> & { steps?: string[] };

// What to do next, plus the prompts after it: the panel shows the first step
// the user has not marked done.
export function decide(
  slot: Slot,
  state: GameState | null,
  summary: MetricsSummary | null,
  rules: Rules,
): Recommendation {
  const draft = decideDraft(slot, state, summary, rules);
  const steps = draft.steps ?? [draft.prompt];
  return { ...draft, prompt: steps[0], steps };
}

function decideDraft(
  slot: Slot,
  state: GameState | null,
  summary: MetricsSummary | null,
  rules: Rules,
): Draft {
  const name = slot.game ?? slot.slot;
  const id = slot.slot;

  if (slot.status === "dead") {
    return {
      verdict: "kill",
      title: "Encerrado",
      reason: `${name} foi encerrado; o slot pode receber um conceito novo.`,
      prompt: `O ${id} está encerrado. Se houver ideia com nota de protótipo em portfolio/ideas, recomende a melhor para ele; se não houver, rode /idea-new.`,
      priority: 1,
    };
  }

  if (slot.status === "empty") {
    return {
      verdict: "build",
      title: "Slot vazio",
      reason: "Nenhum jogo neste slot.",
      prompt: `O ${id} está vazio. Se houver ideia com nota de protótipo em portfolio/ideas, recomende a melhor para ele; se não houver, rode /idea-new.`,
      priority: 2,
    };
  }

  if (slot.status === "planned" || slot.status === "building") {
    const bugs = urgentBugs(state);
    if (bugs.length > 0) {
      return {
        verdict: "fix",
        title: "Corrigir bugs",
        reason: `${bugs.length} bug(s) aberto(s) em games/${id}/STATE.md.`,
        prompt: `/cycle ${id} bugs`,
        priority: 7,
      };
    }
    const task = nextTask(state);
    // One step per open task, in the order of STATE.md.
    const open = (state?.tasks ?? []).filter((entry) => !entry.done).slice(0, 5);
    return {
      steps: open.length > 0 ? open.map((entry) => `/cycle ${id} ${shortTask(entry.text)}`) : undefined,
      verdict: "build",
      title: slot.status === "planned" ? "Começar a construir" : "Continuar construindo",
      reason: task ? `Próxima tarefa: ${shortTask(task)}` : "Sem tarefas abertas no STATE.md; definir o próximo marco.",
      prompt: task
        ? `/cycle ${id}`
        : `No ${id} (${name}) não há tarefas abertas em games/${id}/STATE.md. Leia o PLAN.md, registre as tarefas do próximo marco no STATE.md e comece a primeira.`,
      priority: slot.status === "building" ? 5 : 3,
    };
  }

  // private-test or live: decide from data.
  if (!slot.gameKey) {
    return {
      verdict: "collect",
      title: "Ligar as métricas",
      reason: "O jogo não grava métricas no formato do portfólio, então não há dados para decidir.",
      prompt: `O ${name} (${id}) não tem gameKey em portfolio/slots.json nem grava em <gameKey>_metrics_v1. Ligue as métricas do portfólio nele (módulo Metrics de shared/src ou um equivalente dentro do jogo: sessões, minutos, novos jogadores, retorno D1 e D7, Robux, erros), defina o gameKey e valide com ./scripts/metrics.ps1 ${id}.`,
      priority: 6,
    };
  }
  if (!summary) {
    return {
      verdict: "collect",
      title: "Sem métricas",
      reason: "Não foi possível ler as métricas deste jogo.",
      prompt: `Rode ./scripts/metrics.ps1 ${id} e veja por que as métricas do ${name} não aparecem (chave de API, gameKey, Metrics.start no servidor).`,
      priority: 6,
    };
  }

  if (summary.errorsPerSession !== null && summary.errorsPerSession > rules.maxErrorsPerSession) {
    return {
      verdict: "fix",
      title: "Erros demais",
      reason: `${summary.errorsPerSession} erros por sessão (limite ${rules.maxErrorsPerSession}).`,
      prompt: `/cycle ${id} bugs — priorize os erros mais frequentes de ./scripts/metrics.ps1 ${id}`,
      priority: 9,
    };
  }

  if (summary.sessions < rules.minSessions) {
    return {
      verdict: "collect",
      title: "Coletar dados",
      reason: `Só ${summary.sessions} sessões em ${summary.days} dias (mínimo ${rules.minSessions} para decidir).`,
      prompt: `O ${name} (${id}) tem poucos dados para decidir. Prepare um plano de anúncio patrocinado com teto baixo para o público 16+ (valor e duração para eu aprovar) e revise ícone, título e descrição para aumentar o clique.`,
      priority: 4,
    };
  }

  const d1 = summary.d1Retention ?? 0;
  const session = summary.avgSessionMinutes ?? 0;
  const metricsLine = `D1 ${percent(summary.d1Retention)}, sessão ${minutes(summary.avgSessionMinutes)}, pagantes ${percent(summary.payerRate)}`;

  if (d1 >= rules.goal.d1 && session >= rules.goal.sessionMinutes) {
    return {
      verdict: "scale",
      title: "Escalar",
      reason: `Acima da meta: ${metricsLine}.`,
      prompt: `O ${name} (${id}) passou da meta (${metricsLine}). Ele vira o foco do portfólio: monte o calendário de atualização semanal, complete a loja com compras pequenas e repetíveis, e prepare a taxa do público mais novo (Kids e Select) para eu aprovar. Registre a decisão em portfolio/STATE.md.`,
      priority: 10,
    };
  }

  const belowMinimum = d1 < rules.minimum.d1 || session < rules.minimum.sessionMinutes;
  const rounds = slot.rounds ?? 0;
  if (belowMinimum && rounds >= rules.maxRounds) {
    return {
      verdict: "kill",
      title: "Encerrar",
      reason: `Abaixo do mínimo após ${rounds} rodadas: ${metricsLine}.`,
      prompt: `O ${name} (${id}) ficou abaixo do mínimo depois de ${rounds} rodadas de ajuste (${metricsLine}). Registre a decisão de encerrar em portfolio/STATE.md, marque o slot como dead em portfolio/slots.json, marque a ideia dele em portfolio/ideas como rejected com o motivo e adicione a lição em "Lições do próprio portfólio" no portfolio/CRITERIA.md.`,
      priority: 6,
    };
  }

  return {
    verdict: "iterate",
    title: belowMinimum ? `Iterar (rodada ${rounds + 1} de ${rules.maxRounds})` : "Iterar até a meta",
    reason: `${belowMinimum ? "Abaixo do mínimo" : "Entre o mínimo e a meta"}: ${metricsLine}.`,
    prompt: `/cycle ${id} data`,
    priority: belowMinimum ? 7 : 8,
  };
}

// The game that deserves the next work cycle: highest priority, ties to
// the one with more players.
export function pickFocus<T extends { recommendation: Recommendation; summary: MetricsSummary | null }>(
  games: T[],
): T | null {
  let best: T | null = null;
  for (const game of games) {
    if (
      !best ||
      game.recommendation.priority > best.recommendation.priority ||
      (game.recommendation.priority === best.recommendation.priority &&
        (game.summary?.players ?? 0) > (best.summary?.players ?? 0))
    ) {
      best = game;
    }
  }
  return best;
}
