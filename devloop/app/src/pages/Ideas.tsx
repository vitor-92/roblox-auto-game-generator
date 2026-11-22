import clsx from "clsx";
import { Hammer, Lightbulb, Loader2, PencilLine, Sparkles, Wand2 } from "lucide-react";
import { useState, type FormEvent } from "react";
import { core, type GameIdea, type IdeaVerdict, type ScoredIdea } from "../core";
import { LiveIdea } from "../components/LiveIdea";
import { offerIdea } from "../handoff";
import { isMessageKey } from "../i18n";
import { addIdea, ideaHref, latestVersions, useIdeas, VERDICT_DOT, versionsOf } from "../ideasStore";
import { useErrorText, useLanguage } from "../language";
import { JOURNEY } from "../routes";
import { Badge, Button, Card, CardBody, CardHeader, EmptyState, PageHeader, Skeleton, type Tone } from "../ui";

export const VERDICT_TONE: Record<IdeaVerdict, Tone> = {
  toy_test: "green",
  review: "blue",
  revise: "amber",
  discard: "neutral",
  fails_requirement: "red",
};

const SECTIONS = ["coreAction", "firstMinute", "loop", "comeBack", "social", "monetization", "risks"] as const satisfies readonly (keyof GameIdea)[];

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
  const [error, setError] = useState<string | null>(null);
  const start = async (asked: string) => {
    setBusy(true);
    setError(null);
    try {
      onStarted((await core.reviewIdea(idea.id, "", language, asked)).jobId);
      setChange("");
    } catch (reason) {
      setError(errorText(reason));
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
    <form className="space-y-2 rounded-xl border border-zinc-200 px-4 py-3 dark:border-zinc-800" onSubmit={apply}>
      <p className="flex items-center gap-2 text-sm font-medium text-zinc-800 dark:text-zinc-200">
        <PencilLine className="h-4 w-4 text-indigo-500" />
        {t("ideas.change.title")}
      </p>
      <textarea className="input min-h-[4.5rem] w-full resize-y py-2" maxLength={1000} placeholder={t("ideas.change.placeholder")} value={change} onChange={(e) => setChange(e.target.value)} disabled={off} />
      <div className="flex flex-wrap items-center gap-2">
        <Button type="submit" variant="primary" icon={busy ? Loader2 : PencilLine} disabled={off || !change.trim()}>
          {t("ideas.change.apply")}
        </Button>
        {IMPROVABLE.includes(idea.verdict) && (
          <Button type="button" icon={Wand2} disabled={off} onClick={() => void start("")} title={t("ideas.improveHint")}>
            {t("ideas.change.auto")}
          </Button>
        )}
        <p className="min-w-0 flex-1 text-xs text-zinc-500">{t("ideas.change.hint")}</p>
      </div>
      {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
    </form>
  );
}

function IdeaDetail({ idea, versions, onStarted, running }: { idea: ScoredIdea; versions: ScoredIdea[]; onStarted: (jobId: string) => void; running: boolean }) {
  const { t } = useLanguage();
  const before = versions[versions.findIndex((v) => v.id === idea.id) - 1] ?? null;
  // Step 1 hands over to step 2: the new game opens on Build with this request written.
  const build = () => {
    offerIdea(idea.idea.title, t("ideas.buildTask", { title: idea.idea.title, pitch: idea.idea.pitch, coreAction: idea.idea.coreAction, firstMinute: idea.idea.firstMinute, loop: idea.idea.loop }), {
      title: idea.idea.title,
      pitch: idea.idea.pitch,
      sections: Object.fromEntries(SECTIONS.map((section) => [section, idea.idea[section]])),
    });
    window.location.hash = "#/new";
  };
  const label = (id: string, fallback: string) => {
    const key = `ideas.criterion.${id}`;
    return isMessageKey(key) ? t(key) : fallback;
  };
  return (
    <Card>
      <CardHeader
        title={idea.idea.title}
        description={idea.idea.pitch}
        icon={Lightbulb}
        action={
          <div className="flex items-center gap-2">
            <span className="text-2xl font-semibold tabular-nums text-zinc-900 dark:text-zinc-50">{idea.total}</span>
            <Badge tone={VERDICT_TONE[idea.verdict]}>{t(`ideas.verdict.${idea.verdict}`)}</Badge>
          </div>
        }
      />
      <CardBody className="space-y-5">
        {versions.length > 1 && (
          <div className="flex flex-wrap items-center gap-1.5 text-xs">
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
        <div className="flex flex-wrap items-center gap-3 rounded-xl bg-indigo-50 px-4 py-3 dark:bg-indigo-500/10">
          <p className="min-w-0 flex-1 text-sm text-indigo-900 dark:text-indigo-100">{t(`ideas.verdictHint.${idea.verdict}`)}</p>
          <Button variant="primary" icon={Hammer} onClick={build}>
            {t("ideas.build")}
          </Button>
        </div>
        {idea.revisionOf && (
          <div className="rounded-xl bg-zinc-50 px-4 py-3 text-sm dark:bg-zinc-800/50">
            <p className="font-medium text-zinc-800 dark:text-zinc-200">{before ? t("ideas.revisedFrom", { before: before.total, after: idea.total }) : t("ideas.revised")}</p>
            {idea.changes && <p className="mt-1 text-zinc-600 dark:text-zinc-400">{idea.changes}</p>}
          </div>
        )}
        <ChangeIdea key={idea.id} idea={idea} onStarted={onStarted} running={running} />
        <dl className="grid gap-4 sm:grid-cols-2">
          {SECTIONS.map((section) => (
            <div key={section}>
              <dt className="text-xs font-medium uppercase tracking-wide text-zinc-500">{t(`ideas.section.${section}`)}</dt>
              <dd className="mt-1 text-sm text-zinc-800 dark:text-zinc-200">{idea.idea[section]}</dd>
            </div>
          ))}
        </dl>
        <div>
          <p className="mb-2 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("ideas.criteria")}</p>
          <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
            {idea.criteria.map((c) => (
              <li key={c.id} className="flex flex-col gap-1 py-2 sm:flex-row sm:items-start sm:gap-4">
                <span className="flex w-56 shrink-0 items-center justify-between gap-2 text-sm font-medium text-zinc-800 dark:text-zinc-200">
                  {label(c.id, c.label)}
                  <ScoreBar score={c.score} />
                </span>
                <span className="text-sm text-zinc-600 dark:text-zinc-400">{c.reason}</span>
              </li>
            ))}
          </ul>
        </div>
      </CardBody>
    </Card>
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
  const [error, setError] = useState<string | null>(null);
  // The idea being written right now, followed live.
  const [job, setJob] = useState<string | null>(null);

  const generate = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      setJob((await core.newIdea(theme, language)).jobId);
    } catch (reason) {
      setError(errorText(reason));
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
  const failed = (text: string) => {
    setJob(null);
    setError(text);
  };
  const started = (jobId: string) => {
    setError(null);
    setJob(jobId);
  };
  const working = busy || job !== null;

  // The idea asked for, or the newest one.
  const current = (id && ideas?.find((i) => i.id === id)) || (ideas ? latestVersions(ideas)[0] : undefined);
  const shownError = error ?? (loadError ? errorText(loadError) : null);

  return (
    <div className="space-y-6">
      <PageHeader eyebrow={t("journey.stepOf", { n: 1, total: JOURNEY.length })} title={t("ideas.title")} description={t("ideas.subtitle")} />
      <Card>
        <CardBody>
          <form className="flex flex-col gap-2 sm:flex-row" onSubmit={generate}>
            <input className="input flex-1" maxLength={500} placeholder={t("ideas.theme")} value={theme} onChange={(e) => setTheme(e.target.value)} disabled={working} />
            <Button type="submit" variant="primary" icon={working ? Loader2 : Sparkles} disabled={working}>
              {working ? t("ideas.working") : t("ideas.generate")}
            </Button>
          </form>
          {working && <p className="mt-2 text-sm text-zinc-500">{t("ideas.wait")}</p>}
          {shownError && <p className="mt-2 text-sm text-red-600 dark:text-red-400">{shownError}</p>}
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
        <IdeaDetail idea={current} versions={versionsOf(current.id, ideas)} onStarted={started} running={working} />
      )}
    </div>
  );
}
