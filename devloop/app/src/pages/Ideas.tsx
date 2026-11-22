import clsx from "clsx";
import { Hammer, Lightbulb, Loader2, Sparkles, Wand2 } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { core, type GameIdea, type IdeaVerdict, type ScoredIdea } from "../core";
import { LiveIdea } from "../components/LiveIdea";
import { offerIdea } from "../handoff";
import { isMessageKey } from "../i18n";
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

/** Verdicts worth another round: close to the cut, or held back by one weak point. */
const IMPROVABLE: IdeaVerdict[] = ["review", "revise"];

/** Asks the server to improve the idea where it scored weakest; the new version is scored blind again. */
function Improve({ idea, onStarted, busy: running }: { idea: ScoredIdea; onStarted: (jobId: string) => void; busy: boolean }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [focus, setFocus] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const improve = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      onStarted((await core.reviewIdea(idea.id, focus, language)).jobId);
      setFocus("");
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };
  return (
    <form className="space-y-2 rounded-xl border border-zinc-200 px-4 py-3 dark:border-zinc-800" onSubmit={improve}>
      <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("ideas.improveHint")}</p>
      <div className="flex flex-col gap-2 sm:flex-row">
        <input className="input flex-1" maxLength={500} placeholder={t("ideas.improveFocus")} value={focus} onChange={(e) => setFocus(e.target.value)} disabled={busy || running} />
        <Button type="submit" icon={busy ? Loader2 : Wand2} disabled={busy || running}>
          {busy ? t("ideas.improving") : t("ideas.improve")}
        </Button>
      </div>
      {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
    </form>
  );
}

function IdeaDetail({ idea, before, onStarted, busy }: { idea: ScoredIdea; before: ScoredIdea | null; onStarted: (jobId: string) => void; busy: boolean }) {
  const { t } = useLanguage();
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
        {IMPROVABLE.includes(idea.verdict) && <Improve key={idea.id} idea={idea} onStarted={onStarted} busy={busy} />}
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

/** Game ideas written and scored by PilotBlox's server. */
export function Ideas() {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [theme, setTheme] = useState("");
  const [ideas, setIdeas] = useState<ScoredIdea[] | null>(null);
  const [selected, setSelected] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // The idea being written right now, followed live.
  const [job, setJob] = useState<string | null>(null);

  useEffect(() => {
    core.listIdeas().then(
      (list) => {
        setIdeas(list.ideas);
        setSelected((s) => s ?? list.ideas[0]?.id ?? null);
      },
      (reason) => {
        setIdeas([]);
        setError(errorText(reason));
      },
    );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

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
    setIdeas((list) => [made, ...(list ?? [])]);
    setSelected(made.id);
  };
  const failed = (text: string) => {
    setJob(null);
    setError(text);
  };
  const working = busy || job !== null;

  const current = ideas?.find((i) => i.id === selected) ?? null;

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
          {error && <p className="mt-2 text-sm text-red-600 dark:text-red-400">{error}</p>}
        </CardBody>
      </Card>

      {job && <LiveIdea key={job} jobId={job} onDone={finished} onFail={failed} />}

      {ideas === null ? (
        <Skeleton className="h-40" />
      ) : ideas.length === 0 ? (
        job ? null : (
        <Card>
          <EmptyState icon={Lightbulb} title={t("ideas.none")}>
            {t("ideas.noneHint")}
          </EmptyState>
        </Card>
        )
      ) : (
        <div className="grid gap-6 lg:grid-cols-[19rem_1fr]">
          <Card className="h-fit">
            <ul className="p-2">
              {ideas.map((idea) => (
                <li key={idea.id}>
                  <button
                    className={clsx(
                      "focus-ring flex w-full items-center gap-3 rounded-lg px-3 py-2.5 text-left text-sm",
                      idea.id === selected ? "bg-zinc-100 dark:bg-zinc-800" : "hover:bg-zinc-50 dark:hover:bg-zinc-800/50",
                    )}
                    onClick={() => setSelected(idea.id)}
                  >
                    <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-white text-sm font-semibold tabular-nums text-zinc-900 ring-1 ring-zinc-200 dark:bg-zinc-900 dark:text-zinc-100 dark:ring-zinc-700">{idea.total}</span>
                    <span className="min-w-0 flex-1">
                      <span className="block truncate font-medium text-zinc-800 dark:text-zinc-200">{idea.idea.title}</span>
                      <span className="mt-0.5 block">
                        <Badge tone={VERDICT_TONE[idea.verdict]}>{t(`ideas.verdict.${idea.verdict}`)}</Badge>
                      </span>
                    </span>
                  </button>
                </li>
              ))}
            </ul>
          </Card>
          {current && (
            <IdeaDetail
              idea={current}
              before={ideas.find((i) => i.id === current.revisionOf) ?? null}
              busy={working}
              onStarted={(id) => {
                setError(null);
                setJob(id);
              }}
            />
          )}
        </div>
      )}
    </div>
  );
}
