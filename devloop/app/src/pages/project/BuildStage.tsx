import clsx from "clsx";
import { CheckCircle2, CircleSlash, FileDiff, History, Play, Save, Undo2, XCircle } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { AgentCard } from "../../components/AgentCard";
import { core, type CommitDiff, type CommitSummary, type StepReport, type WorkingChange } from "../../core";
import { isMessageKey, type MessageKey } from "../../i18n";
import { useErrorText, useLanguage } from "../../language";
import { Badge, Button, Card, CardBody, CardHeader, EmptyState, Skeleton, type Tone } from "../../ui";

/** A check's one-line result in the creator's language; the core's English line for codes this app does not know. */
export function summaryText(step: Pick<StepReport, "summary" | "code" | "params">, t: (key: MessageKey, vars?: Record<string, string | number>) => string): string {
  const key = `check.summary.${step.code ?? ""}`;
  return step.code && isMessageKey(key) ? t(key, step.params) : step.summary;
}

const OUTCOME_TONE: Record<StepReport["outcome"], Tone> = { passed: "green", failed: "red", skipped: "neutral" };
const OUTCOME_ICON = { passed: CheckCircle2, failed: XCircle, skipped: CircleSlash };

function when(seconds: number, language: string): string {
  return new Date(seconds * 1000).toLocaleString(language, { dateStyle: "medium", timeStyle: "short" });
}

function Patch({ text }: { text: string }) {
  return (
    <pre className="max-h-96 overflow-auto rounded-lg bg-zinc-50 p-3 font-mono text-xs leading-5 dark:bg-zinc-950">
      {text.split("\n").map((line, index) => (
        <div
          key={index}
          className={clsx(
            line.startsWith("+") && !line.startsWith("+++") && "text-emerald-700 dark:text-emerald-400",
            line.startsWith("-") && !line.startsWith("---") && "text-red-700 dark:text-red-400",
            line.startsWith("@@") && "text-indigo-600 dark:text-indigo-400",
          )}
        >
          {line || " "}
        </div>
      ))}
    </pre>
  );
}

function DiffView({ diff }: { diff: CommitDiff }) {
  const { t } = useLanguage();
  return (
    <div className="space-y-4">
      {diff.files.map((file) => (
        <div key={file.path}>
          <div className="mb-1.5 flex flex-wrap items-center gap-2 text-sm">
            <span className="font-mono text-zinc-900 dark:text-zinc-100">{file.old_path ? `${file.old_path} → ${file.path}` : file.path}</span>
            <Badge>{t(`change.${file.kind}`)}</Badge>
            {!file.binary && (
              <span className="text-xs text-zinc-500">
                <span className="text-emerald-600">+{file.additions}</span> <span className="text-red-600">−{file.deletions}</span>
              </span>
            )}
          </div>
          {file.binary ? <p className="text-sm text-zinc-500">{t("project.binary")}</p> : <Patch text={file.patch} />}
          {file.truncated && <p className="mt-1 text-xs text-amber-600">{t("project.truncated")}</p>}
        </div>
      ))}
    </div>
  );
}

function Checks({ path }: { path: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [steps, setSteps] = useState<StepReport[] | null>(null);
  const [running, setRunning] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const run = async () => {
    setRunning(true);
    setError(null);
    try {
      setSteps(await core.runChecks(path));
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setRunning(false);
    }
  };

  return (
    <Card>
      <CardHeader
        title={t("project.checks")}
        description={t("project.checksHint")}
        icon={Play}
        action={
          <Button size="sm" variant="primary" icon={Play} onClick={() => void run()} disabled={running}>
            {running ? t("project.running") : t("project.runChecks")}
          </Button>
        }
      />
      {(steps || error) && (
        <CardBody className="space-y-3">
          {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
          {steps?.map((step) => {
            const Icon = OUTCOME_ICON[step.outcome];
            return (
              <div key={step.kind} className="rounded-lg border border-zinc-100 p-3 dark:border-zinc-800">
                <div className="flex flex-wrap items-center gap-2 text-sm">
                  <Icon className={clsx("h-4 w-4", step.outcome === "passed" ? "text-emerald-500" : step.outcome === "failed" ? "text-red-500" : "text-zinc-400")} />
                  <span className="font-medium text-zinc-900 dark:text-zinc-100">{t(`check.${step.kind}`)}</span>
                  <Badge tone={OUTCOME_TONE[step.outcome]}>{t(`outcome.${step.outcome}`)}</Badge>
                  <span className="text-zinc-500 dark:text-zinc-400">{summaryText(step, t)}</span>
                  <span className="ml-auto text-xs text-zinc-400">{(step.millis / 1000).toFixed(1)} s</span>
                </div>
                {step.diagnostics.length > 0 && (
                  <ul className="mt-2 space-y-1 font-mono text-xs">
                    {step.diagnostics.slice(0, 50).map((d, i) => (
                      <li key={i} className={d.severity === "error" ? "text-red-700 dark:text-red-400" : "text-amber-700 dark:text-amber-400"}>
                        {d.file ? `${d.file}${d.line ? `:${d.line}` : ""} ` : ""}
                        {d.message}
                      </li>
                    ))}
                  </ul>
                )}
                {step.outcome === "failed" && step.output && <pre className="mt-2 max-h-48 overflow-auto rounded bg-zinc-50 p-2 font-mono text-xs dark:bg-zinc-950">{step.output}</pre>}
              </div>
            );
          })}
        </CardBody>
      )}
    </Card>
  );
}

function Changes({ path, changes, onSaved }: { path: string; changes: WorkingChange[]; onSaved: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [message, setMessage] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const save = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await core.commitChanges(path, message);
      setMessage("");
      onSaved();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader title={t("project.changes")} icon={Save} />
      <CardBody>
        {changes.length === 0 ? (
          <p className="text-sm text-zinc-500 dark:text-zinc-400">{t("project.noChanges")}</p>
        ) : (
          <form className="space-y-3" onSubmit={save}>
            <ul className="space-y-1 text-sm">
              {changes.map((change) => (
                <li key={change.path} className="flex items-center gap-2">
                  <Badge tone={change.kind === "deleted" ? "red" : change.kind === "added" ? "green" : "amber"}>{t(`change.${change.kind}`)}</Badge>
                  <span className="truncate font-mono text-xs">{change.path}</span>
                </li>
              ))}
            </ul>
            <input className="input w-full" placeholder={t("project.message")} value={message} onChange={(e) => setMessage(e.target.value)} />
            {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
            <Button type="submit" variant="primary" icon={Save} disabled={busy || !message.trim()}>
              {t("project.save")}
            </Button>
          </form>
        )}
      </CardBody>
    </Card>
  );
}

/** Step 2: ask the agent, review what changed, run the checks, undo if needed. */
export function BuildStage({ path, reader, history, changes, onChanged, onError }: { path: string; reader: boolean; history: CommitSummary[] | null; changes: WorkingChange[]; onChanged: () => void; onError: (text: string) => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [selected, setSelected] = useState<string | null>(null);
  const [diff, setDiff] = useState<CommitDiff | null>(null);

  useEffect(() => {
    if (!selected) return setDiff(null);
    core.commitDiff(path, selected).then(setDiff, (reason) => onError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, selected]);

  const undo = async (entry: CommitSummary) => {
    if (!window.confirm(t("project.undoConfirm", { summary: entry.summary }))) return;
    try {
      const revert = await core.revertCommit(path, entry.id);
      onChanged();
      setSelected(revert.id);
    } catch (reason) {
      onError(errorText(reason));
    }
  };

  const current = history?.find((entry) => entry.id === selected);

  return (
    <div className="space-y-6">
      {!reader && <AgentCard path={path} onFinished={onChanged} />}
      <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
        <Changes path={path} changes={changes} onSaved={onChanged} />
        <Checks path={path} />
      </div>
      <div className="grid grid-cols-1 gap-6 xl:grid-cols-5">
        <Card className="xl:col-span-2">
          <CardHeader title={t("project.history")} description={t("project.historyHint")} icon={History} />
          {!history ? (
            <CardBody>
              <Skeleton className="h-40" />
            </CardBody>
          ) : (
            <ul className="max-h-[28rem] divide-y divide-zinc-100 overflow-y-auto dark:divide-zinc-800">
              {history.map((entry) => (
                <li key={entry.id}>
                  <button
                    className={clsx(
                      "focus-ring w-full px-5 py-3 text-left transition-colors",
                      entry.id === selected ? "bg-indigo-50 dark:bg-indigo-950/40" : "hover:bg-zinc-50 dark:hover:bg-zinc-800/40",
                    )}
                    onClick={() => setSelected(entry.id)}
                  >
                    <div className="truncate text-sm font-medium text-zinc-900 dark:text-zinc-100">{entry.summary}</div>
                    <div className="mt-0.5 text-xs text-zinc-500 dark:text-zinc-400">
                      <span className="font-mono">{entry.short_id}</span> · {entry.author} · {when(entry.time, language)}
                    </div>
                  </button>
                </li>
              ))}
            </ul>
          )}
        </Card>
        <Card className="xl:col-span-3">
          {current && (
            <CardHeader
              title={current.summary}
              icon={FileDiff}
              action={
                current.parents === 1 && (
                  <Button size="sm" icon={Undo2} onClick={() => void undo(current)}>
                    {t("project.undo")}
                  </Button>
                )
              }
            />
          )}
          <CardBody>{diff && diff.commit.id === selected ? <DiffView diff={diff} /> : <EmptyState icon={FileDiff} title={t("project.selectEntry")} />}</CardBody>
        </Card>
      </div>
    </div>
  );
}
