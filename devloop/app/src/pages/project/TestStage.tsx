import clsx from "clsx";
import { Bot, Check, CheckCircle2, CircleSlash, Play, RotateCcw, XCircle } from "lucide-react";
import { useEffect, useState, type ReactNode } from "react";
import { core, type StepReport } from "../../core";
import { isMessageKey, type MessageKey } from "../../i18n";
import { useErrorText, useLanguage } from "../../language";
import { PLAY_ITEMS, readPlaytest, savePlaytest, type PlayItem, type Playtest } from "../../notebook";
import { projectHref } from "../../routes";
import { Term } from "../../components/Term";
import { Badge, Button, Card, CardBody, LinkButton, Progress, type Tone } from "../../ui";
import { askAgentToFix, StudioPlay } from "./StudioPlay";

/** A check's one-line result in the creator's language; the core's English line for codes this app does not know. */
export function summaryText(step: Pick<StepReport, "summary" | "code" | "params">, t: (key: MessageKey, vars?: Record<string, string | number>) => string): string {
  const key = `check.summary.${step.code ?? ""}`;
  return step.code && isMessageKey(key) ? t(key, step.params) : step.summary;
}

const OUTCOME_TONE: Record<StepReport["outcome"], Tone> = { passed: "green", failed: "red", skipped: "neutral" };
const OUTCOME_ICON = { passed: CheckCircle2, failed: XCircle, skipped: CircleSlash };

/** One numbered part of the step, with its own state. */
function Part({ n, done, title, hint, action, children }: { n: number; done: boolean; title: ReactNode; hint: string; action?: ReactNode; children?: ReactNode }) {
  return (
    <Card>
      <div className="flex flex-wrap items-center gap-4 px-5 py-4">
        <span className={clsx("flex h-8 w-8 shrink-0 items-center justify-center rounded-full text-sm font-semibold", done ? "bg-emerald-500 text-white" : "bg-indigo-50 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-300")}>
          {done ? <Check className="h-4 w-4" strokeWidth={3} /> : n}
        </span>
        <div className="min-w-0 flex-1">
          <h3 className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">{title}</h3>
          <p className="mt-0.5 text-sm text-zinc-500 dark:text-zinc-400">{hint}</p>
        </div>
        {action}
      </div>
      {children}
    </Card>
  );
}

/** Step 3: the automatic checks, then the creator plays the game before it goes to Roblox. */
export function TestStage({ path, onChanged }: { path: string; onChanged: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [playtest, setPlaytest] = useState<Playtest>(() => readPlaytest(path));
  const [steps, setSteps] = useState<StepReport[] | null>(null);
  const [running, setRunning] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Tests approved automatically: the checks run when the step opens, and a short play test follows when they pass.
  const [auto, setAuto] = useState(false);
  const [smoke, setSmoke] = useState(0);
  useEffect(() => {
    core.autoTests().then(setAuto, () => setAuto(false));
  }, []);

  useEffect(() => {
    setPlaytest(readPlaytest(path));
    setSteps(null);
    setError(null);
  }, [path]);

  const keep = (next: Playtest) => {
    savePlaytest(path, next);
    setPlaytest(next);
    onChanged();
  };

  const run = async (thenPlay = false) => {
    setRunning(true);
    setError(null);
    try {
      const report = await core.runChecks(path);
      setSteps(report);
      const failed = report.some((step) => step.outcome === "failed");
      keep({ ...playtest, checks: failed ? "failed" : "passed" });
      if (thenPlay && !failed) setSmoke((n) => n + 1);
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setRunning(false);
    }
  };

  // The failed checks, written as a request the agent can act on.
  const fixRequest = (report: StepReport[]) =>
    t("test.fixTask", {
      problems: report
        .filter((step) => step.outcome === "failed")
        .map((step) => [`${t(`check.${step.kind}`)}: ${summaryText(step, t)}`, ...step.diagnostics.slice(0, 15).map((d) => `  ${d.file ? `${d.file}${d.line ? `:${d.line}` : ""} ` : ""}${d.message}`)].join("\n"))
        .join("\n"),
    });

  // With tests approved automatically, everything that can run on its own runs when the step opens.
  useEffect(() => {
    if (auto) void run(true);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auto, path]);

  const switchAuto = async (on: boolean) => {
    try {
      setAuto(await core.setAutoTests(on));
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const toggle = (item: PlayItem) => keep({ ...playtest, played: playtest.played.includes(item) ? playtest.played.filter((other) => other !== item) : [...playtest.played, item] });
  const played = PLAY_ITEMS.filter((item) => playtest.played.includes(item)).length;

  return (
    <div className="space-y-6">
      <Card>
        <label className="flex cursor-pointer items-start gap-3 px-5 py-4">
          <input type="checkbox" className="mt-1" checked={auto} onChange={(e) => void switchAuto(e.target.checked)} />
          <span className="min-w-0">
            <span className="flex items-center gap-2 text-sm font-semibold text-zinc-900 dark:text-zinc-100">
              <Bot className="h-4 w-4 text-indigo-500" />
              {t("test.auto.title")}
            </span>
            <span className="mt-0.5 block text-sm text-zinc-500 dark:text-zinc-400">{t("test.auto.hint")}</span>
          </span>
        </label>
      </Card>
      <Part
        n={1}
        done={playtest.checks === "passed"}
        title={<Term id="checks">{t("project.checks")}</Term>}
        hint={t("project.checksHint")}
        action={
          <div className="flex items-center gap-3">
            {playtest.checks && !running && <Badge tone={playtest.checks === "passed" ? "green" : "red"}>{t(`test.checks.${playtest.checks}`)}</Badge>}
            <Button variant="primary" icon={Play} onClick={() => void run(auto)} disabled={running}>
              {running ? t("project.running") : t("project.runChecks")}
            </Button>
          </div>
        }
      >
        {(steps || error) && (
          <CardBody className="space-y-3 border-t border-zinc-100 dark:border-zinc-800">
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
            {playtest.checks === "failed" && steps && (
              <div className="flex flex-wrap gap-2">
                <Button size="sm" variant="primary" icon={Bot} onClick={() => void askAgentToFix(path, fixRequest(steps))}>
                  {t("test.askFix")}
                </Button>
                <LinkButton href={projectHref(path, "build")} size="sm" variant="ghost">
                  {t("test.fix")}
                </LinkButton>
              </div>
            )}
          </CardBody>
        )}
      </Part>

      <Part n={2} done={played > 0} title={t("play.title")} hint={t("play.hint")}>
        <CardBody className="border-t border-zinc-100 dark:border-zinc-800">
          <StudioPlay path={path} onConnected={onChanged} auto={auto} smoke={smoke} />
        </CardBody>
      </Part>

      <Part
        n={3}
        done={played === PLAY_ITEMS.length}
        title={t("test.play.title")}
        hint={t("test.play.hint")}
        action={
          played > 0 && (
            <Button variant="ghost" size="sm" icon={RotateCcw} onClick={() => keep({ ...playtest, played: [] })}>
              {t("test.play.reset")}
            </Button>
          )
        }
      >
        <CardBody className="space-y-4 border-t border-zinc-100 dark:border-zinc-800">
          <ul className="space-y-1">
            {PLAY_ITEMS.map((item) => {
              const on = playtest.played.includes(item);
              return (
                <li key={item}>
                  <label className="flex cursor-pointer items-start gap-3 rounded-lg px-2 py-2 transition-colors hover:bg-zinc-50 dark:hover:bg-zinc-800/40">
                    <input type="checkbox" className="mt-0.5 h-4 w-4 shrink-0 accent-emerald-600" checked={on} onChange={() => toggle(item)} />
                    <span>
                      <span className={clsx("block text-sm font-medium", on ? "text-zinc-500 line-through dark:text-zinc-500" : "text-zinc-900 dark:text-zinc-100")}>{t(`test.item.${item}`)}</span>
                      <span className="block text-sm text-zinc-500 dark:text-zinc-400">{t(`test.item.${item}.hint`)}</span>
                    </span>
                  </label>
                </li>
              );
            })}
          </ul>
          <div className="flex items-center gap-3">
            <div className="flex-1">
              <Progress value={played / PLAY_ITEMS.length} tone="green" />
            </div>
            <span className="text-sm tabular-nums text-zinc-500 dark:text-zinc-400">{t("overview.progress", { done: played, total: PLAY_ITEMS.length })}</span>
          </div>
        </CardBody>
      </Part>
    </div>
  );
}
