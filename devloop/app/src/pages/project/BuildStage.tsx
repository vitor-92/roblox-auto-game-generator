import clsx from "clsx";
import { ArrowRight, Code2, FileDiff, FlaskConical, History, Save, Undo2 } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { AgentCard } from "../../components/AgentCard";
import { IdeaSummary, RoadmapCards, type AgentAsk } from "../../components/Roadmap";
import { core, type CommitDiff, type CommitSummary, type WorkingChange } from "../../core";
import { useErrorText, useLanguage } from "../../language";
import { projectHref } from "../../routes";
import { Badge, Button, Callout, Card, CardBody, CardHeader, EmptyState, LinkButton, Skeleton } from "../../ui";
import { confirmed } from "../../confirm";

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
      <CardHeader
        title={t("project.changes")}
        icon={Save}
        action={
          <LinkButton href={projectHref(path, "code")} size="sm" icon={Code2}>
            {t("code.open")}
          </LinkButton>
        }
      />
      <CardBody>
        {changes.length === 0 ? (
          <p className="text-sm text-zinc-500 dark:text-zinc-400">{t("project.noChanges")}</p>
        ) : (
          <form className="space-y-3" onSubmit={save}>
            <ul className="space-y-1 text-sm">
              {changes.map((change) => (
                <li key={change.path} className="flex items-center gap-2">
                  <Badge tone={change.kind === "deleted" ? "red" : change.kind === "added" ? "green" : "amber"}>{t(`change.${change.kind}`)}</Badge>
                  <a href={projectHref(path, "code", change.path)} className="focus-ring truncate rounded font-mono text-xs hover:text-indigo-600 hover:underline dark:hover:text-indigo-300">
                    {change.path}
                  </a>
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

/** Step 2: ask the agent, review what changed, undo if needed; then on to the test. */
export function BuildStage({ path, reader, history, changes, onChanged, onError }: { path: string; reader: boolean; history: CommitSummary[] | null; changes: WorkingChange[]; onChanged: () => void; onError: (text: string) => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [selected, setSelected] = useState<string | null>(null);
  const [diff, setDiff] = useState<CommitDiff | null>(null);
  const [ask, setAsk] = useState<AgentAsk | null>(null);
  const [agentBusy, setAgentBusy] = useState(false);

  useEffect(() => {
    if (!selected) return setDiff(null);
    core.commitDiff(path, selected).then(setDiff, (reason) => onError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, selected]);

  const undo = async (entry: CommitSummary) => {
    if (!(await confirmed(t("project.undoConfirm", { summary: entry.summary })))) return;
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
      <IdeaSummary path={path} />
      <RoadmapCards path={path} refresh={history?.[0]?.id} busy={reader || agentBusy} onAsk={(next) => setAsk({ ...next, n: Date.now() })} />
      {!reader && <AgentCard path={path} onFinished={onChanged} ask={ask} onBusy={setAgentBusy} />}
      <Changes path={path} changes={changes} onSaved={onChanged} />
      <Callout
        icon={FlaskConical}
        action={
          <LinkButton href={projectHref(path, "test")} trailing={ArrowRight}>
            {t("journey.test.cta")}
          </LinkButton>
        }
      >
        {t("build.thenTest")}
      </Callout>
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
