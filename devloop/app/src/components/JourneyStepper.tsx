import clsx from "clsx";
import { BarChart3, Check, Hammer, Lightbulb, Rocket, TrendingUp, UploadCloud, type LucideIcon } from "lucide-react";
import type { JourneyView } from "../journey";
import { useLanguage } from "../language";
import { JOURNEY, stepHref, type JourneyStep, type Stage } from "../routes";

export const STEP_ICON: Record<JourneyStep, LucideIcon> = { idea: Lightbulb, build: Hammer, publish: UploadCloud, launch: Rocket, metrics: BarChart3, grow: TrendingUp };

/** The game's journey as numbered steps: where you are, what is done, what comes next. */
export function JourneyStepper({ path, stage, journey }: { path: string; stage: Stage; journey: JourneyView | null }) {
  const { t } = useLanguage();
  return (
    <nav aria-label={t("journey.title")} className="overflow-x-auto rounded-xl border border-zinc-200 bg-white shadow-card dark:border-zinc-800 dark:bg-zinc-900">
      <ol className="flex min-w-[44rem]">
        {JOURNEY.map((step, index) => {
          const view = journey?.steps[index];
          const done = view?.state === "done";
          const next = view?.state === "next";
          const active = stage === step;
          return (
            <li key={step} className="relative flex-1">
              {index > 0 && <span aria-hidden className={clsx("absolute left-0 top-[1.625rem] h-0.5 w-[calc(50%-1.375rem)]", journey?.steps[index - 1].state === "done" ? "bg-emerald-400" : "bg-zinc-200 dark:bg-zinc-700")} />}
              {index < JOURNEY.length - 1 && <span aria-hidden className={clsx("absolute right-0 top-[1.625rem] h-0.5 w-[calc(50%-1.375rem)]", done ? "bg-emerald-400" : "bg-zinc-200 dark:bg-zinc-700")} />}
              <a
                href={stepHref(path, step)}
                aria-current={active ? "step" : undefined}
                className={clsx("focus-ring group flex h-full flex-col items-center gap-1.5 rounded-xl px-2 py-3 text-center transition-colors", active ? "bg-indigo-50/70 dark:bg-indigo-500/10" : "hover:bg-zinc-50 dark:hover:bg-zinc-800/50")}
              >
                <span
                  className={clsx(
                    "relative flex h-7 w-7 items-center justify-center rounded-full text-xs font-semibold",
                    active ? "bg-indigo-600 text-white" : done ? "bg-emerald-500 text-white" : next ? "bg-brand-yellow text-zinc-950" : "bg-zinc-100 text-zinc-500 dark:bg-zinc-800 dark:text-zinc-400",
                  )}
                >
                  {done && !active ? <Check className="h-4 w-4" strokeWidth={3} /> : index + 1}
                  {next && !active && <span aria-hidden className="absolute -right-0.5 -top-0.5 h-2.5 w-2.5 animate-pulse rounded-full bg-brand-orange ring-2 ring-white dark:ring-zinc-900" />}
                </span>
                <span className={clsx("text-sm font-medium", active ? "text-indigo-700 dark:text-indigo-200" : "text-zinc-800 dark:text-zinc-200")}>{t(`journey.${step}.title`)}</span>
                {view && <span className="hidden max-w-[9rem] text-[11px] leading-tight text-zinc-500 lg:block dark:text-zinc-400">{t(view.status)}</span>}
              </a>
            </li>
          );
        })}
      </ol>
    </nav>
  );
}
