import { ArrowLeft, ArrowRight, Check, CircleDashed, Gamepad2 } from "lucide-react";
import clsx from "clsx";
import { useCallback, useEffect, useRef, useState } from "react";
import { useAgentRun } from "../agentRun";
import { ReaderNotice } from "../components/ReaderNotice";
import { core, type CommitSummary, type WorkingChange } from "../core";
import { useJourney } from "../journey";
import { useErrorText, useLanguage } from "../language";
import { isReader, useLicense } from "../license";
import { isJourneyStep, JOURNEY, projectHref, type Stage } from "../routes";
import { Badge, LinkButton } from "../ui";
import { Launch } from "./Launch";
import { BuildStage } from "./project/BuildStage";
import { CodeStage } from "./project/CodeStage";
import { GrowStage } from "./project/GrowStage";
import { IdeaStage } from "./project/IdeaStage";
import { MetricsStage } from "./project/MetricsStage";
import { Overview } from "./project/Overview";
import { PublishStage } from "./project/PublishStage";
import { TestStage } from "./project/TestStage";

/** Stages that need the server or Roblox: off in reader mode. */
const FULL_ONLY: Stage[] = ["publish", "launch", "metrics", "grow"];

/** One game: its journey on top, and the stage the creator is working on below. */
export function Project({ path, name, stage, file }: { path: string; name: string; stage: Stage; file?: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const license = useLicense();
  const reader = isReader(license);
  const { facts, journey, reload } = useJourney(path);
  const [history, setHistory] = useState<CommitSummary[] | null>(null);
  const [changes, setChanges] = useState<WorkingChange[]>([]);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setError(null);
    try {
      const [entries, pending] = await Promise.all([core.history(path), core.workingChanges(path)]);
      setHistory(entries);
      setChanges(pending);
    } catch (reason) {
      setError(errorText(reason));
    }
    reload();
    // Saved changes go up to the creator's repository when automatic sync is on.
    core.syncRepo(path, true).catch(() => undefined);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, reload]);

  useEffect(() => {
    void load();
  }, [load]);

  // When an agent run ends it has saved its work: the change count and history
  // read during the run are stale, so read them again.
  const run = useAgentRun(path);
  const wasRunning = useRef(false);
  useEffect(() => {
    if (wasRunning.current && !run) void load();
    wasRunning.current = Boolean(run);
  }, [run, load]);

  // The agent's tools act on the project the creator has open.
  useEffect(() => {
    core.setAgentProject(path).catch(() => undefined);
  }, [path]);

  const locked = reader && FULL_ONLY.includes(stage);
  // The steps before and after this one, for the links at the end of the screen.
  const step = isJourneyStep(stage) ? stage : null;
  const at = step ? JOURNEY.indexOf(step) : -1;
  const before = at > 0 ? JOURNEY[at - 1] : null;
  const after = at >= 0 && at < JOURNEY.length - 1 ? JOURNEY[at + 1] : null;
  const view = at >= 0 ? journey?.steps[at] : undefined;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center gap-4">
        <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-indigo-600 text-white shadow-sm">
          <Gamepad2 className="h-5 w-5" />
        </span>
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="truncate text-2xl font-semibold tracking-tight text-zinc-900 dark:text-zinc-50">{name}</h1>
            {changes.length > 0 && <Badge tone="amber">{t("projects.uncommitted", { count: changes.length })}</Badge>}
          </div>
          <p className="truncate font-mono text-xs text-zinc-500 dark:text-zinc-400" title={path}>
            {path}
          </p>
        </div>
      </div>

      {stage === "code" && (
        <div className="border-t border-zinc-200 pt-4 dark:border-zinc-800">
          <h2 className="text-xl font-semibold text-zinc-900 dark:text-zinc-50">{t("code.title")}</h2>
          <p className="mt-1 max-w-3xl text-sm text-zinc-500 dark:text-zinc-400">{t("code.what")}</p>
        </div>
      )}

      {step && (
        <div className="border-t border-zinc-200 pt-5 dark:border-zinc-800">
          <p className="text-xs font-semibold uppercase tracking-wider text-indigo-600 dark:text-indigo-300">{t("journey.stepOf", { n: at + 1, total: JOURNEY.length })}</p>
          <h2 className="mt-1 text-xl font-semibold text-zinc-900 dark:text-zinc-50">{t(`journey.${step}.title`)}</h2>
          <p className="mt-1 max-w-3xl text-sm text-zinc-500 dark:text-zinc-400">{t(`journey.${step}.what`)}</p>
          {/* What closes this step, or what is still missing. */}
          {view && (
            <p
              className={clsx(
                "mt-3 inline-flex items-center gap-2 rounded-full px-3 py-1 text-sm font-medium ring-1 ring-inset",
                view.state === "done"
                  ? "bg-emerald-50 text-emerald-800 ring-emerald-200 dark:bg-emerald-500/10 dark:text-emerald-200 dark:ring-emerald-500/30"
                  : "bg-amber-50 text-amber-900 ring-amber-200 dark:bg-amber-500/10 dark:text-amber-100 dark:ring-amber-500/30",
              )}
            >
              {view.state === "done" ? <Check className="h-3.5 w-3.5" strokeWidth={3} /> : <CircleDashed className="h-3.5 w-3.5" />}
              <span className="opacity-70">{t(view.state === "done" ? "journey.state.done" : view.state === "progress" ? "journey.state.progress" : "journey.state.missing")}</span>
              {t(view.status, view.params)}
            </p>
          )}
        </div>
      )}

      {error && <p className="rounded-lg bg-red-50 px-4 py-3 text-sm text-red-700 dark:bg-red-950/40 dark:text-red-300">{error}</p>}
      {reader && (stage === "overview" || stage === "build" || locked) && <ReaderNotice reason={license?.reason ?? null} />}

      {stage === "overview" && <Overview path={path} facts={facts} journey={journey} lastChange={history?.[0] ?? null} />}
      {stage === "code" && <CodeStage path={path} file={file} onChanged={() => void load()} />}
      {stage === "idea" && <IdeaStage path={path} onChanged={reload} />}
      {stage === "test" && <TestStage path={path} onChanged={reload} />}
      {stage === "build" && <BuildStage path={path} reader={reader} history={history} changes={changes} onChanged={() => void load()} onError={setError} />}
      {!locked && stage === "publish" && <PublishStage path={path} keySaved={facts?.keySaved ?? true} idsSet={facts?.ids ?? true} onChanged={() => void load()} />}
      {!locked && stage === "launch" && <Launch path={path} onChanged={reload} />}
      {!locked && stage === "metrics" && <MetricsStage path={path} facts={facts} onChanged={() => void load()} />}
      {!locked && stage === "grow" && <GrowStage path={path} onChanged={() => void load()} />}

      {step && (
        <div className="flex items-center justify-between gap-3 border-t border-zinc-200 pt-5 dark:border-zinc-800">
          {before ? (
            <LinkButton href={projectHref(path, before)} variant="ghost" icon={ArrowLeft}>
              {t(`journey.${before}.title`)}
            </LinkButton>
          ) : (
            <span />
          )}
          {after && (
            <LinkButton href={projectHref(path, after)} trailing={ArrowRight}>
              {t("journey.then", { step: t(`journey.${after}.title`) })}
            </LinkButton>
          )}
        </div>
      )}
    </div>
  );
}
