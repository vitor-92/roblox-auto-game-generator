import clsx from "clsx";
import { ArrowRight, Bot, CheckCircle2, ChevronDown, ChevronUp, ListChecks, Loader2, Square, XCircle } from "lucide-react";
import { type FormEvent, useCallback, useEffect, useRef, useState } from "react";
import { core, type AiAccount, type SessionProgress, type SessionStatus, type WalletSummary } from "../core";
import { clearTask, pendingTask } from "../handoff";
import { isCreatorStep, parseRoadmap, ROADMAP_FILE, type RoadmapItem } from "../roadmap";
import { projectHref } from "../routes";
import { afterRun, began, openSteps, QUEUE_EVENT, readQueue, writeQueue, type Queue, type StopReason } from "../roadmapQueue";
import { askForStep, nextRoadmapStep, rememberAsked, writeDraftRoadmap, type AgentAsk } from "./Roadmap";
import { formatCredits } from "../credits";
import { prefixOf, runLabel } from "../runLabel";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, LinkButton, type Tone } from "../ui";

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
  // The written request stays until a run starts: the card mounts again while the page loads.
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
  // Whether a run in this game ever finished: before that, the roadmap's first step is the first version.
  const ranBefore = useRef(false);
  ranBefore.current = history.some((s) => s.status === "done");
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
  // Runs on the creator's own Claude or ChatGPT plan (Settings): no credits, so no estimate.
  const [account, setAccount] = useState<AiAccount>("credits");
  useEffect(() => {
    core.aiAccount().then(setAccount, () => undefined);
  }, [current?.status]);

  // The server says "waiting for approval" until the approved action ends; once
  // the creator has answered here, it is the approved action that is running.
  const [approvedRunning, setApprovedRunning] = useState(false);

  // Live progress every 2 s while a session is open.
  useEffect(() => {
    if (!current || !OPEN.includes(current.status)) return;
    const timer = setInterval(() => {
      core.sessionProgress(current.id).then(
        (next) => {
          setCurrent(next);
          if (next.status === "waiting_approval") core.pendingApproval().then((p) => setApprovedRunning(p === null), () => undefined);
          else setApprovedRunning(false);
          if (!OPEN.includes(next.status)) {
            loadHistory();
            onFinished();
            void queueAfter(next);
          }
        },
        (reason) => setError(errorText(reason)),
      );
    }, 2000);
    return () => clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [current?.id, current?.status]);

  /** Starts a run with this request (the box's, or the next roadmap step's); its id, or null when it could not start. */
  const start = async (request: string, runKind: typeof kind): Promise<string | null> => {
    setBusy(true);
    setError(null);
    try {
      if (runKind === "first_build") await writeDraftRoadmap(path, t);
      const { id } = await core.startSession(request, runKind);
      clearTask();
      setCurrent(await core.sessionProgress(id));
      // Only the box's own request leaves it; a roadmap step run from the button keeps what was typed.
      if (request === task) {
        setTask("");
        setKind("cycle");
      }
      return id;
    } catch (reason) {
      setError(errorText(reason));
      return null;
    } finally {
      setBusy(false);
    }
  };

  const run = async (event: FormEvent) => {
    event.preventDefault();
    await start(task, kind);
  };

  // The roadmap's next step, always one click away here (no scrolling back up to the roadmap); read again after each run.
  const [step, setStep] = useState<RoadmapItem | null>(null);
  useEffect(() => {
    if (current && OPEN.includes(current.status)) return;
    let alive = true;
    void nextRoadmapStep(path).then((item) => alive && setStep(item));
    return () => {
      alive = false;
    };
  }, [path, current?.id, current?.status, history.length]);
  const [allRuns, setAllRuns] = useState(false);
  // Short names for past runs: the step's title, "first version", or the request's first line.
  const roadmapPrefix = prefixOf(t("roadmap.task", { title: "\u0001", detail: "" }), "\u0001");
  const firstBuildLine = t("ideas.buildTask", { title: "\u0001", pitch: "", coreAction: "", firstMinute: "", loop: "", shop: "" }).split("\n")[0];
  const nameOf = (s: SessionProgress) => {
    const label = runLabel(s.task, roadmapPrefix, firstBuildLine);
    return label.kind === "first" ? t("agent.run.first") : label.text;
  };

  /** `started`: the game already had a roadmap.json (otherwise its first step is the first version). */
  const runStep = async (item: RoadmapItem, started = true): Promise<string | null> => {
    rememberAsked(path, item.id);
    const ask = askForStep(path, item, started, t);
    return start(ask.task, ask.kind);
  };

  // ---- The roadmap's queue (Run all / Run phase): one step after another until done or a reason to stop.
  const [queue, setQueue] = useState<Queue | null>(() => readQueue(path));
  const [queueEnd, setQueueEnd] = useState<StopReason | null>(null);
  const moving = useRef(false);
  const readPlan = async () => parseRoadmap((await core.readProjectFile(path, ROADMAP_FILE).catch(() => null))?.text ?? null);

  /** Starts the queue's next run on `item`, or ends the queue when it cannot start. */
  const queueRun = async (q: Queue, roadmap: NonNullable<Awaited<ReturnType<typeof readPlan>>>, item: RoadmapItem, started = true) => {
    const next = began(q, roadmap);
    writeQueue(path, next);
    const id = await runStep(item, started);
    if (id) writeQueue(path, { ...next, lastRun: id });
    else {
      writeQueue(path, null);
      setQueueEnd("failed");
    }
  };

  /** A run ended: if it was the queue's, start the next step or say why the queue stops. */
  const queueAfter = async (finished: SessionProgress) => {
    const q = readQueue(path);
    if (!q || q.lastRun !== finished.id || moving.current) return;
    moving.current = true;
    try {
      const roadmap = await readPlan();
      const out = roadmap ? afterRun(q, roadmap, finished) : ({ stop: "failed" } as const);
      if ("stop" in out) {
        writeQueue(path, null);
        setQueueEnd(out.stop);
      } else if (roadmap) {
        await queueRun(out.queue, roadmap, out.next);
      }
    } finally {
      moving.current = false;
    }
  };

  useEffect(() => {
    const update = () => {
      const q = readQueue(path);
      setQueue(q);
      if (q) setQueueEnd(null);
      // A new queue from the roadmap's Run all / Run phase: its first step starts here.
      if (q && q.runs === 0 && !moving.current) {
        moving.current = true;
        void (async () => {
          // A new game has only the plan from its idea: it goes into roadmap.json first, and its first step is the first version.
          // A roadmap.json left by a first version that never ran (or failed) does not count as started.
          const file = await core.readProjectFile(path, ROADMAP_FILE).catch(() => null);
          if (!file) await writeDraftRoadmap(path, t);
          const roadmap = await readPlan();
          const started = file !== null && (Boolean(roadmap?.items.some((i) => i.done)) || ranBefore.current);
          const first = roadmap ? openSteps(roadmap, q.scope)[0] : undefined;
          if (roadmap && first) await queueRun(q, roadmap, first, started);
          else {
            writeQueue(path, null);
            setQueueEnd("failed");
          }
        })()
          .finally(() => {
            moving.current = false;
          });
      }
    };
    window.addEventListener(QUEUE_EVENT, update);
    return () => window.removeEventListener(QUEUE_EVENT, update);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  // Back on this screen after the queue's run ended elsewhere: move the queue on.
  useEffect(() => {
    const q = readQueue(path);
    const last = history.find((s) => s.id === q?.lastRun);
    if (q && last && !OPEN.includes(last.status)) void queueAfter(last);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [history]);

  const open = current && OPEN.includes(current.status);
  useEffect(() => onBusy?.(Boolean(open)), [open, onBusy]);
  // What the credits paid, once they are charged; the AI's cost during the beta.
  const chargeText = (s: SessionProgress) => (s.own ? t(s.provider === "codex" ? "codex.badge" : "claude.badge") : s.chargedUsd != null ? t("agent.charged", { cost: formatCredits(s.chargedUsd, language) }) : t("agent.cost", { cost: formatCredits(s.priceUsd, language) }));

  return (
    <Card>
      <CardHeader title={t("agent.title")} description={t("agent.hint")} icon={Bot} />
      <CardBody className="space-y-4">
        {queue && (
          <div className="flex flex-wrap items-center gap-3 rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-sm dark:border-brand-yellow/30 dark:bg-brand-yellow/10">
            <Loader2 className="h-4 w-4 animate-spin text-amber-600 dark:text-brand-yellow" />
            <span className="min-w-0 flex-1 text-amber-900 dark:text-amber-100">
              {t("agent.queue.on", { scope: queue.scope === "all" ? t("agent.queue.all") : t(`roadmap.phase.${queue.scope}`), run: Math.max(1, queue.runs), max: queue.maxRuns })}
            </span>
            <Button size="sm" variant="ghost" onClick={() => writeQueue(path, null)}>
              {t("agent.queue.stop")}
            </Button>
          </div>
        )}
        {!queue && queueEnd && (
          <p className={clsx("rounded-lg px-3 py-2 text-sm", queueEnd === "finished" ? "bg-emerald-50 text-emerald-800 dark:bg-emerald-500/10 dark:text-emerald-200" : "bg-amber-50 text-amber-900 dark:bg-amber-500/10 dark:text-amber-100")}>
            {t(`agent.queue.end.${queueEnd}`)}
          </p>
        )}
        {current && (
          <div className={clsx("rounded-lg border p-4", open ? "border-indigo-200 bg-indigo-50/60 dark:border-indigo-500/30 dark:bg-indigo-500/5" : "border-zinc-200 dark:border-zinc-800")}>
            <div className="flex flex-wrap items-center gap-2 text-sm">
              {open ? <Loader2 className="h-4 w-4 animate-spin text-indigo-500" /> : current.status === "done" ? <CheckCircle2 className="h-4 w-4 text-emerald-500" /> : <XCircle className="h-4 w-4 text-zinc-400" />}
              <span className="font-semibold text-zinc-900 dark:text-zinc-100">{open ? t("agent.working") : t("agent.lastRun")}</span>
              <Badge tone={approvedRunning && current.status === "waiting_approval" ? "blue" : STATUS_TONE[current.status]}>
                {approvedRunning && current.status === "waiting_approval" ? t("status.approvedRunning") : t(`status.${current.status}`)}
              </Badge>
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

        {/* The roadmap's next step (or the same one, when the last run did not finish it): one click to run it. */}
        {!open && step && (() => {
          const last = current ?? history[0];
          const same = Boolean(last && last.task.includes(step.title));
          return (
            <div className="flex flex-wrap items-center gap-4 rounded-xl border border-indigo-200 bg-gradient-to-r from-indigo-50 to-white p-4 dark:border-indigo-500/30 dark:from-indigo-500/10 dark:to-transparent">
              <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-indigo-600 text-white shadow-sm">
                <ListChecks className="h-5 w-5" />
              </span>
              <div className="min-w-0 flex-1">
                <p className="text-[11px] font-semibold uppercase tracking-wider text-indigo-700 dark:text-indigo-300">{same ? t("agent.nextStep.same") : t("agent.nextStep.title")}</p>
                <p className="font-semibold text-zinc-900 dark:text-zinc-50">{step.title}</p>
                {step.detail && <p className="mt-0.5 line-clamp-2 text-sm text-zinc-600 dark:text-zinc-400">{step.detail}</p>}
              </div>
              {isCreatorStep(step) ? (
                // Only the creator can play: the step leads to Test instead of asking the agent.
                <LinkButton variant="primary" icon={ArrowRight} href={projectHref(path, "test")}>
                  {t("roadmap.playIt")}
                </LinkButton>
              ) : (
                <Button variant="primary" icon={busy ? Loader2 : ArrowRight} disabled={busy} onClick={() => void runStep(step)}>
                  {same ? t("agent.nextStep.continue") : t("agent.nextStep.run")}
                </Button>
              )}
            </div>
          );
        })()}

        {/* Nothing new while a run is going: only Stop. After it, the box takes any other request. */}
        {!open && (
          <form className="space-y-2.5" onSubmit={run}>
            <p className="text-sm font-medium text-zinc-800 dark:text-zinc-200">{step ? t("agent.orAsk") : t("agent.askTitle")}</p>
            <textarea
              ref={box}
              className="input min-h-[5.5rem] w-full"
              placeholder={current ? t("agent.followUp") : t("agent.task")}
              maxLength={4000}
              value={task}
              onChange={(e) => setTask(e.target.value)}
            />
            {!task.trim() && (
              <div className="flex flex-wrap items-center gap-1.5">
                <span className="mr-1 text-xs text-zinc-500 dark:text-zinc-400">{t("agent.suggest.title")}</span>
                {SUGGESTIONS.map((key) => (
                  <button key={key} type="button" onClick={() => setTask(t(`agent.suggest.${key}`))} className="focus-ring rounded-full border border-zinc-200 bg-white px-2.5 py-0.5 text-xs text-zinc-700 transition-colors hover:border-indigo-300 hover:bg-indigo-50 hover:text-indigo-800 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-300 dark:hover:border-indigo-500/50 dark:hover:bg-indigo-500/10 dark:hover:text-indigo-100">
                    {t(`agent.suggest.${key}.label`)}
                  </button>
                ))}
              </div>
            )}
            <div className="flex flex-wrap items-center justify-between gap-3 pt-1">
              <p className="text-xs text-zinc-500">{account !== "credits" ? t(account === "codex" ? "codex.badge" : "claude.badge") : wallet?.enforced ? t("agent.estimate", { cost: formatCredits(wallet.estimateUsd, language), balance: formatCredits(wallet.balanceUsd, language) }) : ""}</p>
              <Button type="submit" variant={step ? "secondary" : "primary"} icon={busy ? Loader2 : Bot} disabled={busy || !task.trim()}>
                {t("agent.run")}
              </Button>
            </div>
          </form>
        )}
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}

        <div className="border-t border-zinc-100 pt-4 dark:border-zinc-800">
          <div className="mb-2 flex items-center justify-between">
            <p className="text-xs font-semibold uppercase tracking-wider text-zinc-500">{t("agent.history")}</p>
            {history.length > 5 && (
              <button type="button" className="focus-ring rounded text-xs font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-300" onClick={() => setAllRuns((v) => !v)}>
                {allRuns ? t("agent.showLess") : t("agent.runsAll", { n: history.length })}
              </button>
            )}
          </div>
          {history.length === 0 ? (
            <p className="text-sm text-zinc-500">{t("agent.none")}</p>
          ) : (
            <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
              {history.slice(0, allRuns ? 30 : 5).map((s) => (
                <li key={s.id}>
                  <button
                    className={clsx(
                      "focus-ring flex w-full items-center gap-3 rounded-lg px-2 py-2 text-left text-sm transition-colors hover:bg-zinc-50 dark:hover:bg-zinc-800/40",
                      current?.id === s.id && "bg-zinc-50 dark:bg-zinc-800/40",
                    )}
                    onClick={() => setCurrent(s)}
                    title={s.task}
                  >
                    <Badge tone={STATUS_TONE[s.status]}>{t(`status.${s.status}`)}</Badge>
                    <span className="min-w-0 flex-1 truncate text-zinc-800 dark:text-zinc-200">{nameOf(s)}</span>
                    <span className="hidden shrink-0 text-xs text-zinc-500 sm:inline">{new Date(s.createdAt).toLocaleString(language, { dateStyle: "short", timeStyle: "short" })}</span>
                    <span className="w-28 shrink-0 text-right text-xs tabular-nums text-zinc-500">{chargeText(s)}</span>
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
