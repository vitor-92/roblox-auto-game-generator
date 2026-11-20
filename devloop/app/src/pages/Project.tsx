import clsx from "clsx";
import { ArrowLeft, CheckCircle2, CircleSlash, FileDiff, History, Play, Rocket, Save, Undo2, XCircle } from "lucide-react";
import { useCallback, useEffect, useState, type FormEvent } from "react";
import { AgentCard } from "../components/AgentCard";
import { SchedulesCard } from "../components/SchedulesCard";
import { AutonomyCard } from "../components/AutonomyCard";
import { TelemetryCard } from "../components/TelemetryCard";
import { isReader, useLicense } from "../license";
import { ReaderNotice } from "../components/ReaderNotice";
import { core, type CommitDiff, type CommitSummary, type StepReport, type WorkingChange } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, EmptyState, PageHeader, Skeleton, type Tone } from "../ui";
import { isMessageKey, type MessageKey } from "../i18n";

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

function idText(value: number | null): string {
  return value === null ? "" : String(value);
}

function parseId(text: string): number | null {
  const trimmed = text.trim();
  return /^\d{1,19}$/.test(trimmed) ? Number(trimmed) : null;
}

function RobloxCard({ path }: { path: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [universe, setUniverse] = useState("");
  const [place, setPlace] = useState("");
  const [saved, setSaved] = useState<{ universeId: number | null; placeId: number | null } | null>(null);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<{ ok: boolean; text: string } | null>(null);

  useEffect(() => {
    core.projectSettings(path).then(
      (settings) => {
        setSaved(settings);
        setUniverse(idText(settings.universeId));
        setPlace(idText(settings.placeId));
      },
      (reason) => setNotice({ ok: false, text: errorText(reason) }),
    );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  const dirty = idText(saved?.universeId ?? null) !== universe.trim() || idText(saved?.placeId ?? null) !== place.trim();
  const valid = parseId(universe) !== null && parseId(place) !== null;

  const saveIds = async () => {
    setNotice(null);
    try {
      setSaved(await core.saveProjectSettings(path, { universeId: parseId(universe), placeId: parseId(place) }));
    } catch (reason) {
      setNotice({ ok: false, text: errorText(reason) });
    }
  };

  const publish = async (live: boolean) => {
    const placeId = saved?.placeId ?? null;
    if (live && (placeId === null || !window.confirm(t("roblox.liveConfirm", { place: placeId })))) return;
    setBusy(true);
    setNotice(null);
    try {
      const done = await core.publish(path, live, live ? placeId : null);
      setNotice({ ok: true, text: t(done.live ? "roblox.publishedLive" : "roblox.published", { version: done.version_number }) });
    } catch (reason) {
      setNotice({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader title={t("roblox.title")} description={t("roblox.hint")} icon={Rocket} />
      <CardBody className="space-y-4">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <label className="block">
            <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("roblox.universe")}</span>
            <input className="input mt-1 w-full font-mono" inputMode="numeric" value={universe} onChange={(e) => setUniverse(e.target.value)} />
          </label>
          <label className="block">
            <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("roblox.place")}</span>
            <input className="input mt-1 w-full font-mono" inputMode="numeric" value={place} onChange={(e) => setPlace(e.target.value)} />
          </label>
        </div>
        <div className="flex flex-wrap gap-2">
          {dirty && (
            <Button onClick={() => void saveIds()} disabled={!valid}>
              {t("roblox.saveIds")}
            </Button>
          )}
          <Button variant="primary" icon={Rocket} onClick={() => void publish(false)} disabled={busy || dirty || !valid}>
            {busy ? t("roblox.publishing") : t("roblox.publishSaved")}
          </Button>
          <Button variant="ghost" onClick={() => void publish(true)} disabled={busy || dirty || !valid}>
            {t("roblox.publishLive")}
          </Button>
        </div>
        {notice && <p className={clsx("text-sm", notice.ok ? "text-emerald-700 dark:text-emerald-400" : "text-red-600 dark:text-red-400")}>{notice.text}</p>}
      </CardBody>
    </Card>
  );
}

export function Project({ path, name }: { path: string; name: string }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const license = useLicense();
  const reader = isReader(license);
  const [history, setHistory] = useState<CommitSummary[] | null>(null);
  const [changes, setChanges] = useState<WorkingChange[]>([]);
  const [selected, setSelected] = useState<string | null>(null);
  const [diff, setDiff] = useState<CommitDiff | null>(null);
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
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  useEffect(() => {
    void load();
  }, [load]);

  // The agent's tools act on the project the creator has open.
  useEffect(() => {
    core.setAgentProject(path).catch(() => undefined);
  }, [path]);

  useEffect(() => {
    if (!selected) return setDiff(null);
    core.commitDiff(path, selected).then(setDiff, (reason) => setError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, selected]);

  const undo = async (entry: CommitSummary) => {
    if (!window.confirm(t("project.undoConfirm", { summary: entry.summary }))) return;
    try {
      const revert = await core.revertCommit(path, entry.id);
      await load();
      setSelected(revert.id);
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const current = history?.find((entry) => entry.id === selected);

  return (
    <div className="space-y-6">
      <PageHeader
        eyebrow={
          <a href="#/" className="focus-ring inline-flex items-center gap-1 rounded hover:text-zinc-900 dark:hover:text-zinc-100">
            <ArrowLeft className="h-3.5 w-3.5" />
            {t("common.back")}
          </a>
        }
        title={name}
        description={<span className="font-mono text-xs">{path}</span>}
      />
      {error && <p className="rounded-lg bg-red-50 px-4 py-3 text-sm text-red-700 dark:bg-red-950/40 dark:text-red-300">{error}</p>}
      {reader ? (
        <ReaderNotice reason={license?.reason ?? null} />
      ) : (
        <>
          <AgentCard path={path} onFinished={() => void load()} />
          <AutonomyCard path={path} onChanged={() => void load()} />
          <SchedulesCard path={path} />
        </>
      )}
      <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
        <Changes path={path} changes={changes} onSaved={() => void load()} />
        <Checks path={path} />
        {!reader && <RobloxCard path={path} />}
        {!reader && (
          <Card>
            <CardHeader
              title={t("launch.title")}
              description={t("launch.hint")}
              icon={Rocket}
              action={
                <a href={`#/launch/${encodeURIComponent(path)}`} className="focus-ring inline-flex items-center gap-1.5 rounded-lg bg-indigo-600 px-3 py-1.5 text-sm font-semibold text-white hover:bg-indigo-500">
                  <Rocket className="h-4 w-4" />
                  {t("launch.open")}
                </a>
              }
            />
          </Card>
        )}
        {!reader && <TelemetryCard path={path} onChanged={() => void load()} />}
      </div>
      <div className="grid grid-cols-1 gap-6 xl:grid-cols-5">
        <Card className="xl:col-span-2">
          <CardHeader title={t("project.history")} icon={History} />
          {!history ? (
            <CardBody>
              <Skeleton className="h-40" />
            </CardBody>
          ) : (
            <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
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
          <CardHeader
            title={current?.summary ?? t("project.history")}
            icon={FileDiff}
            action={
              current &&
              current.parents === 1 && (
                <Button size="sm" icon={Undo2} onClick={() => void undo(current)}>
                  {t("project.undo")}
                </Button>
              )
            }
          />
          <CardBody>{diff && diff.commit.id === selected ? <DiffView diff={diff} /> : <EmptyState icon={FileDiff} title={t("project.selectEntry")} />}</CardBody>
        </Card>
      </div>
    </div>
  );
}
