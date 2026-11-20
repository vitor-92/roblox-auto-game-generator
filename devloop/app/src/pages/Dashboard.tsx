import { ArrowLeft, BarChart3 } from "lucide-react";
import { useEffect, useState } from "react";
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { core, type DaySummary, type MetricsSummary, type TelemetryGame } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Card, CardBody, CardHeader, EmptyState, PageHeader, Progress, Skeleton, Stat } from "../ui";
import { projectHref } from "./Projects";

const percent = (v: number | null) => (v === null ? "—" : `${Math.round(v * 100)}%`);

function Chart({ days, pick, label, format }: { days: DaySummary[]; pick: (d: DaySummary) => number | null; label: string; format?: (v: number) => string }) {
  const { language } = useLanguage();
  // An unknown value (no retention base, no playtime count) is a gap, not a zero.
  const rows = days.map((d) => ({ day: d.day.slice(5), value: pick(d) }));
  const id = label.replace(/\W/g, "");
  return (
    <Card>
      <CardHeader title={label} />
      <div className="h-48 px-2 py-3">
        <ResponsiveContainer width="100%" height="100%">
          <AreaChart data={rows} margin={{ top: 4, right: 12, left: -12, bottom: 0 }}>
            <defs>
              <linearGradient id={`fill-${id}`} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor="#6366f1" stopOpacity={0.25} />
                <stop offset="100%" stopColor="#6366f1" stopOpacity={0} />
              </linearGradient>
            </defs>
            <CartesianGrid strokeDasharray="3 3" stroke="currentColor" className="text-zinc-200 dark:text-zinc-800" vertical={false} />
            <XAxis dataKey="day" tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#71717a" }} />
            <YAxis tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#71717a" }} tickFormatter={format} width={48} />
            <Tooltip
              formatter={(value: number) => [format ? format(value) : value.toLocaleString(language), label]}
              contentStyle={{ borderRadius: 8, border: "1px solid #e4e4e7", fontSize: 12, color: "#18181b" }}
            />
            <Area type="monotone" dataKey="value" stroke="#6366f1" strokeWidth={2} fill={`url(#fill-${id})`} />
          </AreaChart>
        </ResponsiveContainer>
      </div>
    </Card>
  );
}

/** A game's dashboard, from the telemetry on PilotBlox's server (last 30 days). */
export function Dashboard({ path, name }: { path: string; name: string }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [game, setGame] = useState<TelemetryGame | null | undefined>(undefined);
  const [summary, setSummary] = useState<MetricsSummary | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    (async () => {
      try {
        const [id, list] = await Promise.all([core.projectId(path), core.telemetryList()]);
        const found = list.games.find((g) => g.projectId === id && !g.revoked) ?? null;
        setGame(found);
        if (found) setSummary(await core.telemetrySummary(found.id));
      } catch (reason) {
        setError(errorText(reason));
      }
    })();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  const n = (v: number) => v.toLocaleString(language);
  const back = (
    <a href={projectHref(path)} className="focus-ring inline-flex items-center gap-1 text-sm text-zinc-500 hover:text-zinc-800 dark:hover:text-zinc-200">
      <ArrowLeft className="h-4 w-4" />
      {name}
    </a>
  );

  return (
    <div className="space-y-6">
      <PageHeader eyebrow={back} title={t("dashboard.title", { name })} description={summary ? t("dashboard.range", { from: summary.from, to: summary.to }) : undefined} />
      {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
      {game === undefined && !error && <Skeleton className="h-40" />}
      {game === null && (
        <Card>
          <EmptyState icon={BarChart3} title={t("dashboard.off")}>
            {t("dashboard.offHint")}
          </EmptyState>
        </Card>
      )}
      {summary && summary.days.length === 0 && (
        <Card>
          <EmptyState icon={BarChart3} title={t("dashboard.empty")}>
            {t("dashboard.emptyHint")}
          </EmptyState>
        </Card>
      )}
      {summary && summary.days.length > 0 && (
        <>
          <div className="grid grid-cols-2 gap-4 lg:grid-cols-4">
            <Stat label={t("dashboard.players")} value={n(summary.totals.players)} hint={t("dashboard.newPlayers", { n: n(summary.totals.newPlayers) })} />
            <Stat label={t("dashboard.sessions")} value={n(summary.totals.sessions)} hint={summary.totals.sessionMinutes === null ? undefined : t("dashboard.minutes", { n: summary.totals.sessionMinutes })} />
            <Stat label={t("dashboard.retention")} value={percent(summary.retention.d1)} hint={t("dashboard.d7", { v: percent(summary.retention.d7) })} />
            <Stat label={t("dashboard.robux")} value={n(summary.totals.robux)} hint={t("dashboard.errors", { n: n(summary.totals.errors) })} />
          </div>
          <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
            <Chart days={summary.days} pick={(d) => d.players} label={t("dashboard.chartPlayers")} />
            <Chart days={summary.days} pick={(d) => d.d1} label={t("dashboard.chartD1")} format={(v) => `${Math.round(v * 100)}%`} />
            <Chart days={summary.days} pick={(d) => d.sessionMinutes} label={t("dashboard.chartMinutes")} />
            <Chart days={summary.days} pick={(d) => d.robux} label={t("dashboard.chartRobux")} />
          </div>
          <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
            <Card>
              <CardHeader title={t("dashboard.funnels")} />
              <CardBody className="space-y-4">
                {summary.funnels.length === 0 && <p className="text-sm text-zinc-500">{t("dashboard.noFunnels")}</p>}
                {summary.funnels.map((funnel) => (
                  <div key={funnel.name} className="space-y-2">
                    <p className="text-sm font-medium text-zinc-800 dark:text-zinc-200">{funnel.name}</p>
                    {funnel.steps.map((step) => (
                      <div key={step.index} className="space-y-1">
                        <div className="flex justify-between text-xs text-zinc-600 dark:text-zinc-400">
                          <span>
                            {step.index}. {step.step}
                          </span>
                          <span className="tabular-nums">
                            {n(step.count)} · {percent(step.ofFirst)}
                          </span>
                        </div>
                        <Progress value={step.ofFirst ?? 0} />
                      </div>
                    ))}
                  </div>
                ))}
              </CardBody>
            </Card>
            <Card>
              <CardHeader title={t("dashboard.money")} />
              <CardBody className="space-y-4 text-sm">
                <div>
                  <p className="mb-1 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("dashboard.byProduct")}</p>
                  {summary.robuxByProduct.length === 0 ? (
                    <p className="text-zinc-500">—</p>
                  ) : (
                    summary.robuxByProduct.map((p) => (
                      <div key={p.productId} className="flex justify-between">
                        <span className="font-mono text-xs">{p.productId}</span>
                        <span className="tabular-nums">{n(p.robux)}</span>
                      </div>
                    ))
                  )}
                </div>
                <div>
                  <p className="mb-1 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("dashboard.byVersion")}</p>
                  {summary.errorsByVersion.length === 0 ? (
                    <p className="text-zinc-500">—</p>
                  ) : (
                    summary.errorsByVersion.map((v) => (
                      <div key={v.version} className="flex justify-between">
                        <span>{t("dashboard.version", { v: v.version })}</span>
                        <span className="tabular-nums">{n(v.errors)}</span>
                      </div>
                    ))
                  )}
                </div>
                <div>
                  <p className="mb-1 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("dashboard.topErrors")}</p>
                  {summary.topErrors.length === 0 ? (
                    <p className="text-zinc-500">—</p>
                  ) : (
                    summary.topErrors.map((e) => (
                      <div key={e.message} className="flex justify-between gap-3">
                        <span className="truncate font-mono text-xs">{e.message}</span>
                        <span className="tabular-nums">{n(e.count)}</span>
                      </div>
                    ))
                  )}
                </div>
              </CardBody>
            </Card>
          </div>
        </>
      )}
    </div>
  );
}
