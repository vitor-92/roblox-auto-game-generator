import clsx from "clsx";
import { ArrowRight, Check, ChevronRight, CircleDot, KeyRound, Loader2, PartyPopper, Save, UserRound } from "lucide-react";
import { STEP_ICON } from "../../components/stepIcons";
import { useAgentRun } from "../../agentRun";
import { nameOfRun } from "../../runLabel";
import type { CommitSummary } from "../../core";
import type { Facts, JourneyView } from "../../journey";
import { useLanguage } from "../../language";
import { JOURNEY, projectHref, settingsHref, stepHref } from "../../routes";
import { Badge, Callout, Card, CardBody, CardHeader, LinkButton, Progress, Skeleton } from "../../ui";

/** The game at a glance: the next step, the whole journey and what is pending. */
export function Overview({ path, facts, journey, lastChange }: { path: string; facts: Facts | null; journey: JourneyView | null; lastChange: CommitSummary | null }) {
  const { t } = useLanguage();
  // While the agent works here, its changes are not the creator's to save: it saves them when it ends.
  const run = useAgentRun(path);
  if (!facts || !journey) return <Skeleton className="h-72" />;
  const runName = run ? nameOfRun(run.task, t) : null;
  const next = journey.next;
  const NextIcon = next ? STEP_ICON[next] : PartyPopper;

  return (
    <div className="space-y-6">
      {!facts.signedIn && (
        <Callout tone="amber" icon={UserRound} action={<LinkButton href={settingsHref("account")}>{t("setup.account.action")}</LinkButton>}>
          {t("setup.account.why")}
        </Callout>
      )}
      {facts.signedIn && !facts.keySaved && (
        <Callout tone="amber" icon={KeyRound} action={<LinkButton href={settingsHref("key")}>{t("setup.key.action")}</LinkButton>}>
          {t("setup.key.why")}
        </Callout>
      )}

      <div className="relative overflow-hidden rounded-2xl bg-gradient-to-br from-indigo-900 via-indigo-800 to-indigo-600 p-6 text-white shadow-card sm:p-8">
        <NextIcon aria-hidden className="absolute -right-6 -top-6 h-44 w-44 text-white/[0.07]" strokeWidth={1.25} />
        <p className="text-xs font-semibold uppercase tracking-wider text-brand-yellow">{next ? t("overview.next", { n: JOURNEY.indexOf(next) + 1, total: JOURNEY.length }) : t("overview.allDone")}</p>
        <h2 className="mt-2 text-2xl font-semibold tracking-tight">{next ? t(`journey.${next}.cta`) : t("overview.allDoneTitle")}</h2>
        <p className="mt-2 max-w-2xl text-sm leading-relaxed text-indigo-100">{next ? t(`journey.${next}.what`) : t("overview.allDoneHint")}</p>
        <a
          href={next ? stepHref(path, next) : projectHref(path, "metrics")}
          className="focus-ring mt-5 inline-flex h-10 items-center gap-2 rounded-lg bg-brand-yellow px-4 text-sm font-semibold text-zinc-950 shadow-sm transition-colors hover:bg-yellow-300"
        >
          {next ? t("overview.open", { step: t(`journey.${next}.title`) }) : t("overview.openMetrics")}
          <ArrowRight className="h-4 w-4" />
        </a>
      </div>

      <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">
        <Card className="xl:col-span-2">
          <CardHeader title={t("journey.title")} description={t("journey.hint")} />
          <ol className="divide-y divide-zinc-100 dark:divide-zinc-800">
            {journey.steps.map((view, index) => {
              const Icon = STEP_ICON[view.step];
              return (
                <li key={view.step}>
                  <a href={stepHref(path, view.step)} className="focus-ring group flex items-center gap-4 px-5 py-3.5 transition-colors hover:bg-zinc-50 dark:hover:bg-zinc-800/40">
                    <span
                      className={clsx(
                        "flex h-9 w-9 shrink-0 items-center justify-center rounded-full",
                        view.state === "done"
                          ? "bg-emerald-50 text-emerald-600 dark:bg-emerald-500/10 dark:text-emerald-400"
                          : view.state === "next"
                            ? "bg-brand-yellow/20 text-amber-700 ring-2 ring-brand-yellow dark:text-brand-yellow"
                            : view.state === "progress"
                              ? "bg-brand-yellow/20 text-amber-700 dark:text-brand-yellow"
                            : "bg-zinc-100 text-zinc-400 dark:bg-zinc-800",
                      )}
                    >
                      {view.state === "done" ? <Check className="h-4 w-4" strokeWidth={3} /> : <Icon className="h-4 w-4" />}
                    </span>
                    <span className="min-w-0 flex-1">
                      <span className="flex items-center gap-2 text-sm font-medium text-zinc-900 dark:text-zinc-100">
                        <span className="tabular-nums text-zinc-400">{index + 1}</span>
                        {t(`journey.${view.step}.title`)}
                        {view.state === "next" && <Badge tone="amber">{t("journey.state.next")}</Badge>}
                      </span>
                      <span className="mt-0.5 block truncate text-sm text-zinc-500 dark:text-zinc-400">{t(view.status, view.params)}</span>
                    </span>
                    <ChevronRight className="h-4 w-4 shrink-0 text-zinc-300 transition-transform group-hover:translate-x-0.5 group-hover:text-zinc-500 dark:text-zinc-600" />
                  </a>
                </li>
              );
            })}
          </ol>
        </Card>

        <Card className="h-fit">
          <CardHeader title={t("overview.now")} icon={CircleDot} />
          <CardBody className="space-y-4 text-sm">
            <div>
              <div className="mb-1.5 flex justify-between text-zinc-600 dark:text-zinc-400">
                <span>{t("journey.title")}</span>
                <span className="tabular-nums">{t("overview.progress", { done: journey.done, total: JOURNEY.length })}</span>
              </div>
              <Progress value={journey.done / JOURNEY.length} tone="green" />
            </div>
            {run && (
              <div className="flex items-start gap-3 rounded-lg bg-indigo-50 p-2.5 dark:bg-indigo-500/10">
                <Loader2 className="mt-0.5 h-4 w-4 shrink-0 animate-spin text-indigo-600 dark:text-indigo-300" />
                <div className="min-w-0 flex-1">
                  <p className="font-medium text-zinc-900 dark:text-zinc-100">{t("overview.agentWorking")}</p>
                  <p className="truncate text-zinc-600 dark:text-zinc-400" title={run.task}>
                    {runName}
                  </p>
                  <LinkButton href={projectHref(path, "build")} size="sm" trailing={ArrowRight} className="mt-2">
                    {t("overview.watchAgent")}
                  </LinkButton>
                </div>
              </div>
            )}
            <div className="flex items-start gap-3">
              <Save className="mt-0.5 h-4 w-4 shrink-0 text-zinc-400" />
              <div className="min-w-0">
                <p className="text-zinc-900 dark:text-zinc-100">{run ? t("overview.agentSaves") : facts.uncommitted > 0 ? t("projects.uncommitted", { count: facts.uncommitted }) : t("project.noChanges")}</p>
                <p className="mt-0.5 truncate text-zinc-500 dark:text-zinc-400">{lastChange ? t("projects.lastChange", { summary: lastChange.summary }) : t("projects.noHistory")}</p>
              </div>
            </div>
            {!run && facts.uncommitted > 0 && (
              <LinkButton href={projectHref(path, "build")} size="sm" trailing={ArrowRight}>
                {t("overview.review")}
              </LinkButton>
            )}
          </CardBody>
        </Card>
      </div>
    </div>
  );
}
