import clsx from "clsx";
import { ArrowRight, Bot, CheckCircle2, ChevronDown, ChevronUp, ListChecks, Loader2, Square, XCircle } from "lucide-react";
import { type FormEvent, useCallback, useEffect, useRef, useState } from "react";
import { core, type SessionProgress, type SessionStatus, type WalletSummary } from "../core";
import { clearTask, pendingTask } from "../handoff";
import type { RoadmapItem } from "../roadmap";
import { askForStep, nextRoadmapStep, rememberAsked, writeDraftRoadmap, type AgentAsk } from "./Roadmap";
import { formatCredits } from "../credits";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, type Tone } from "../ui";

const STATUS_TONE: Record<SessionStatus, Tone> = {
  queued: "amber",
  running: "blue",
  waiting_tool: "blue",
  waiting_approval: "amber",
  paused: "amber",
  done: "green",
  failed: "red",
  stopped: "neutral",
};

/** Requests a new creator can start from, one click to fill the box. */
const SUGGESTIONS = ["firstMinute", "map", "shop", "save", "leaderboard", "phone", "sounds", "daily"] as const;

const OPEN: SessionStatus[] = ["queued", "running", "waiting_tool", "waiting_approval", "paused"];

/** Ask the agent for something in this project and follow it live. */
export function AgentCard({ path, onFinished, ask, onBusy }: { path: string; onFinished: () => void; ask?: AgentAsk | null; onBusy?: (busy: boolean) => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  // A game created from an idea arrives with its first request written.
  const [pending] = useState(() => pendingTask(path));
  const [task, setTask] = useState(pending.task);
  // The kind that came with a written request (a first build, a fix) goes with it; a request typed here is a plain cycle.
  const [kind, setKind] = useState(pending.kind);
  useEffect(clearTask, [path]);
  const box = useRef<HTMLTextAreaElement>(null);
  // A step picked on the roadmap: its request goes in the box, ready to run.
  useEffect(() => {
    if (!ask) return;
    setTask(ask.task);
    setKind(ask.kind);
    box.current?.scrollIntoView({ behavior: "smooth", block: "center" });
    box.current?.focus();
  }, [ask]);
  const [current, setCurrent] = useState<SessionProgress | null>(null);
  const [history, setHistory] = useState<SessionProgress[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [wallet, setWallet] = useState<WalletSummary | null>(null);
  // Long requests (a first build) show a few lines until opened.
  const [fullTask, setFullTask] = useState(false);
  useEffect(() => setFullTask(false), [current?.id]);

  const loadHistory = useCallback(() => {
    Promise.all([core.projectId(path), core.listSessions()]).then(
      ([id, list]) => {
        // Only this game's runs.
        const mine = list.sessions.filter((s) => s.projectId === id);
        setHistory(mine);
        const open = mine.find((s) => OPEN.includes(s.status));
        if (open) setCurrent((c) => c ?? open);
      },
      () => undefined,
    );
  }, [path]);

  useEffect(loadHistory, [loadHistory]);

  // The estimate before a run (credits charged only after the beta).
  useEffect(() => {
    core.wallet().then(setWallet, () => undefined);
  }, [current?.status]);

  // Live progress every 2 s while a session is open.
  useEffect(() => {
    if (!current || !OPEN.includes(current.status)) return;
    const timer = setInterval(() => {
      core.sessionProgress(current.id).then(
        (next) => {
          setCurrent(next);
          if (!OPEN.includes(next.status)) {
            loadHistory();
            onFinished();
          }
        },
        (reason) => setError(errorText(reason)),
      );
    }, 2000);
    return () => clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [current?.id, current?.status]);

  /** Starts a run with this request (the box's, or the next roadmap step's). */
  const start = async (request: string, runKind: typeof kind) => {
    setBusy(true);
    setError(null);
    try {
      if (runKind === "first_build") await writeDraftRoadmap(path, t);
      const { id } = await core.startSession(request, runKind);
      setCurrent(await core.sessionProgress(id));
      setTask("");
      setKind("cycle");
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const run = async (event: FormEvent) => {
    event.preventDefault();
    await start(task, kind);
  };

  // After a run, the roadmap's next step, one click away (no scrolling back up to the roadmap).
  const [step, setStep] = useState<RoadmapItem | null>(null);
  useEffect(() => {
    if (!current || OPEN.includes(current.status)) return;
    let alive = true;
    void nextRoadmapStep(path).then((item) => alive && setStep(item));
    return () => {
      alive = false;
    };
  }, [path, current?.id, current?.status]);

  const runStep = async (item: RoadmapItem) => {
    rememberAsked(path, item.id);
    const ask = askForStep(path, item, true, t);
    await start(ask.task, ask.kind);
  };

  const open = current && OPEN.includes(current.status);
  useEffect(() => onBusy?.(Boolean(open)), [open, onBusy]);
  // What the credits paid, once they are charged; the AI's cost during the beta.
  const chargeText = (s: SessionProgress) => (s.chargedUsd != null ? t("agent.charged", { cost: formatCredits(s.chargedUsd, language) }) : t("agent.cost", { cost: formatCredits(s.priceUsd, language) }));

  return (
    <Card>
      <CardHeader title={t("agent.title")} description={t("agent.hint")} icon={Bot} />
      <CardBody className="space-y-4">
        {current && (
          <div className={clsx("rounded-lg border p-4", open ? "border-indigo-200 bg-indigo-50/60 dark:border-indigo-500/30 dark:bg-indigo-500/5" : "border-zinc-200 dark:border-zinc-800")}>
            <div className="flex flex-wrap items-center gap-2 text-sm">
              {open ? <Loader2 className="h-4 w-4 animate-spin text-indigo-500" /> : current.status === "done" ? <CheckCircle2 className="h-4 w-4 text-emerald-500" /> : <XCircle className="h-4 w-4 text-zinc-400" />}
              <span className="font-semibold text-zinc-900 dark:text-zinc-100">{open ? t("agent.working") : t("agent.lastRun")}</span>
              <Badge tone={STATUS_TONE[current.status]}>{t(`status.${current.status}`)}</Badge>
              <span className="ml-auto text-xs text-zinc-500">
                {t("agent.steps", { n: current.steps.length })} · {chargeText(current)}
              </span>
              {open && (
                <Button size="sm" icon={Square} onClick={() => void core.stopSession(current.id).catch((r) => setError(errorText(r)))}>
                  {t("agent.stop")}
                </Button>
              )}
            </div>
            <div className="mt-3 rounded-md bg-white/70 p-3 dark:bg-zinc-900/60">
              <p className="mb-1 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("agent.request")}</p>
              <p className={clsx("whitespace-pre-wrap text-sm text-zinc-700 dark:text-zinc-300", !fullTask && "line-clamp-3")}>{current.task}</p>
              {current.task.length > 240 && (
                <button type="button" className="focus-ring mt-1 inline-flex items-center gap-1 rounded text-xs font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-300" onClick={() => setFullTask((v) => !v)}>
                  {fullTask ? <ChevronUp className="h-3.5 w-3.5" /> : <ChevronDown className="h-3.5 w-3.5" />}
                  {fullTask ? t("agent.showLess") : t("agent.showAll")}
                </button>
              )}
            </div>
            {current.steps.length > 0 ? (
              <ul className="mt-3 max-h-64 space-y-0.5 overflow-auto font-mono text-xs">
                {current.steps.map((step, i) => (
                  <li key={i} className={clsx(step.ok ? "text-zinc-600 dark:text-zinc-400" : "text-red-600 dark:text-red-400")}>
                    {step.ok ? "✓" : "✗"} {step.tool}
                    {step.path ? ` ${step.path}` : ""}
                    {step.code ? ` (${step.code})` : ""}
                  </li>
                ))}
              </ul>
            ) : (
              open && <p className="mt-3 text-xs text-zinc-500">{t("agent.starting")}</p>
            )}
            {current.stopCode && <p className="mt-2 text-sm text-amber-700 dark:text-amber-300">{t(`stop.${current.stopCode}`)}</p>}
            {current.finalText && <p className="mt-2 whitespace-pre-wrap text-sm text-zinc-700 dark:text-zinc-300">{current.finalText}</p>}
            {open && <p className="mt-3 text-xs text-zinc-500">{t("agent.waitHint")}</p>}
          </div>
        )}

        {/* After a run: the roadmap's next step (or the same one, when the run did not finish it). */}
        {current && !open && step && (
          <div className="flex flex-wrap items-center gap-3 rounded-lg border border-indigo-200 bg-indigo-50/60 p-3 dark:border-indigo-500/30 dark:bg-indigo-500/5">
            <ListChecks className="h-5 w-5 shrink-0 text-indigo-600 dark:text-indigo-300" />
            <div className="min-w-0 flex-1">
              <p className="text-xs font-medium uppercase tracking-wide text-indigo-700 dark:text-indigo-300">{current.task.includes(step.title) ? t("agent.nextStep.same") : t("agent.nextStep.title")}</p>
              <p className="truncate text-sm font-medium text-zinc-900 dark:text-zinc-100" title={step.detail}>
                {step.title}
              </p>
            </div>
            <Button variant="primary" icon={busy ? Loader2 : ArrowRight} disabled={busy} onClick={() => void runStep(step)}>
              {current.task.includes(step.title) ? t("agent.nextStep.continue") : t("agent.nextStep.run")}
            </Button>
          </div>
        )}

        {/* Nothing new while a run is going: only Stop. After it, the box takes adjustments. */}
        {!open && (
          <form className="space-y-2" onSubmit={run}>
            <textarea
              ref={box}
              className="input min-h-20 w-full"
              placeholder={current ? t("agent.followUp") : t("agent.task")}
              maxLength={4000}
              value={task}
              onChange={(e) => setTask(e.target.value)}
            />
            {!task.trim() && (
              <div className="space-y-1.5">
                <p className="text-xs font-medium text-zinc-500 dark:text-zinc-400">{t("agent.suggest.title")}</p>
                <div className="flex flex-wrap gap-1.5">
                  {SUGGESTIONS.map((key) => (
                    <button key={key} type="button" onClick={() => setTask(t(`agent.suggest.${key}`))} className="focus-ring rounded-full border border-zinc-200 bg-white px-3 py-1 text-xs text-zinc-700 transition-colors hover:border-indigo-300 hover:bg-indigo-50 hover:text-indigo-800 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-300 dark:hover:border-indigo-500/50 dark:hover:bg-indigo-500/10 dark:hover:text-indigo-100">
                      {t(`agent.suggest.${key}.label`)}
                    </button>
                  ))}
                </div>
              </div>
            )}
            <Button type="submit" variant="primary" icon={busy ? Loader2 : Bot} disabled={busy || !task.trim()}>
              {t("agent.run")}
            </Button>
            {wallet?.enforced && <p className="text-xs text-zinc-500">{t("agent.estimate", { cost: formatCredits(wallet.estimateUsd, language), balance: formatCredits(wallet.balanceUsd, language) })}</p>}
          </form>
        )}
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}

        <div>
          <p className="mb-1 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("agent.history")}</p>
          {history.length === 0 ? (
            <p className="text-sm text-zinc-500">{t("agent.none")}</p>
          ) : (
            <ul className="space-y-1 text-sm">
              {history.slice(0, 10).map((s) => (
                <li key={s.id}>
                  <button className="focus-ring flex w-full items-center gap-2 rounded px-1 text-left hover:bg-zinc-50 dark:hover:bg-zinc-800/40" onClick={() => setCurrent(s)}>
                    <Badge tone={STATUS_TONE[s.status]}>{t(`status.${s.status}`)}</Badge>
                    <span className="truncate">{s.task}</span>
                    <span className="ml-auto shrink-0 text-xs text-zinc-500">{chargeText(s)}</span>
                  </button>
                </li>
              ))}
            </ul>
          )}
        </div>
      </CardBody>
    </Card>
  );
}
