import clsx from "clsx";
import { Check, Loader2 } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { core, type IdeaJob, type ScoredIdea } from "../core";
import type { MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { Card, CardBody } from "../ui";

const POLL_MS = 800;
const SECTIONS = ["coreAction", "firstMinute", "loop", "comeBack", "social", "monetization", "risks"] as const;
const STAGES = ["concept", "scoring", "second_opinion"] as const;

/**
 * An idea being written on the server, shown as it grows: the stages (concept,
 * blind score, second opinion when it is close to the cut), the time so far,
 * and each field of the concept as soon as the model writes it.
 */
export function LiveIdea({ jobId, onDone, onFail }: { jobId: string; onDone: (idea: ScoredIdea) => void; onFail: (text: string, plan?: boolean) => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [job, setJob] = useState<IdeaJob | null>(null);
  const [shown, setShown] = useState<IdeaJob["partial"]>({});
  const finished = useRef(false);

  useEffect(() => {
    finished.current = false;
    let failures = 0;
    const look = () =>
      core.ideaJob(jobId).then(
        (next) => {
          failures = 0;
          setJob(next);
          // Keep the concept on screen while it is scored (the server stops sending it then).
          if (Object.keys(next.partial).length > 0) setShown(next.partial);
          if (finished.current) return;
          if (next.stage === "done" && next.idea) {
            finished.current = true;
            onDone(next.idea);
          } else if (next.stage === "failed") {
            finished.current = true;
            const code = next.error?.code;
            onFail(code ? errorText(Object.assign(new Error(next.error?.message ?? ""), { code })) : t("ideas.live.failed"), code === "idea_limit" || code === "no_credits");
          }
        },
        (reason) => {
          // The server no longer knows the job (it restarted while writing): nothing to wait for.
          if ((reason as { code?: string })?.code === "not_found" && !finished.current) {
            finished.current = true;
            onFail(t("ideas.live.lost"));
            return;
          }
          // A few misses in a row (the connection dropped) end the wait.
          failures += 1;
          if (failures >= 5 && !finished.current) {
            finished.current = true;
            onFail(errorText(reason));
          }
        },
      );
    void look();
    const timer = setInterval(() => {
      if (!finished.current) void look();
    }, POLL_MS);
    return () => clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [jobId]);

  const stage = job?.stage ?? "concept";
  const at = STAGES.indexOf(stage as (typeof STAGES)[number]);
  // The second opinion only happens near the cut: listed once it starts.
  const steps = STAGES.filter((s) => s !== "second_opinion" || stage === "second_opinion");
  const present = SECTIONS.filter((s) => shown[s] !== undefined);
  const writing = present[present.length - 1];

  return (
    <Card>
      <CardBody className="space-y-5">
        <div className="flex flex-wrap items-center gap-x-5 gap-y-2">
          {steps.map((step, i) => {
            const index = STAGES.indexOf(step);
            const done = at > index;
            const now = at === index;
            return (
              <span key={step} className={clsx("flex items-center gap-2 text-sm", now ? "font-medium text-zinc-900 dark:text-zinc-50" : done ? "text-emerald-600 dark:text-emerald-400" : "text-zinc-400")}>
                <span className={clsx("flex h-5 w-5 items-center justify-center rounded-full text-[11px] font-semibold", done ? "bg-emerald-500 text-white" : now ? "bg-indigo-600 text-white" : "bg-zinc-200 text-zinc-500 dark:bg-zinc-800")}>
                  {done ? <Check className="h-3 w-3" strokeWidth={3.5} /> : now ? <Loader2 className="h-3 w-3 animate-spin" /> : i + 1}
                </span>
                {t(`ideas.live.${step}` as MessageKey)}
              </span>
            );
          })}
          <span className="ml-auto text-xs tabular-nums text-zinc-500">{t("ideas.live.seconds", { seconds: job?.seconds ?? 0 })}</span>
        </div>

        {shown.title === undefined ? (
          <p className="flex items-center gap-2 text-sm text-zinc-500">
            <Loader2 className="h-4 w-4 animate-spin" />
            {t("ideas.live.waiting")}
          </p>
        ) : (
          <div className="space-y-4">
            <div>
              <p className="text-lg font-semibold text-zinc-900 dark:text-zinc-50">
                {shown.title}
                {shown.pitch === undefined && <Caret />}
              </p>
              {shown.pitch !== undefined && (
                <p className="text-sm text-zinc-600 dark:text-zinc-400">
                  {shown.pitch}
                  {writing === undefined && shown.changes === undefined && stage === "concept" && <Caret />}
                </p>
              )}
            </div>
            {shown.changes !== undefined && <p className="rounded-xl bg-zinc-50 px-4 py-3 text-sm text-zinc-700 dark:bg-zinc-800/50 dark:text-zinc-300">{shown.changes}</p>}
            <dl className="grid gap-4 sm:grid-cols-2">
              {SECTIONS.filter((s) => shown[s] !== undefined).map((section) => (
                <div key={section}>
                  <dt className="text-xs font-medium uppercase tracking-wide text-zinc-500">{t(`ideas.section.${section}`)}</dt>
                  <dd className="mt-1 text-sm text-zinc-800 dark:text-zinc-200">
                    {shown[section]}
                    {section === writing && stage === "concept" && <Caret />}
                  </dd>
                </div>
              ))}
            </dl>
          </div>
        )}
        {stage !== "concept" && <p className="text-sm text-zinc-500">{t(stage === "second_opinion" ? "ideas.live.secondHint" : "ideas.live.scoringHint")}</p>}
      </CardBody>
    </Card>
  );
}

function Caret() {
  return <span className="ml-0.5 inline-block h-4 w-1.5 translate-y-0.5 animate-pulse rounded-sm bg-indigo-500" aria-hidden />;
}
