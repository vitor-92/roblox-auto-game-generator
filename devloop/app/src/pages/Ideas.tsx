import clsx from "clsx";
import { AlertTriangle, Ban, BarChart3, Check, CircleAlert, Coins, Gamepad2, Hammer, LayoutGrid, Lightbulb, Loader2, PencilLine, Play, RefreshCw, Repeat, Sparkles, Terminal, TrendingUp, Wand2, X, type LucideIcon } from "lucide-react";
import { type FormEvent, useEffect, useState } from "react";
import { core, type GameIdea, type IdeaVerdict, type ScoredIdea } from "../core";
import { LiveIdea } from "../components/LiveIdea";
import { AudiencePicker } from "../components/AudiencePicker";
import { formatAudience, lastIdeaAudience, parseAudience, rememberIdeaAudience, type Audience } from "../audience";
import { gameOfIdea, offerIdea, useGamesFromIdeas } from "../handoff";
import { projectHref } from "../routes";
import { isMessageKey } from "../i18n";
import { addIdea, ideaHref, latestVersions, useIdeas, VERDICT_DOT, versionsOf } from "../ideasStore";
import { useErrorText, useLanguage } from "../language";
import { JOURNEY } from "../routes";
import { Button, Card, CardBody, EmptyState, PageHeader, Skeleton, type Tone } from "../ui";

export const VERDICT_TONE: Record<IdeaVerdict, Tone> = {
  toy_test: "green",
  review: "blue",
  revise: "amber",
  discard: "neutral",
  fails_requirement: "red",
};

const SECTIONS = ["coreAction", "firstMinute", "loop", "comeBack", "social", "monetization", "risks"] as const satisfies readonly (keyof GameIdea)[];

/** Refusals a paid plan or credits solve: shown with the way to the plans. */
const PLAN_CODES = new Set(["idea_limit", "no_credits", "plan_required", "feature_unavailable"]);

function needsPlan(reason: unknown): boolean {
  const code = (reason as { code?: unknown } | null)?.code;
  return typeof code === "string" && PLAN_CODES.has(code);
}

/** An error line; when a plan solves it, with the button to the plans. */
function ErrorLine({ text, plan }: { text: string; plan: boolean }) {
  const { t } = useLanguage();
  return (
    <div className="mt-2 flex flex-wrap items-center gap-3">
      <p className="text-sm text-red-600 dark:text-red-400">{text}</p>
      {plan && (
        <a href="#/plans" className="focus-ring inline-flex items-center gap-1.5 rounded-lg bg-brand-yellow px-3 py-1.5 text-sm font-semibold text-zinc-950 hover:brightness-95">
          <Sparkles className="h-4 w-4" />
          {t("plans.see")}
        </a>
      )}
    </div>
  );
}

/** Verdicts worth an automatic round: close to the cut, or held back by one weak point. */
const IMPROVABLE: IdeaVerdict[] = ["review", "revise"];

/** Score bar out of 4 (the criteria scale). */
function ScoreBar({ score }: { score: number }) {
  return (
    <span className="flex gap-0.5" aria-label={`${score}/4`}>
      {[1, 2, 3, 4].map((step) => (
        <span key={step} className={clsx("h-2 w-4 rounded-sm", step <= score ? (score >= 3 ? "bg-emerald-500" : score === 2 ? "bg-indigo-500" : "bg-amber-500") : "bg-zinc-200 dark:bg-zinc-700")} />
      ))}
    </span>
  );
}

/**
 * Changing the idea: the creator says what to change and a new version is
 * written and scored blind again; or, close to the cut, PilotBlox improves it
 * where it scored weakest. The earlier version stays.
 */
function ChangeIdea({ idea, onStarted, running }: { idea: ScoredIdea; onStarted: (jobId: string) => void; running: boolean }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [change, setChange] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<{ text: string; plan: boolean } | null>(null);
  const start = async (asked: string) => {
    setBusy(true);
    setError(null);
    try {
      onStarted((await core.reviewIdea(idea.id, "", language, asked, lastIdeaAudience())).jobId);
      setChange("");
    } catch (reason) {
      setError({ text: errorText(reason), plan: needsPlan(reason) });
    } finally {
      setBusy(false);
    }
  };
  const apply = (event: FormEvent) => {
    event.preventDefault();
    if (change.trim()) void start(change.trim());
  };
  const off = busy || running;
  return (
    <form onSubmit={apply}>
      <p className="mb-2 flex items-center gap-2 text-sm font-medium text-zinc-800 dark:text-zinc-200">
        <PencilLine className="h-4 w-4 text-indigo-500" />
        {t("ideas.change.title")}
      </p>
      <div className="flex flex-col gap-3 lg:flex-row lg:items-start">
        <textarea className="input min-h-[4.5rem] w-full flex-1 resize-y py-2" maxLength={1000} placeholder={t("ideas.change.placeholder")} value={change} onChange={(e) => setChange(e.target.value)} disabled={off} />
        <div className="flex shrink-0 flex-col gap-2 lg:w-72">
          <div className="flex flex-wrap gap-2">
            <Button type="submit" variant="primary" icon={busy ? Loader2 : RefreshCw} disabled={off || !change.trim()}>
              {t("ideas.change.apply")}
            </Button>
            {IMPROVABLE.includes(idea.verdict) && (
              <Button type="button" icon={Wand2} disabled={off} onClick={() => void start("")} title={t("ideas.improveHint")}>
                {t("ideas.change.auto")}
              </Button>
            )}
          </div>
          <p className="text-xs text-zinc-500">{t("ideas.change.hint")}</p>
        </div>
      </div>
      {error && <ErrorLine text={error.text} plan={error.plan} />}
    </form>
  );
}

/** The concept's sections, by tab. */
const TABS: { id: "overview" | "gameplay" | "retention" | "monetization" | "risks"; icon: LucideIcon; sections: readonly (typeof SECTIONS)[number][] }[] = [
  { id: "overview", icon: LayoutGrid, sections: SECTIONS },
  { id: "gameplay", icon: Gamepad2, sections: ["coreAction", "firstMinute", "loop"] },
  { id: "retention", icon: Repeat, sections: ["comeBack", "social"] },
  { id: "monetization", icon: Coins, sections: ["monetization"] },
  { id: "risks", icon: AlertTriangle, sections: ["risks"] },
];

const VERDICT_ICON: Record<IdeaVerdict, LucideIcon> = {
  toy_test: Check,
  review: TrendingUp,
  revise: CircleAlert,
  discard: X,
  fails_requirement: Ban,
};

const VERDICT_PILL: Record<IdeaVerdict, string> = {
  toy_test: "bg-emerald-50 text-emerald-700 ring-emerald-300 dark:bg-emerald-500/15 dark:text-emerald-300 dark:ring-emerald-500/40",
  review: "bg-indigo-50 text-indigo-700 ring-indigo-300 dark:bg-indigo-500/15 dark:text-indigo-200 dark:ring-indigo-500/40",
  revise: "bg-amber-50 text-amber-800 ring-amber-300 dark:bg-amber-500/15 dark:text-amber-200 dark:ring-amber-500/40",
  discard: "bg-zinc-100 text-zinc-700 ring-zinc-300 dark:bg-zinc-800 dark:text-zinc-300 dark:ring-zinc-700",
  fails_requirement: "bg-rose-50 text-rose-700 ring-rose-300 dark:bg-rose-500/15 dark:text-rose-300 dark:ring-rose-500/40",
};

/** A criterion counts as passed from 2 (3 is the most a concept gets on paper). */
const PASSED_AT = 2;

function IdeaDetail({ idea, versions, onStarted, running, projects }: { idea: ScoredIdea; versions: ScoredIdea[]; onStarted: (jobId: string) => void; running: boolean; projects: string[] | null }) {
  const { t } = useLanguage();
  const [tab, setTab] = useState<(typeof TABS)[number]["id"]>("overview");
  const before = versions[versions.findIndex((v) => v.id === idea.id) - 1] ?? null;
  // Step 1 hands over to step 2: the new game opens on Build with this request written.
  const build = () => {
    offerIdea(
      idea.idea.title,
      t("ideas.buildTask", { title: idea.idea.title, pitch: idea.idea.pitch, coreAction: idea.idea.coreAction, firstMinute: idea.idea.firstMinute, loop: idea.idea.loop, shop: idea.idea.monetization }),
      {
        title: idea.idea.title,
        pitch: idea.idea.pitch,
        sections: Object.fromEntries(SECTIONS.map((section) => [section, idea.idea[section]])),
      },
      idea.id,
    );
    window.location.hash = "#/new";
  };
  const label = (id: string, fallback: string) => {
    const key = `ideas.criterion.${id}`;
    return isMessageKey(key) ? t(key) : fallback;
  };
  const VerdictIcon = VERDICT_ICON[idea.verdict];
  // A game was already created from this idea (the newest version that has one wins) and is still in the list.
  const built = useGamesFromIdeas(projects, versions);
  const game = built[idea.id] ?? gameOfIdea(versions.map((v) => v.id), built);
  const passed = idea.criteria.filter((c) => c.score >= PASSED_AT).length;
  const shown = TABS.find((x) => x.id === tab) ?? TABS[0];

  return (
    <div className="space-y-4">
      <Card>
        <div className="flex flex-wrap items-center gap-4 p-4 sm:p-5">
          <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-zinc-100 text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300">
            <Lightbulb className="h-5 w-5" />
          </span>
          <div className="min-w-0 flex-1">
            <h2 className="text-lg font-semibold text-zinc-900 dark:text-zinc-50">{idea.idea.title}</h2>
            <p className="text-sm text-zinc-600 dark:text-zinc-400">{idea.idea.pitch}</p>
          </div>
          <div className="flex items-center gap-4 border-l border-zinc-200 pl-4 dark:border-zinc-800">
            <div>
              <p className="text-[10px] font-semibold uppercase tracking-wider text-zinc-500">{t("ideas.score")}</p>
              <p className="text-3xl font-semibold tabular-nums leading-none text-zinc-900 dark:text-zinc-50">{idea.total}</p>
            </div>
            {game ? (
              <span className="flex items-center gap-1.5 rounded-lg bg-brand-yellow/15 px-3 py-2 text-sm font-semibold text-amber-700 ring-1 ring-brand-yellow/50 dark:text-brand-yellow">
                <Hammer className="h-4 w-4" strokeWidth={2.5} />
                {t("ideas.building")}
              </span>
            ) : (
              <span className={clsx("flex items-center gap-1.5 rounded-lg px-3 py-2 text-sm font-semibold ring-1", VERDICT_PILL[idea.verdict])}>
                <VerdictIcon className="h-4 w-4" strokeWidth={2.5} />
                {t(`ideas.verdict.${idea.verdict}`)}
              </span>
            )}
          </div>
        </div>

        {versions.length > 1 && (
          <div className="flex flex-wrap items-center gap-1.5 px-4 pb-3 text-xs sm:px-5">
            <span className="mr-1 font-medium uppercase tracking-wide text-zinc-500">{t("ideas.versions")}</span>
            {versions.map((v, i) => (
              <a
                key={v.id}
                href={ideaHref(v.id)}
                className={clsx(
                  "focus-ring flex items-center gap-1.5 rounded-full px-2 py-0.5 ring-1",
                  v.id === idea.id ? "bg-indigo-50 font-semibold text-indigo-900 ring-indigo-300 dark:bg-indigo-500/15 dark:text-indigo-100 dark:ring-indigo-500/40" : "text-zinc-600 ring-zinc-200 hover:bg-zinc-50 dark:text-zinc-400 dark:ring-zinc-700 dark:hover:bg-zinc-800",
                )}
              >
                v{i + 1}
                <span className={clsx("rounded-full px-1.5 text-[10px] font-semibold tabular-nums", VERDICT_DOT[v.verdict])}>{v.total}</span>
              </a>
            ))}
          </div>
        )}

        <div className="mx-4 flex flex-wrap items-center gap-3 rounded-xl bg-indigo-50 px-4 py-3 sm:mx-5 dark:bg-indigo-500/10">
          <Sparkles className="h-5 w-5 shrink-0 text-indigo-500 dark:text-indigo-300" />
          <p className="min-w-0 flex-1 text-sm text-indigo-900 dark:text-indigo-100">{game ? t("ideas.buildingHint") : t(`ideas.verdictHint.${idea.verdict}`)}</p>
          {game ? (
            <>
              <Button variant="ghost" icon={Play} onClick={build}>
                {t("ideas.buildAnother")}
              </Button>
              <a href={projectHref(game, "build")} className="focus-ring inline-flex h-9 items-center gap-1.5 rounded-lg bg-indigo-600 px-3.5 text-sm font-medium text-white shadow-sm hover:bg-indigo-500">
                <Hammer className="h-4 w-4" />
                {t("ideas.openGame")}
              </a>
            </>
          ) : (
            <Button variant="primary" icon={Play} onClick={build}>
              {t("ideas.build")}
            </Button>
          )}
        </div>

        {idea.revisionOf && (
          <div className="mx-4 mt-3 rounded-xl bg-zinc-50 px-4 py-3 text-sm sm:mx-5 dark:bg-zinc-800/50">
            <p className="font-medium text-zinc-800 dark:text-zinc-200">{before ? t("ideas.revisedFrom", { before: before.total, after: idea.total }) : t("ideas.revised")}</p>
            {idea.changes && <p className="mt-1 text-zinc-600 dark:text-zinc-400">{idea.changes}</p>}
          </div>
        )}

        <div className="p-4 sm:p-5">
          <ChangeIdea key={idea.id} idea={idea} onStarted={onStarted} running={running} />
        </div>
      </Card>

      <div className="flex flex-wrap gap-1 border-b border-zinc-200 dark:border-zinc-800" role="tablist">
        {TABS.map((x) => {
          const Icon = x.icon;
          const active = x.id === tab;
          return (
            <button
              key={x.id}
              role="tab"
              aria-selected={active}
              onClick={() => setTab(x.id)}
              className={clsx(
                "focus-ring -mb-px flex shrink-0 items-center gap-2 border-b-2 px-4 py-2.5 text-sm transition-colors",
                active ? "border-indigo-500 bg-indigo-50 font-medium text-indigo-900 dark:bg-indigo-500/10 dark:text-white" : "border-transparent text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-white",
              )}
            >
              <Icon className="h-4 w-4" />
              {t(`ideas.tab.${x.id}`)}
            </button>
          );
        })}
      </div>

      <div className="grid gap-4 xl:grid-cols-[minmax(0,1.35fr)_minmax(0,1fr)]">
        <Card>
          <dl className="divide-y divide-zinc-100 dark:divide-zinc-800">
            {shown.sections.map((section) => (
              <div key={section} className="flex flex-col gap-2 px-4 py-4 sm:flex-row sm:gap-5 sm:px-5">
                <dt className="shrink-0 sm:w-44">
                  <span className="inline-block rounded-md bg-zinc-100 px-2 py-1 font-mono text-[11px] font-semibold uppercase tracking-wide text-zinc-700 dark:bg-zinc-800 dark:text-zinc-200">{t(`ideas.section.${section}`)}</span>
                </dt>
                <dd className="min-w-0 flex-1 text-sm leading-relaxed text-zinc-800 dark:text-zinc-200">{idea.idea[section]}</dd>
              </div>
            ))}
          </dl>
        </Card>

        <Card className="h-fit">
          <div className="flex items-center gap-2.5 border-b border-zinc-100 px-4 py-3 sm:px-5 dark:border-zinc-800">
            <BarChart3 className="h-5 w-5 text-zinc-500" />
            <h3 className="flex-1 font-semibold text-zinc-900 dark:text-zinc-50">{t("ideas.criteria")}</h3>
            <span className="rounded-md px-2 py-0.5 text-xs font-semibold text-emerald-700 ring-1 ring-emerald-300 dark:text-emerald-300 dark:ring-emerald-500/40">{t("ideas.passed", { n: passed, total: idea.criteria.length })}</span>
          </div>
          <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
            {idea.criteria.map((c) => (
              <li key={c.id} className="flex items-start gap-3 px-4 py-2.5 sm:px-5">
                <span className={clsx("mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full", c.score >= PASSED_AT ? "bg-emerald-500 text-white" : "bg-amber-400 text-zinc-950")}>
                  {c.score >= PASSED_AT ? <Check className="h-3 w-3" strokeWidth={3.5} /> : <CircleAlert className="h-3 w-3" strokeWidth={3} />}
                </span>
                <div className="min-w-0 flex-1">
                  <div className="flex items-center justify-between gap-2">
                    <span className="truncate font-mono text-[11px] font-semibold uppercase tracking-wide text-zinc-700 dark:text-zinc-200">{label(c.id, c.label)}</span>
                    <ScoreBar score={c.score} />
                  </div>
                  <p className="mt-0.5 text-xs leading-snug text-zinc-600 dark:text-zinc-400">{c.reason}</p>
                </div>
              </li>
            ))}
          </ul>
        </Card>
      </div>
    </div>
  );
}

/**
 * Game ideas written and scored by PilotBlox's server. The list lives in the
 * sidebar (under Ideas); the page shows the new-idea box and the open idea.
 */
export function Ideas({ id }: { id?: string }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const { ideas, error: loadError } = useIdeas();
  const [theme, setTheme] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<{ text: string; plan: boolean } | null>(null);
  // The idea being written right now, followed live.
  const [job, setJob] = useState<string | null>(null);
  // The games on this computer, to tell which ideas are still in development.
  const [projects, setProjects] = useState<string[] | null>(null);
  useEffect(() => {
    core.listProjects().then((list) => setProjects(list.map((p) => p.path)), () => setProjects([]));
  }, []);

  // Who the next idea is for, as last chosen here.
  const [audience, setAudience] = useState<Audience>(() => parseAudience(lastIdeaAudience()));

  const generate = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const line = formatAudience(audience);
      rememberIdeaAudience(line);
      setJob((await core.newIdea(theme, language, line)).jobId);
    } catch (reason) {
      setError({ text: errorText(reason), plan: needsPlan(reason) });
    } finally {
      setBusy(false);
    }
  };

  const finished = (made: ScoredIdea) => {
    setJob(null);
    setTheme("");
    addIdea(made);
    window.location.hash = ideaHref(made.id);
  };
  const failed = (text: string, plan = false) => {
    setJob(null);
    setError({ text, plan });
  };
  const started = (jobId: string) => {
    setError(null);
    setJob(jobId);
  };
  const working = busy || job !== null;

  // The idea asked for, or the newest one.
  const current = (id && ideas?.find((i) => i.id === id)) || (ideas ? latestVersions(ideas)[0] : undefined);
  const shownError = error ?? (loadError ? { text: errorText(loadError), plan: false } : null);

  return (
    <div className="space-y-6">
      <PageHeader eyebrow={t("journey.stepOf", { n: 1, total: JOURNEY.length })} title={t("ideas.title")} description={t("ideas.subtitle")} />
      <Card>
        <CardBody>
          <form className="flex flex-col gap-2 sm:flex-row" onSubmit={generate}>
            <div className="relative flex-1">
              <Terminal className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-zinc-400" />
              <input className="input w-full pl-9" maxLength={500} placeholder={t("ideas.theme")} value={theme} onChange={(e) => setTheme(e.target.value)} disabled={working} />
            </div>
            <Button type="submit" variant="primary" icon={working ? Loader2 : Sparkles} disabled={working}>
              {working ? t("ideas.working") : t("ideas.generate")}
            </Button>
          </form>
          <div className="mt-3">
            <AudiencePicker value={audience} onChange={setAudience} disabled={working} />
          </div>
          {working && <p className="mt-2 text-sm text-zinc-500">{t("ideas.wait")}</p>}
          {shownError && <ErrorLine text={shownError.text} plan={shownError.plan} />}
        </CardBody>
      </Card>

      {job && <LiveIdea key={job} jobId={job} onDone={finished} onFail={failed} />}

      {ideas === null ? (
        <Skeleton className="h-40" />
      ) : !current ? (
        !job && (
          <Card>
            <EmptyState icon={Lightbulb} title={t("ideas.none")}>
              {t("ideas.noneHint")}
            </EmptyState>
          </Card>
        )
      ) : (
        // While an idea is being written, only it shows: the one open before is not its result.
        !job && <IdeaDetail idea={current} versions={versionsOf(current.id, ideas)} onStarted={started} running={working} projects={projects} />
      )}
    </div>
  );
}
