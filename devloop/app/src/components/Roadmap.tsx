import clsx from "clsx";
import { Bot, Check, ListChecks, Lightbulb, Loader2, Play, Sparkles } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";
import { core, type SessionKind } from "../core";
import type { MessageKey } from "../i18n";
import { journeyChanged } from "../journey";
import { openSteps, QUEUE_EVENT, readQueue, startQueue, writeQueue, type Queue, type Scope } from "../roadmapQueue";
import { formatCredits } from "../credits";
import { useErrorText, useLanguage } from "../language";
import { readConcept } from "../notebook";
import { creatorStepLink, defaultRoadmap, isCreatorStep, nextItem, parseRoadmap, ROADMAP_FILE, roadmapSections, serializeRoadmap, toggled, type Roadmap, type RoadmapItem, type RoadmapSections } from "../roadmap";
import { projectHref } from "../routes";
import { ClampText } from "./ClampText";
import { Button, Card, CardBody, CardHeader, LinkButton } from "../ui";

export type AgentAsk = { task: string; kind: SessionKind; n: number };

// The roadmap step last sent to the agent in each game, to show it under way while the agent works.
const ASKED_KEY = "pilotblox.roadmapAsked";

function askedStep(path: string): string | null {
  try {
    return (JSON.parse(localStorage.getItem(ASKED_KEY) ?? "{}") as Record<string, string>)[path] ?? null;
  } catch {
    return null;
  }
}

export function rememberAsked(path: string, id: string): void {
  try {
    localStorage.setItem(ASKED_KEY, JSON.stringify({ ...(JSON.parse(localStorage.getItem(ASKED_KEY) ?? "{}") as Record<string, string>), [path]: id }));
  } catch {
    // storage unavailable: the step just does not show it is under way
  }
}

type Translate = (key: MessageKey) => string;

function draftRoadmap(path: string, t: Translate): Roadmap {
  return defaultRoadmap(
    readConcept(path),
    (id) => t(`roadmap.item.${id}` as MessageKey),
    (id) => t(`roadmap.item.${id}.hint` as MessageKey),
  );
}

/** The request for one roadmap step; before anything is built, the core action is the first playable version. */
export function askForStep(path: string, item: RoadmapItem, started: boolean, t: (key: MessageKey, params?: Record<string, string | number>) => string): Omit<AgentAsk, "n"> {
  const idea = readConcept(path).idea;
  if (!started && item.id === "core_action" && idea) {
    return {
      kind: "first_build",
      task: t("ideas.buildTask", { title: idea.title, pitch: idea.pitch, coreAction: idea.sections.coreAction ?? "", firstMinute: idea.sections.firstMinute ?? "", loop: idea.sections.loop ?? "", shop: idea.sections.monetization ?? "" }),
    };
  }
  return { kind: "cycle", task: t("roadmap.task", { title: item.title, detail: item.detail }) };
}

/** The game's next roadmap step (from roadmap.json), or none when there is no file or all are done. */
export async function nextRoadmapStep(path: string): Promise<RoadmapItem | null> {
  const file = await core.readProjectFile(path, ROADMAP_FILE).catch(() => null);
  const roadmap = parseRoadmap(file?.text ?? null);
  return roadmap ? (nextItem(roadmap) ?? null) : null;
}

/**
 * Before the first build: the plan from the concept goes into roadmap.json,
 * so the agent keeps its steps (and ticks the one it did) instead of starting
 * a new list. Does nothing when the file exists; failures are ignored.
 */
export async function writeDraftRoadmap(path: string, t: Translate): Promise<void> {
  const existing = await core.readProjectFile(path, ROADMAP_FILE).then(
    (file) => file.text,
    () => null,
  );
  if (existing !== null) return;
  await core.writeProjectFile(path, ROADMAP_FILE, serializeRoadmap(draftRoadmap(path, t)), null).catch(() => undefined);
}

/** The game's idea in a few lines, so Build never loses sight of it. */
export function IdeaSummary({ path }: { path: string }) {
  const { t } = useLanguage();
  const concept = readConcept(path);
  const idea = concept.idea;
  if (!idea && !concept.note.trim()) {
    return (
      <Card>
        <CardBody className="flex flex-wrap items-center gap-3">
          <Lightbulb className="h-5 w-5 text-zinc-400" />
          <p className="min-w-0 flex-1 text-sm text-zinc-600 dark:text-zinc-400">{t("roadmap.noIdea")}</p>
          <LinkButton href={projectHref(path, "idea")}>{t("roadmap.writeIdea")}</LinkButton>
        </CardBody>
      </Card>
    );
  }
  return (
    <Card>
      <div className="flex flex-wrap items-start gap-4 p-4 sm:p-5">
        <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-indigo-50 text-indigo-600 dark:bg-indigo-500/15 dark:text-indigo-300">
          <Lightbulb className="h-5 w-5" />
        </span>
        <div className="min-w-0 flex-1 space-y-1">
          <p className="text-[11px] font-semibold uppercase tracking-wider text-zinc-500">{t("roadmap.theIdea")}</p>
          {idea ? (
            <>
              <p className="font-semibold text-zinc-900 dark:text-zinc-50">{idea.title}</p>
              <p className="text-sm text-zinc-600 dark:text-zinc-400">{idea.pitch}</p>
              {idea.sections.coreAction && (
                <ClampText className="text-sm text-zinc-700 dark:text-zinc-300" lines={2} text={`${t("ideas.section.coreAction")}: ${idea.sections.coreAction}`} />
              )}
            </>
          ) : (
            <p className="text-sm text-zinc-700 dark:text-zinc-300">{concept.note}</p>
          )}
        </div>
        <LinkButton href={projectHref(path, "idea")} size="sm">
          {t("roadmap.seeIdea")}
        </LinkButton>
      </div>
    </Card>
  );
}

/**
 * The step-by-step plan (to the first test, then growing the game) and what
 * the game has today. Each step can go to the agent in one click; the creator
 * can also tick a step by hand.
 */
export function RoadmapCards({ path, refresh, busy, onAsk }: { path: string; refresh: unknown; busy: boolean; onAsk: (ask: Omit<AgentAsk, "n">) => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [roadmap, setRoadmap] = useState<Roadmap | null>(null);
  const [stored, setStored] = useState<{ hash: string } | null>(null);
  const [error, setError] = useState<string | null>(null);

  const planFromConcept = useCallback(() => draftRoadmap(path, t), [path, t]);
  const [asked, setAsked] = useState<string | null>(() => askedStep(path));
  // The roadmap's queue (Run all / Run phase), shared with the agent card through local storage.
  const [queue, setQueue] = useState<Queue | null>(() => readQueue(path));
  useEffect(() => {
    const update = () => setQueue(readQueue(path));
    update();
    window.addEventListener(QUEUE_EVENT, update);
    return () => window.removeEventListener(QUEUE_EVENT, update);
  }, [path]);
  const [confirming, setConfirming] = useState<{ scope: Scope; steps: number; estimate: number | null } | null>(null);
  // The list scrolls inside the card; it opens on the next step.
  const list = useRef<HTMLDivElement>(null);

  useEffect(() => {
    core.readProjectFile(path, ROADMAP_FILE).then(
      (file) => {
        const parsed = parseRoadmap(file.text);
        setStored({ hash: file.hash });
        setRoadmap(parsed ?? planFromConcept());
        journeyChanged();
      },
      // No roadmap.json yet: the plan from the concept, until the first build writes the real one.
      () => {
        setStored(null);
        setRoadmap(planFromConcept());
      },
    );
  }, [path, refresh, planFromConcept]);

  const next = roadmap ? nextItem(roadmap) : undefined;
  useEffect(() => {
    const box = list.current;
    const row = box?.querySelector<HTMLElement>("[data-next]");
    if (box && row) box.scrollTop = Math.max(0, row.offsetTop - 40);
  }, [next?.id]);

  if (!roadmap) return null;
  const started = stored !== null;
  const done = roadmap.items.filter((i) => i.done).length;

  const tick = async (item: RoadmapItem) => {
    const changed = toggled(roadmap, item.id);
    setRoadmap(changed);
    setError(null);
    try {
      const written = await core.writeProjectFile(path, ROADMAP_FILE, serializeRoadmap(changed), stored?.hash ?? null);
      setStored({ hash: written.hash });
      // A tick by hand is saved at once when it is the only change (never mixed into work in progress).
      const pending = await core.workingChanges(path).catch(() => null);
      if (pending && pending.length === 1 && pending[0].path === ROADMAP_FILE) {
        await core.commitChanges(path, t(item.done ? "roadmap.untickedCommit" : "roadmap.tickedCommit", { title: item.title })).catch(() => undefined);
      }
      journeyChanged();
    } catch (reason) {
      setRoadmap(roadmap);
      setError(errorText(reason));
    }
  };

  /** Asks first: how many steps and about how many credits. */
  const askRunAll = async (scope: Scope) => {
    const steps = openSteps(roadmap, scope).length;
    if (steps === 0) return;
    // On the creator's own Claude account no credits are spent, so there is nothing to estimate.
    const own = await core.ownClaudeOn().catch(() => false);
    const wallet = own ? null : await core.wallet().catch(() => null);
    setConfirming({ scope, steps, estimate: wallet?.enforced ? wallet.estimateUsd : null });
  };

  const runAll = (scope: Scope) => {
    setConfirming(null);
    // The agent card starts the first step when it sees the new queue.
    writeQueue(path, startQueue(roadmap, scope));
  };

  const ask = (item: RoadmapItem) => {
    rememberAsked(path, item.id);
    setAsked(item.id);
    onAsk(askForStep(path, item, started, t));
  };

  const row = (item: RoadmapItem) => {
            const isNext = item.id === next?.id;
            // The step the agent is working on right now.
            const working = busy && !item.done && item.id === asked;
            return (
              <li key={item.id} data-next={isNext ? "" : undefined} className={clsx("flex items-start gap-3 px-4 py-3 sm:px-5", isNext && "bg-indigo-50/60 dark:bg-indigo-500/5")}>
                <button
                  type="button"
                  onClick={() => void tick(item)}
                  title={item.done ? t("roadmap.untick") : t("roadmap.tick")}
                  className={clsx(
                    "focus-ring mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full ring-1 transition-colors",
                    item.done ? "bg-emerald-500 text-white ring-emerald-500" : "text-transparent ring-zinc-300 hover:text-zinc-300 dark:ring-zinc-600 dark:hover:text-zinc-600",
                  )}
                >
                  <Check className="h-3 w-3" strokeWidth={3.5} />
                </button>
                <div className="min-w-0 flex-1">
                  <p className={clsx("font-mono text-[12px] font-semibold uppercase tracking-wide", item.done ? "text-zinc-400 line-through decoration-zinc-400/60" : "text-zinc-800 dark:text-zinc-100")}>
                    {item.title}
                    {isNext && <span className="ml-2 rounded bg-brand-yellow px-1.5 py-0.5 font-sans text-[10px] font-semibold normal-case tracking-normal text-zinc-950 no-underline">{t("roadmap.next")}</span>}
                  </p>
                  {item.detail && <ClampText className="mt-0.5 text-sm leading-snug text-zinc-600 dark:text-zinc-400" lines={2} limit={160} text={item.detail} />}
                </div>
                {working ? (
                  <span className="flex shrink-0 items-center gap-1.5 rounded-lg bg-indigo-50 px-2.5 py-1.5 text-xs font-medium text-indigo-700 dark:bg-indigo-500/15 dark:text-indigo-200">
                    <Loader2 className="h-3.5 w-3.5 animate-spin" />
                    {t("roadmap.working")}
                  </span>
                ) : !item.done && isCreatorStep(item) ? (
                  <a
                    href={projectHref(path, creatorStepLink(item).stage)}
                    className="focus-ring flex shrink-0 items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-xs font-medium text-indigo-700 ring-1 ring-indigo-200 transition-colors hover:bg-indigo-50 dark:text-indigo-200 dark:ring-indigo-500/40 dark:hover:bg-indigo-500/10"
                  >
                    <Play className="h-3.5 w-3.5" />
                    {t(creatorStepLink(item).label)}
                  </a>
                ) : (
                  !item.done && (
                  <button
                    type="button"
                    disabled={busy}
                    onClick={() => ask(item)}
                    className={clsx(
                      "focus-ring flex shrink-0 items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-xs font-medium transition-colors disabled:opacity-50",
                      isNext ? "bg-indigo-600 text-white hover:bg-indigo-500" : "text-indigo-700 ring-1 ring-indigo-200 hover:bg-indigo-50 dark:text-indigo-200 dark:ring-indigo-500/40 dark:hover:bg-indigo-500/10",
                    )}
                  >
                    <Bot className="h-3.5 w-3.5" />
                    {t("roadmap.ask")}
                  </button>
                  )
                )}
              </li>
            );
  };

  const sections = roadmapSections(roadmap);
  /** One phase's open steps, under its header with Run phase. */
  const openPhase = (section: RoadmapSections["open"][number]) => (
    <div key={section.phase}>
      <div className="sticky top-0 z-10 flex items-center gap-2 bg-white px-4 pb-1 pt-3 sm:px-5 dark:bg-zinc-900">
        <p className="min-w-0 flex-1 text-[11px] font-semibold uppercase tracking-wider text-amber-600 dark:text-brand-yellow">
          {t(`roadmap.phase.${section.phase}`)} · {section.done}/{section.total}
        </p>
        <button
          type="button"
          disabled={busy || queue !== null}
          onClick={() => void askRunAll(section.phase)}
          className="focus-ring inline-flex shrink-0 items-center gap-1 rounded-md px-2 py-0.5 text-[11px] font-semibold text-amber-700 ring-1 ring-amber-300 transition-colors hover:bg-amber-50 disabled:opacity-50 dark:text-brand-yellow dark:ring-brand-yellow/40 dark:hover:bg-brand-yellow/10"
        >
          <Play className="h-3 w-3" />
          {t("roadmap.runPhase")}
        </button>
      </div>
      <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">{section.items.map(row)}</ul>
    </div>
  );
  const doneCount = sections.done.reduce((n, s) => n + s.items.length, 0);

  return (
    // Both cards the same height, each list scrolling inside its card.
    <div className="grid gap-4 xl:h-[30rem] xl:grid-cols-[minmax(0,1.6fr)_minmax(0,1fr)]">
      <Card className="flex max-h-[30rem] min-h-0 flex-col overflow-hidden xl:max-h-none">
        <CardHeader
          title={t("roadmap.title")}
          description={started ? t("roadmap.hint") : t("roadmap.hintDraft")}
          icon={ListChecks}
          action={
            <div className="flex items-center gap-3">
              <span className="text-sm font-semibold tabular-nums text-zinc-500">{t("roadmap.progress", { done, total: roadmap.items.length })}</span>
              {roadmap.items.some((i) => !i.done) &&
                (queue ? (
                  <span className="inline-flex items-center gap-1.5 rounded-lg bg-indigo-50 px-2.5 py-1.5 text-xs font-medium text-indigo-700 dark:bg-indigo-500/15 dark:text-indigo-200">
                    <Loader2 className="h-3.5 w-3.5 animate-spin" />
                    {t("roadmap.queueOn")}
                  </span>
                ) : (
                  <Button size="sm" variant="primary" icon={Play} disabled={busy} onClick={() => void askRunAll("all")}>
                    {t("roadmap.runAll")}
                  </Button>
                ))}
            </div>
          }
        />
        {/* What comes next first, by phase; what is done goes to the end, still by phase. */}
        <div ref={list} className="relative min-h-0 flex-1 overflow-y-auto">
          {sections.open.map(openPhase)}
          {doneCount > 0 && (
            <div>
              <div className="sticky top-0 z-10 bg-white px-4 pb-1 pt-3 sm:px-5 dark:bg-zinc-900">
                <p className="text-[11px] font-semibold uppercase tracking-wider text-emerald-600 dark:text-emerald-400">{t("roadmap.doneSection", { n: doneCount })}</p>
              </div>
              {sections.done.map((section) => (
                <div key={section.phase}>
                  <p className="px-4 pt-2 text-[11px] font-medium text-zinc-400 sm:px-5">{t(`roadmap.phase.${section.phase}`)}</p>
                  <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">{section.items.map(row)}</ul>
                </div>
              ))}
            </div>
          )}
        </div>
        {error && <p className="px-5 pb-3 text-sm text-red-600 dark:text-red-400">{error}</p>}
        {confirming && (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/50 p-4 backdrop-blur-sm" role="dialog" aria-modal="true">
            <div className="w-full max-w-md space-y-4 rounded-xl border border-zinc-200 bg-white p-5 shadow-2xl dark:border-zinc-800 dark:bg-zinc-900">
              <h2 className="text-base font-semibold text-zinc-900 dark:text-zinc-50">
                {confirming.scope === "all" ? t("roadmap.runAllTitle", { n: confirming.steps }) : t("roadmap.runPhaseTitle", { phase: t(`roadmap.phase.${confirming.scope}`), n: confirming.steps })}
              </h2>
              <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("roadmap.runAllHow")}</p>
              {confirming.estimate !== null && (
                <p className="rounded-lg bg-zinc-50 px-3 py-2 text-sm text-zinc-700 dark:bg-zinc-950 dark:text-zinc-300">
                  {t("roadmap.runAllCost", { each: formatCredits(confirming.estimate, language), total: formatCredits(confirming.estimate * confirming.steps, language) })}
                </p>
              )}
              <div className="flex justify-end gap-2">
                <Button onClick={() => setConfirming(null)}>{t("roadmap.runAllCancel")}</Button>
                <Button variant="primary" icon={Play} onClick={() => runAll(confirming.scope)}>
                  {t("roadmap.runAllYes")}
                </Button>
              </div>
            </div>
          </div>
        )}
      </Card>

      <Card className="flex max-h-[30rem] min-h-0 flex-col overflow-hidden xl:max-h-none">
        <CardHeader title={t("roadmap.features")} description={t("roadmap.featuresHint")} icon={Sparkles} />
        {roadmap.features.length === 0 ? (
          <CardBody>
            <p className="text-sm text-zinc-500">{t("roadmap.featuresNone")}</p>
          </CardBody>
        ) : (
          <ul className="min-h-0 flex-1 divide-y divide-zinc-100 overflow-y-auto dark:divide-zinc-800">
            {roadmap.features.map((feature, i) => (
              <li key={`${feature.title}-${i}`} className="flex items-start gap-3 px-4 py-2.5 sm:px-5">
                <span className="mt-1.5 h-2 w-2 shrink-0 rounded-full bg-emerald-500" />
                <div className="min-w-0">
                  <p className="font-mono text-[12px] font-semibold uppercase tracking-wide text-zinc-800 dark:text-zinc-100">{feature.title}</p>
                  {feature.detail && <p className="mt-0.5 text-sm leading-snug text-zinc-600 dark:text-zinc-400">{feature.detail}</p>}
                </div>
              </li>
            ))}
          </ul>
        )}
      </Card>
    </div>
  );
}
