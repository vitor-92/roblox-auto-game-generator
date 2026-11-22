import clsx from "clsx";
import { Bot, CheckCircle2, Loader2, Square, XCircle } from "lucide-react";
import { type FormEvent, useCallback, useEffect, useRef, useState } from "react";
import { core, type SessionProgress, type SessionStatus, type WalletSummary } from "../core";
import { clearTask, pendingTask } from "../handoff";
import type { AgentAsk } from "./Roadmap";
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

  const run = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const { id } = await core.startSession(task, kind);
      setCurrent(await core.sessionProgress(id));
      setTask("");
      setKind("cycle");
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const open = current && OPEN.includes(current.status);
  useEffect(() => onBusy?.(Boolean(open)), [open, onBusy]);
  // What the credits paid, once they are charged; the AI's cost during the beta.
  const chargeText = (s: SessionProgress) => (s.chargedUsd != null ? t("agent.charged", { cost: formatCredits(s.chargedUsd, language) }) : t("agent.cost", { cost: formatCredits(s.priceUsd, language) }));

  return (
    <Card>
      <CardHeader title={t("agent.title")} description={t("agent.hint")} icon={Bot} />
      <CardBody className="space-y-4">
        <form className="space-y-2" onSubmit={run}>
          <textarea
            ref={box}
            className="input min-h-20 w-full"
            placeholder={t("agent.task")}
            maxLength={4000}
            value={task}
            onChange={(e) => setTask(e.target.value)}
            disabled={Boolean(open)}
          />
          {!task.trim() && !open && (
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
          <Button type="submit" variant="primary" icon={Bot} disabled={busy || Boolean(open) || !task.trim()}>
            {t("agent.run")}
          </Button>
          {wallet?.enforced && <p className="text-xs text-zinc-500">{t("agent.estimate", { cost: formatCredits(wallet.estimateUsd, language), balance: formatCredits(wallet.balanceUsd, language) })}</p>}
        </form>
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}

        {current && (
          <div className="rounded-lg border border-zinc-100 p-3 dark:border-zinc-800">
            <div className="flex flex-wrap items-center gap-2 text-sm">
              {open ? <Loader2 className="h-4 w-4 animate-spin text-indigo-500" /> : current.status === "done" ? <CheckCircle2 className="h-4 w-4 text-emerald-500" /> : <XCircle className="h-4 w-4 text-zinc-400" />}
              <span className="font-medium text-zinc-900 dark:text-zinc-100">{current.task}</span>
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
            {current.steps.length > 0 && (
              <ul className="mt-2 space-y-0.5 font-mono text-xs">
                {current.steps.map((step, i) => (
                  <li key={i} className={clsx(step.ok ? "text-zinc-600 dark:text-zinc-400" : "text-red-600 dark:text-red-400")}>
                    {step.ok ? "✓" : "✗"} {step.tool}
                    {step.path ? ` ${step.path}` : ""}
                    {step.code ? ` (${step.code})` : ""}
                  </li>
                ))}
              </ul>
            )}
            {current.stopCode && <p className="mt-2 text-sm text-amber-700 dark:text-amber-300">{t(`stop.${current.stopCode}`)}</p>}
            {current.finalText && <p className="mt-2 whitespace-pre-wrap text-sm text-zinc-700 dark:text-zinc-300">{current.finalText}</p>}
          </div>
        )}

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
