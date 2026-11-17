import clsx from "clsx";
import {
  Activity,
  AlertTriangle,
  BarChart3,
  Bug,
  CheckCircle2,
  Circle,
  Clock,
  FileText,
  ListChecks,
  ShieldQuestion,
  Users,
  Wallet,
} from "lucide-react";
import { useEffect, useState } from "react";
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import type { DayMetrics, GameDetail as GameDetailData } from "../../../shared/types";
import { api } from "../api";
import { Markdown } from "../components/Markdown";
import { PromptBox, StatusBadge, VerdictBadge } from "../components/domain";
import { milestoneLabel, minutes, number, percent } from "../format";
import { Card, CardBody, CardHeader, EmptyState, PageHeader, Progress, Skeleton, Stat, Tabs } from "../ui";

type Tab = "overview" | "metrics" | "tasks" | "plan";

function Chart({ data, dataKey, label, format }: { data: DayMetrics[]; dataKey: keyof DayMetrics; label: string; format?: (value: number) => string }) {
  const rows = [...data].reverse().map((day) => ({ day: day.day.slice(5), value: (day[dataKey] as number | null) ?? 0 }));
  return (
    <Card>
      <CardHeader title={label} />
      <div className="h-48 px-2 py-3">
        <ResponsiveContainer width="100%" height="100%">
          <AreaChart data={rows} margin={{ top: 4, right: 12, left: -12, bottom: 0 }}>
            <defs>
              <linearGradient id={`fill-${String(dataKey)}`} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor="#6366f1" stopOpacity={0.25} />
                <stop offset="100%" stopColor="#6366f1" stopOpacity={0} />
              </linearGradient>
            </defs>
            <CartesianGrid strokeDasharray="3 3" stroke="currentColor" className="text-zinc-200 dark:text-zinc-800" vertical={false} />
            <XAxis dataKey="day" tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#71717a" }} />
            <YAxis tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#71717a" }} tickFormatter={format} width={48} />
            <Tooltip
              formatter={(value: number) => [format ? format(value) : value.toLocaleString("pt-BR"), label]}
              contentStyle={{ borderRadius: 8, border: "1px solid #e4e4e7", fontSize: 12 }}
            />
            <Area type="monotone" dataKey="value" stroke="#6366f1" strokeWidth={2} fill={`url(#fill-${String(dataKey)})`} />
          </AreaChart>
        </ResponsiveContainer>
      </div>
    </Card>
  );
}

function totals(days: DayMetrics[], pick: (day: DayMetrics) => [string, number][]): [string, number][] {
  const map = new Map<string, number>();
  for (const day of days) for (const [key, value] of pick(day)) map.set(key, (map.get(key) ?? 0) + value);
  return [...map.entries()].sort((a, b) => b[1] - a[1]);
}

export function GameDetail({ slot }: { slot: string }) {
  const [days, setDays] = useState(14);
  const [tab, setTab] = useState<Tab>("overview");
  const [game, setGame] = useState<GameDetailData | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    setGame(null);
    setError(null);
    api
      .game(slot, days)
      .then(setGame)
      .catch((reason: Error) => setError(reason.message));
  }, [slot, days]);

  if (error)
    return (
      <Card>
        <EmptyState icon={AlertTriangle} title="Não foi possível carregar o jogo">
          {error}
        </EmptyState>
      </Card>
    );
  if (!game)
    return (
      <div className="space-y-6">
        <Skeleton className="h-10 w-64" />
        <div className="grid grid-cols-2 gap-4 xl:grid-cols-4">
          {[0, 1, 2, 3].map((i) => (
            <Skeleton key={i} className="h-28" />
          ))}
        </div>
        <Skeleton className="h-64" />
      </div>
    );

  const { state, summary, recommendation } = game;
  const tasks = state?.tasks ?? [];
  const done = tasks.filter((task) => task.done).length;
  const events = totals(game.days, (day) => Object.entries(day.events).filter(([name]) => !name.endsWith("_sum")));
  const errors = totals(game.days, (day) => day.topErrors.map((item) => [item.message, item.count]));

  return (
    <div className="space-y-6">
      <PageHeader
        eyebrow={
          <a href="#/" className="hover:text-zinc-700 dark:hover:text-zinc-200">
            Jogos / {game.slot.slot}
          </a>
        }
        title={
          <span className="flex flex-wrap items-center gap-3">
            {game.slot.game}
            <StatusBadge status={game.slot.status} />
          </span>
        }
        description={milestoneLabel(state?.milestone) ? `Marco atual: ${milestoneLabel(state?.milestone)}` : undefined}
      />

      <Tabs
        value={tab}
        onChange={setTab}
        items={[
          { value: "overview", label: "Visão geral" },
          { value: "metrics", label: "Métricas" },
          { value: "tasks", label: "Tarefas", count: tasks.length - done },
          { value: "plan", label: "Plano" },
        ]}
      />

      {tab === "overview" && (
        <div className="space-y-6">
          <Card>
            <CardHeader
              icon={Activity}
              title={
                <span className="flex flex-wrap items-center gap-2">
                  Recomendação <VerdictBadge verdict={recommendation.verdict} />
                </span>
              }
              description={`${recommendation.title}. ${recommendation.reason}`}
            />
            <CardBody>
              <PromptBox prompt={recommendation.prompt} id={game.slot.slot} />
            </CardBody>
          </Card>

          <div className="grid grid-cols-2 gap-3 sm:gap-4 xl:grid-cols-4">
            <Stat icon={Users} label="Jogadores (período)" value={summary ? number(summary.players) : "—"} hint={summary ? `${number(summary.sessions)} sessões` : "sem jogadores ainda"} />
            <Stat icon={Activity} label="Retenção D1" value={summary ? percent(summary.d1Retention) : "—"} hint="mínimo 15%, meta 30%" />
            <Stat icon={Clock} label="Sessão média" value={summary ? minutes(summary.avgSessionMinutes) : "—"} hint="mínimo 6 min, meta 12 min" />
            <Stat icon={Wallet} label="Robux (período)" value={summary ? number(summary.robux) : "—"} hint={summary ? `pagantes ${percent(summary.payerRate)}` : undefined} />
          </div>

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
            <Card>
              <CardHeader icon={ListChecks} title="Progresso" description={`${done} de ${tasks.length} tarefas feitas`} />
              <CardBody className="space-y-3">
                <Progress value={tasks.length ? done / tasks.length : 0} />
                {tasks.find((task) => !task.done) && (
                  <p className="text-sm text-zinc-600 dark:text-zinc-300">
                    <span className="font-medium text-zinc-900 dark:text-zinc-100">Próxima: </span>
                    {tasks.find((task) => !task.done)?.text.replace(/`/g, "")}
                  </p>
                )}
              </CardBody>
            </Card>
            <Card>
              <CardHeader icon={Bug} title="Bugs abertos" />
              {state && state.bugs.length > 0 ? (
                <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
                  {state.bugs.map((bug, index) => (
                    <li key={index} className="px-5 py-3 text-sm text-zinc-700 dark:text-zinc-300">
                      {bug.replace(/`/g, "")}
                    </li>
                  ))}
                </ul>
              ) : (
                <EmptyState icon={CheckCircle2} title="Nenhum bug aberto" />
              )}
            </Card>
          </div>
        </div>
      )}

      {tab === "metrics" &&
        (game.days.length === 0 ? (
          <Card>
            <EmptyState icon={BarChart3} title="Ainda sem métricas">
              {game.metricsError
                ? `Erro ao ler as métricas: ${game.metricsError}`
                : "As métricas aparecem quando o jogo estiver em teste privado ou no ar."}
            </EmptyState>
          </Card>
        ) : (
          <div className="space-y-6">
            <div className="flex justify-end">
              <select
                value={days}
                onChange={(event) => setDays(Number(event.target.value))}
                className="focus-ring h-9 rounded-lg border border-zinc-200 bg-white px-3 text-sm dark:border-zinc-700 dark:bg-zinc-900"
                aria-label="Período"
              >
                {[7, 14, 30, 60].map((option) => (
                  <option key={option} value={option}>
                    Últimos {option} dias
                  </option>
                ))}
              </select>
            </div>
            <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
              <Chart data={game.days} dataKey="players" label="Jogadores por dia" />
              <Chart data={game.days} dataKey="d1Retention" label="Retenção D1" format={(value) => `${Math.round(value * 100)}%`} />
              <Chart data={game.days} dataKey="avgSessionMinutes" label="Sessão média (min)" />
              <Chart data={game.days} dataKey="robux" label="Robux por dia" />
            </div>
            <Card className="overflow-hidden">
              <CardHeader icon={BarChart3} title="Por dia" />
              <div className="overflow-x-auto">
                <table className="w-full min-w-[720px]">
                  <thead className="border-b border-zinc-100 bg-zinc-50/60 dark:border-zinc-800 dark:bg-zinc-900/60">
                    <tr>
                      {["Dia", "Jogadores", "Novos", "Sessões", "Sessão", "D1", "D7", "CCU", "Robux", "Erros"].map((head, index) => (
                        <th key={head} className={clsx("table-head", index > 0 && "text-right")}>
                          {head}
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-zinc-100 tabular-nums dark:divide-zinc-800">
                    {game.days.map((day) => (
                      <tr key={day.day}>
                        <td className="table-cell font-medium">{day.day}</td>
                        <td className="table-cell text-right">{number(day.players)}</td>
                        <td className="table-cell text-right">{number(day.newPlayers)}</td>
                        <td className="table-cell text-right">{number(day.sessions)}</td>
                        <td className="table-cell text-right">{minutes(day.avgSessionMinutes)}</td>
                        <td className="table-cell text-right">{percent(day.d1Retention)}</td>
                        <td className="table-cell text-right">{percent(day.d7Retention)}</td>
                        <td className="table-cell text-right">{number(day.peakCcu)}</td>
                        <td className="table-cell text-right">{number(day.robux)}</td>
                        <td className={clsx("table-cell text-right", day.errors > 0 && "text-rose-600 dark:text-rose-400")}>{number(day.errors)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </Card>
            <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
              <Card>
                <CardHeader title="Eventos mais frequentes" />
                <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
                  {events.slice(0, 20).map(([name, value]) => (
                    <li key={name} className="flex justify-between gap-4 px-5 py-2 text-sm">
                      <code className="truncate font-mono text-xs text-zinc-600 dark:text-zinc-300">{name}</code>
                      <span className="tabular-nums text-zinc-900 dark:text-zinc-100">{number(value)}</span>
                    </li>
                  ))}
                </ul>
              </Card>
              <Card>
                <CardHeader title="Erros mais frequentes" />
                {errors.length === 0 ? (
                  <EmptyState icon={CheckCircle2} title="Nenhum erro registrado" />
                ) : (
                  <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
                    {errors.slice(0, 10).map(([message, count]) => (
                      <li key={message} className="flex justify-between gap-4 px-5 py-2 text-sm">
                        <code className="truncate font-mono text-xs text-rose-600 dark:text-rose-400">{message}</code>
                        <span className="tabular-nums">{number(count)}</span>
                      </li>
                    ))}
                  </ul>
                )}
              </Card>
            </div>
          </div>
        ))}

      {tab === "tasks" && (
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
          <Card className="lg:col-span-2">
            <CardHeader icon={ListChecks} title="Tarefas" description={`${done} de ${tasks.length} feitas`} />
            <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
              {tasks.map((task, index) => (
                <li key={index} className="flex gap-3 px-5 py-3 text-sm">
                  {task.done ? (
                    <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-emerald-500" />
                  ) : (
                    <Circle className="mt-0.5 h-4 w-4 shrink-0 text-zinc-300 dark:text-zinc-600" />
                  )}
                  <span className={task.done ? "text-zinc-500 dark:text-zinc-400" : "text-zinc-800 dark:text-zinc-200"}>{task.text.replace(/`/g, "")}</span>
                </li>
              ))}
            </ul>
          </Card>
          <Card>
            <CardHeader icon={ShieldQuestion} title="Não verificado no Studio" description="Precisa de teste humano." />
            {state && state.notVerified.length > 0 ? (
              <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
                {state.notVerified.map((item, index) => (
                  <li key={index} className="px-5 py-3 text-sm text-zinc-700 dark:text-zinc-300">
                    {item.replace(/`/g, "")}
                  </li>
                ))}
              </ul>
            ) : (
              <EmptyState icon={CheckCircle2} title="Tudo verificado" />
            )}
          </Card>
        </div>
      )}

      {tab === "plan" && (
        <Card>
          <CardHeader icon={FileText} title="Plano do jogo" description={`games/${game.slot.slot}/PLAN.md`} />
          <CardBody>{game.plan ? <Markdown text={game.plan} /> : <p className="text-sm text-zinc-500">Sem plano.</p>}</CardBody>
        </Card>
      )}
    </div>
  );
}
