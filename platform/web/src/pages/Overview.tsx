import {
  ArrowRight,
  CircleDollarSign,
  ClipboardList,
  Gamepad2,
  Target,
  Users,
  Wallet,
} from "lucide-react";
import type { GameOverview, PortfolioOverview } from "../../../shared/types";
import { PromptBox, StatusBadge, VerdictBadge } from "../components/domain";
import { milestoneLabel, minutes, number, percent, usd } from "../format";
import { Card, CardBody, CardHeader, EmptyState, PageHeader, Progress, Stat } from "../ui";

function taskProgress(game: GameOverview): { done: number; total: number } {
  const tasks = game.state?.tasks ?? [];
  return { done: tasks.filter((task) => task.done).length, total: tasks.length };
}

function GamesTable({ games }: { games: GameOverview[] }) {
  return (
    <Card className="overflow-hidden">
      <CardHeader icon={Gamepad2} title="Jogos" description="Um slot por universo. A recomendação segue as regras do portfólio." />
      <div className="overflow-x-auto">
        <table className="w-full min-w-[760px]">
          <thead className="border-b border-zinc-100 bg-zinc-50/60 dark:border-zinc-800 dark:bg-zinc-900/60">
            <tr>
              <th className="table-head">Jogo</th>
              <th className="table-head">Status</th>
              <th className="table-head">Marco</th>
              <th className="table-head whitespace-nowrap text-right">Jogadores 7d</th>
              <th className="table-head text-right">D1</th>
              <th className="table-head text-right">Sessão</th>
              <th className="table-head">Recomendação</th>
              <th className="table-head" />
            </tr>
          </thead>
          <tbody className="divide-y divide-zinc-100 dark:divide-zinc-800">
            {games.map((game) => {
              const progress = taskProgress(game);
              return (
                <tr key={game.slot.slot} className="group hover:bg-zinc-50/80 dark:hover:bg-zinc-800/40">
                  <td className="table-cell">
                    <a href={`#/game/${game.slot.slot}`} className="whitespace-nowrap font-medium text-zinc-900 hover:text-indigo-600 dark:text-zinc-100 dark:hover:text-indigo-400">
                      {game.slot.game ?? "Sem jogo"}
                    </a>
                    <div className="text-xs text-zinc-500 dark:text-zinc-400">{game.slot.slot}</div>
                  </td>
                  <td className="table-cell">
                    <StatusBadge status={game.slot.status} />
                  </td>
                  <td className="table-cell">
                    <div className="max-w-[280px] truncate text-zinc-700 dark:text-zinc-300" title={game.state?.milestone ?? ""}>
                      {milestoneLabel(game.state?.milestone) ?? "—"}
                    </div>
                    {progress.total > 0 && (
                      <div className="mt-1.5 flex items-center gap-2">
                        <div className="w-24">
                          <Progress value={progress.done / progress.total} />
                        </div>
                        <span className="text-xs text-zinc-500">
                          {progress.done}/{progress.total}
                        </span>
                      </div>
                    )}
                  </td>
                  <td className="table-cell text-right tabular-nums">{game.summary ? number(game.summary.players) : "—"}</td>
                  <td className="table-cell text-right tabular-nums">{game.summary ? percent(game.summary.d1Retention) : "—"}</td>
                  <td className="table-cell text-right tabular-nums">{game.summary ? minutes(game.summary.avgSessionMinutes) : "—"}</td>
                  <td className="table-cell">
                    <VerdictBadge verdict={game.recommendation.verdict} />
                  </td>
                  <td className="table-cell text-right">
                    <a href={`#/game/${game.slot.slot}`} className="inline-flex text-zinc-400 group-hover:text-indigo-500" aria-label="Abrir jogo">
                      <ArrowRight className="h-4 w-4" />
                    </a>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </Card>
  );
}

export function Overview({ data }: { data: PortfolioOverview }) {
  const { focus, finance, portfolio, games } = data;
  const withPlayers = games.filter((game) => game.summary);
  const players = withPlayers.reduce((total, game) => total + (game.summary?.players ?? 0), 0);
  const earnedUsd = finance.earnedRobux30d * finance.devExRate;

  return (
    <div className="space-y-8">
      <PageHeader title="Visão geral" description="Estado do portfólio, próxima ação e o que depende de você." />

      <div className="grid grid-cols-2 gap-3 sm:gap-4 xl:grid-cols-4">
        <Stat icon={Gamepad2} label="Jogos" value={games.length} hint={`${withPlayers.length} com jogadores`} />
        <Stat icon={Users} label="Jogadores (7 dias)" value={number(players)} hint={withPlayers.length ? "soma dos jogos no ar" : "nenhum jogo no ar ainda"} />
        <Stat icon={Wallet} label="Robux ganhos (30 dias)" value={number(finance.earnedRobux30d)} hint="estimativa, 70% do gasto" />
        <Stat icon={CircleDollarSign} label="Receita estimada" value={usd(earnedUsd)} hint={`meta ${usd(finance.monthlyGoalUsd)}/mês`} />
      </div>

      {focus && (
        <Card className="overflow-hidden border-indigo-200 dark:border-indigo-500/30">
          <div className="border-b border-indigo-100 bg-gradient-to-r from-indigo-50 to-violet-50 px-5 py-4 dark:border-indigo-500/20 dark:from-indigo-500/10 dark:to-violet-500/10">
            <div className="flex flex-wrap items-center gap-2">
              <Target className="h-4 w-4 text-indigo-600 dark:text-indigo-400" />
              <span className="text-xs font-semibold uppercase tracking-wider text-indigo-700 dark:text-indigo-300">Próxima ação do portfólio</span>
            </div>
            <div className="mt-2 flex flex-wrap items-center gap-2">
              <a href={`#/game/${focus.slot.slot}`} className="text-lg font-semibold text-zinc-900 hover:underline dark:text-zinc-50">
                {focus.slot.game}
              </a>
              <VerdictBadge verdict={focus.recommendation.verdict} />
            </div>
            <p className="mt-1 text-sm text-zinc-600 dark:text-zinc-300">
              <span className="font-medium">{focus.recommendation.title}.</span> {focus.recommendation.reason}
            </p>
          </div>
          <CardBody>
            <PromptBox prompt={focus.recommendation.prompt} id={`focus-${focus.slot.slot}`} />
          </CardBody>
        </Card>
      )}

      <GamesTable games={games} />

      <div className="grid grid-cols-1 items-start gap-6 lg:grid-cols-2">
          <Card>
            <CardHeader icon={CircleDollarSign} title="Meta de renda" description="Projeção de 30 dias a partir dos últimos 7." />
            <CardBody className="space-y-4">
              <div>
                <div className="mb-1.5 flex justify-between text-sm">
                  <span className="text-zinc-600 dark:text-zinc-300">Meta mensal</span>
                  <span className="font-medium tabular-nums">
                    {usd(earnedUsd)} <span className="text-zinc-400">/ {usd(finance.monthlyGoalUsd)}</span>
                  </span>
                </div>
                <Progress value={earnedUsd / finance.monthlyGoalUsd} tone="green" />
              </div>
              <div>
                <div className="mb-1.5 flex justify-between text-sm">
                  <span className="text-zinc-600 dark:text-zinc-300">Mínimo para sacar (DevEx)</span>
                  <span className="font-medium tabular-nums">
                    {number(finance.earnedRobux30d)} <span className="text-zinc-400">/ {number(finance.devExMinimum)}</span>
                  </span>
                </div>
                <Progress value={finance.earnedRobux30d / finance.devExMinimum} />
              </div>
            </CardBody>
          </Card>

          <Card>
            <CardHeader icon={ClipboardList} title="Aguardando você" description="Só você pode fazer estes passos." />
            {portfolio.waitingOnHuman.length === 0 ? (
              <EmptyState icon={ClipboardList} title="Nada pendente" />
            ) : (
              <ol className="divide-y divide-zinc-100 dark:divide-zinc-800">
                {portfolio.waitingOnHuman.map((item, index) => (
                  <li key={index} className="flex gap-3 px-5 py-3 text-sm">
                    <span className="mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-zinc-100 text-[11px] font-semibold text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300">
                      {index + 1}
                    </span>
                    <span className="text-zinc-700 dark:text-zinc-300">{item.replace(/\*\*/g, "").replace(/`/g, "")}</span>
                  </li>
                ))}
              </ol>
            )}
          </Card>
      </div>
    </div>
  );
}
