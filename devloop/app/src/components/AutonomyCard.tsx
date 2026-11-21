import { formatCredits } from "../credits";
import { Loader2, Play, Repeat, Square, Undo2 } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type AutonomyCycle, type AutonomyRun } from "../core";
import { isMessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, type Tone } from "../ui";

const RUN_TONE: Record<AutonomyRun["status"], Tone> = { running: "blue", done: "green", stopped: "amber" };

function CycleRow({ path, cycle, onUndone }: { path: string; cycle: AutonomyCycle; onUndone: () => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [confirming, setConfirming] = useState(false);
  const [state, setState] = useState<{ ok: boolean; text: string } | null>(null);

  const undo = async () => {
    if (!cycle.commit) return;
    try {
      await core.revertCommit(path, cycle.commit.id);
      setState({ ok: true, text: t("autonomy.undone") });
      onUndone();
    } catch (reason) {
      setState({ ok: false, text: errorText(reason) });
    } finally {
      setConfirming(false);
    }
  };

  return (
    <li className="space-y-1 py-2">
      <div className="flex flex-wrap items-center gap-2 text-sm">
        <span className="font-medium text-zinc-800 dark:text-zinc-200">{t("autonomy.cycle", { n: cycle.seq })}</span>
        <Badge tone={cycle.outcome === "done" ? "green" : "amber"}>{cycle.outcome === "done" ? t("status.done") : t("status.stopped")}</Badge>
        {cycle.commit && <span className="font-mono text-xs text-zinc-500">{cycle.commit.shortId}</span>}
        <span className="ml-auto text-xs text-zinc-500">{t("agent.cost", { cost: formatCredits(cycle.priceUsd, language) })}</span>
        {cycle.commit &&
          !state?.ok &&
          (confirming ? (
            <>
              <Button size="sm" variant="primary" onClick={() => void undo()}>
                {t("autonomy.undoConfirm")}
              </Button>
              <Button size="sm" variant="ghost" onClick={() => setConfirming(false)}>
                {t("common.cancel")}
              </Button>
            </>
          ) : (
            <Button size="sm" variant="ghost" icon={Undo2} onClick={() => setConfirming(true)}>
              {t("autonomy.undo")}
            </Button>
          ))}
      </div>
      {cycle.summary && <p className="whitespace-pre-wrap text-sm text-zinc-600 dark:text-zinc-400">{cycle.summary}</p>}
      {state && <p className={state.ok ? "text-xs text-emerald-700 dark:text-emerald-300" : "text-xs text-red-600 dark:text-red-400"}>{state.text}</p>}
    </li>
  );
}

/** Cycles in a row chosen by the agent, and today's summary with undo per cycle. */
export function AutonomyCard({ path, onChanged }: { path: string; onChanged: () => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [cycles, setCycles] = useState(3);
  const [runs, setRuns] = useState<AutonomyRun[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      const [id, list] = await Promise.all([core.projectId(path), core.autonomyRuns()]);
      const today = new Date().toDateString();
      setRuns(list.runs.filter((r) => r.projectId === id && new Date(r.createdAt).toDateString() === today));
    } catch (reason) {
      setError(errorText(reason));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  useEffect(() => {
    void load();
  }, [load]);

  const running = runs.find((r) => r.status === "running");
  // Follow a running run every 3 s; refresh the project when it ends.
  useEffect(() => {
    if (!running) return;
    const timer = setInterval(() => void load().then(onChanged), 3000);
    return () => clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [running?.id, load]);

  const start = async () => {
    setBusy(true);
    setError(null);
    try {
      await core.autonomyStart(path, cycles);
      await load();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const reason = (code: string | null) => {
    const key = `autonomy.stop.${code ?? "error"}`;
    return isMessageKey(key) ? t(key) : (code ?? "");
  };

  return (
    <Card>
      <CardHeader title={t("autonomy.title")} description={t("autonomy.hint")} icon={Repeat} />
      <CardBody className="space-y-4">
        <div className="flex flex-wrap items-center gap-3">
          <label className="flex items-center gap-2 text-sm text-zinc-700 dark:text-zinc-300">
            {t("autonomy.cycles")}
            <input className="input w-20 py-1" type="number" min={1} max={10} value={cycles} onChange={(e) => setCycles(Math.max(1, Math.min(10, Number(e.target.value) || 1)))} disabled={Boolean(running)} />
          </label>
          {running ? (
            <Button icon={Square} onClick={() => void core.autonomyStop(running.id).then(load, (r) => setError(errorText(r)))}>
              {t("autonomy.stopRun")}
            </Button>
          ) : (
            <Button variant="primary" icon={busy ? Loader2 : Play} disabled={busy} onClick={() => void start()}>
              {t("autonomy.start")}
            </Button>
          )}
        </div>
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
        <div>
          <p className="mb-1 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("autonomy.today")}</p>
          {runs.length === 0 ? (
            <p className="text-sm text-zinc-500">{t("autonomy.none")}</p>
          ) : (
            <ul className="space-y-3">
              {runs.map((run) => (
                <li key={run.id} className="rounded-lg border border-zinc-100 p-3 dark:border-zinc-800">
                  <div className="flex flex-wrap items-center gap-2 text-sm">
                    {run.status === "running" && <Loader2 className="h-4 w-4 animate-spin text-indigo-500" />}
                    <Badge tone={RUN_TONE[run.status]}>{t(`autonomy.status.${run.status}`)}</Badge>
                    <span className="text-zinc-700 dark:text-zinc-300">
                      {t("autonomy.progress", { done: run.cycles.length, max: run.maxCycles })} · {new Date(run.createdAt).toLocaleTimeString(language, { timeStyle: "short" })}
                    </span>
                    {run.status !== "running" && <span className="text-xs text-zinc-500">{reason(run.stopReason)}</span>}
                  </div>
                  {run.cycles.length > 0 && (
                    <ul className="mt-1 divide-y divide-zinc-100 dark:divide-zinc-800">
                      {run.cycles.map((cycle) => (
                        <CycleRow key={cycle.seq} path={path} cycle={cycle} onUndone={onChanged} />
                      ))}
                    </ul>
                  )}
                </li>
              ))}
            </ul>
          )}
        </div>
      </CardBody>
    </Card>
  );
}
