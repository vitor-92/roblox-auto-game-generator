import { ArrowRight, BarChart3, Check, ChevronDown, FlaskConical, FolderLock, Gauge, Hammer, KeyRound, Lightbulb, MousePointerClick, Rocket, TrendingUp, UploadCloud, type LucideIcon } from "lucide-react";
import { useState, type FormEvent } from "react";
import { api } from "../api";
import type { Language, MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { currentSource } from "../source";
import { StepNumber } from "../ui";

// Screens of the app in its demonstration mode (app/demo), one set per language.
const SHOTS = import.meta.glob("../assets/shots/*.webp", { eager: true, query: "?url", import: "default" }) as Record<string, string>;

export type Shot = "overview" | "build" | "test" | "launch" | "metrics" | "ideas" | "grow";

/** The screen in the visitor's language, English when there is none. */
export function shotUrl(name: Shot, language: Language): string | undefined {
  return SHOTS[`../assets/shots/${name}-${language}.webp`] ?? SHOTS[`../assets/shots/${name}-en.webp`];
}

/** The journey, as the app shows it (app/src/routes.ts JOURNEY and its icons). */
export const STEPS: { key: "idea" | "build" | "test" | "publish" | "launch" | "measure" | "grow"; icon: LucideIcon }[] = [
  { key: "idea", icon: Lightbulb },
  { key: "build", icon: Hammer },
  { key: "test", icon: FlaskConical },
  { key: "publish", icon: UploadCloud },
  { key: "launch", icon: Rocket },
  { key: "measure", icon: BarChart3 },
  { key: "grow", icon: TrendingUp },
];

/** Each part of the product, with the app screen that shows it. */
export const FEATURES: { key: "build" | "test" | "launch" | "measure" | "grow" | "ideas"; shot: Shot; step: number; icon: LucideIcon }[] = [
  { key: "build", shot: "build", step: 2, icon: Hammer },
  { key: "test", shot: "test", step: 3, icon: FlaskConical },
  { key: "launch", shot: "launch", step: 5, icon: Rocket },
  { key: "measure", shot: "metrics", step: 6, icon: BarChart3 },
  { key: "grow", shot: "grow", step: 7, icon: TrendingUp },
  { key: "ideas", shot: "ideas", step: 1, icon: Lightbulb },
];

const TRUST: { key: "files" | "key" | "approve" | "cost"; icon: LucideIcon }[] = [
  { key: "files", icon: FolderLock },
  { key: "key", icon: KeyRound },
  { key: "approve", icon: MousePointerClick },
  { key: "cost", icon: Gauge },
];

export const FAQ = 5;

/** The landing page (U4): what PilotBlox does, step by step, with the app's own screens. */
export function Home() {
  const { t, language } = useLanguage();
  return (
    <>
      <section className="relative overflow-hidden bg-gradient-to-br from-indigo-950 via-indigo-900 to-indigo-700 text-white">
        <TrendingUp aria-hidden className="pointer-events-none absolute -right-10 -top-10 h-72 w-72 text-white/[0.05]" strokeWidth={1.25} />
        <div className="relative mx-auto max-w-6xl px-4 pb-0 pt-14 sm:px-6 sm:pt-20">
          <div className="max-w-3xl space-y-6">
            <span className="inline-flex rounded-full bg-brand-yellow/15 px-3 py-1 text-xs font-semibold uppercase tracking-wider text-brand-yellow ring-1 ring-inset ring-brand-yellow/40">{t("hero.badge")}</span>
            <h1 className="text-4xl font-semibold tracking-tight sm:text-5xl">{t("hero.title")}</h1>
            <p className="max-w-2xl text-lg leading-relaxed text-indigo-100">{t("hero.subtitle")}</p>
            <div className="flex flex-wrap gap-3">
              <a href="#waitlist" className="btn-yellow">
                {t("hero.cta")}
                <ArrowRight className="h-4 w-4" />
              </a>
              <a href="#/pricing" className="btn-on-dark">
                {t("hero.pricing")}
              </a>
            </div>
            <ul className="flex flex-wrap gap-x-6 gap-y-2 text-sm text-indigo-100">
              {([1, 2, 3] as const).map((n) => (
                <li key={n} className="flex items-center gap-2">
                  <Check className="h-4 w-4 text-brand-yellow" strokeWidth={3} />
                  {t(`land.hero.point${n}`)}
                </li>
              ))}
            </ul>
          </div>
          <Screen name="overview" language={language} className="mt-12 translate-y-6 sm:mt-16" priority />
        </div>
      </section>

      <section className="mx-auto max-w-6xl px-4 pb-16 pt-20 sm:px-6 sm:pt-24">
        <SectionTitle eyebrow={t("land.journey.eyebrow")} title={t("land.journey.title")} body={t("land.journey.body")} />
        <ol className="mt-10 grid gap-3 sm:grid-cols-2 lg:grid-cols-7">
          {STEPS.map(({ key, icon: Icon }, index) => (
            <li key={key} className="card flex gap-3 p-4 lg:flex-col">
              <div className="flex items-center gap-2">
                <StepNumber n={index + 1} />
                <Icon className="h-4 w-4 text-indigo-500 dark:text-indigo-300" />
              </div>
              <div>
                <p className="font-semibold text-zinc-900 dark:text-zinc-50">{t(`land.step.${key}.title` as MessageKey)}</p>
                <p className="mt-0.5 text-sm text-zinc-500 dark:text-zinc-400">{t(`land.step.${key}.body` as MessageKey)}</p>
              </div>
            </li>
          ))}
        </ol>
      </section>

      <div className="space-y-20 pb-20 sm:space-y-28">
        {FEATURES.map(({ key, shot, step, icon: Icon }, index) => (
          <section key={key} className="mx-auto grid max-w-6xl items-center gap-8 px-4 sm:px-6 lg:grid-cols-[2fr_3fr] lg:gap-12">
            <div className={index % 2 ? "lg:order-2" : undefined}>
              <p className="flex items-center gap-2 text-xs font-semibold uppercase tracking-wider text-indigo-600 dark:text-indigo-300">
                <Icon className="h-4 w-4" />
                {t("journey.step", { n: step, title: t(`land.step.${STEPS[step - 1].key}.title` as MessageKey) })}
              </p>
              <h2 className="mt-2 text-2xl font-semibold tracking-tight text-zinc-900 sm:text-3xl dark:text-zinc-50">{t(`land.f.${key}.title` as MessageKey)}</h2>
              <p className="mt-3 leading-relaxed text-zinc-600 dark:text-zinc-400">{t(`land.f.${key}.body` as MessageKey)}</p>
              <ul className="mt-5 space-y-2">
                {[1, 2, 3].map((n) => (
                  <li key={n} className="flex gap-2.5 text-sm text-zinc-700 dark:text-zinc-300">
                    <span className="mt-0.5 flex h-4 w-4 shrink-0 items-center justify-center rounded-full bg-emerald-500 text-white">
                      <Check className="h-2.5 w-2.5" strokeWidth={4} />
                    </span>
                    {t(`land.f.${key}.${n}` as MessageKey)}
                  </li>
                ))}
              </ul>
            </div>
            <Screen name={shot} language={language} className={index % 2 ? "lg:order-1" : undefined} />
          </section>
        ))}
      </div>

      <section className="border-y border-zinc-200 bg-white py-16 sm:py-20 dark:border-zinc-800 dark:bg-zinc-900/40">
        <div className="mx-auto max-w-6xl px-4 sm:px-6">
          <SectionTitle eyebrow={t("land.trust.eyebrow")} title={t("land.trust.title")} />
          <div className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {TRUST.map(({ key, icon: Icon }) => (
              <div key={key} className="card p-5">
                <div className="w-fit rounded-lg bg-indigo-50 p-2 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-200">
                  <Icon className="h-5 w-5" />
                </div>
                <h3 className="mt-4 font-semibold text-zinc-900 dark:text-zinc-50">{t(`land.trust.${key}.title` as MessageKey)}</h3>
                <p className="mt-1 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">{t(`land.trust.${key}.body` as MessageKey)}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      <section className="mx-auto grid max-w-6xl gap-12 px-4 py-16 sm:px-6 sm:py-20 lg:grid-cols-[2fr_3fr]">
        <div className="space-y-4">
          <h2 className="text-2xl font-semibold tracking-tight text-zinc-900 sm:text-3xl dark:text-zinc-50">{t("land.pricing.title")}</h2>
          <p className="leading-relaxed text-zinc-600 dark:text-zinc-400">{t("land.pricing.body")}</p>
          <a href="#/pricing" className="btn-primary">
            {t("land.pricing.cta")}
            <ArrowRight className="h-4 w-4" />
          </a>
        </div>
        <div>
          <h2 className="mb-4 text-lg font-semibold text-zinc-900 dark:text-zinc-50">{t("land.faq.title")}</h2>
          <div className="card divide-y divide-zinc-100 dark:divide-zinc-800">
            {Array.from({ length: FAQ }, (_, i) => i + 1).map((n) => (
              <details key={n} className="group px-5 py-4">
                <summary className="flex cursor-pointer list-none items-center justify-between gap-4 font-medium text-zinc-900 dark:text-zinc-100">
                  {t(`land.faq.${n}.q` as MessageKey)}
                  <ChevronDown className="h-4 w-4 shrink-0 text-zinc-400 transition-transform group-open:rotate-180" />
                </summary>
                <p className="mt-2 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">{t(`land.faq.${n}.a` as MessageKey)}</p>
              </details>
            ))}
          </div>
        </div>
      </section>

      <Waitlist />
    </>
  );
}

function SectionTitle({ eyebrow, title, body }: { eyebrow: string; title: string; body?: string }) {
  return (
    <div className="max-w-3xl">
      <p className="text-xs font-semibold uppercase tracking-wider text-indigo-600 dark:text-indigo-300">{eyebrow}</p>
      <h2 className="mt-2 text-2xl font-semibold tracking-tight text-zinc-900 sm:text-3xl dark:text-zinc-50">{title}</h2>
      {body && <p className="mt-3 leading-relaxed text-zinc-600 dark:text-zinc-400">{body}</p>}
    </div>
  );
}

/** An app screen in a window frame, captioned as demonstration data. */
function Screen({ name, language, className, priority }: { name: Shot; language: Language; className?: string; priority?: boolean }) {
  const { t } = useLanguage();
  const url = shotUrl(name, language);
  return (
    <figure className={className}>
      <div className="overflow-hidden rounded-xl bg-white shadow-2xl shadow-indigo-950/20 ring-1 ring-zinc-900/10 dark:bg-zinc-900 dark:ring-white/10">
        <div className="flex items-center gap-1.5 border-b border-zinc-200 bg-zinc-100 px-3 py-2 dark:border-zinc-800 dark:bg-zinc-800">
          <span className="h-2.5 w-2.5 rounded-full bg-zinc-300 dark:bg-zinc-600" />
          <span className="h-2.5 w-2.5 rounded-full bg-zinc-300 dark:bg-zinc-600" />
          <span className="h-2.5 w-2.5 rounded-full bg-zinc-300 dark:bg-zinc-600" />
        </div>
        {url && <img src={url} alt={t("land.shot.demo")} width={1360} height={860} loading={priority ? "eager" : "lazy"} className="block h-auto w-full" />}
      </div>
      {!priority && <figcaption className="mt-2 text-xs text-zinc-500 dark:text-zinc-400">{t("land.shot.demo")}</figcaption>}
    </figure>
  );
}

function Waitlist() {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [email, setEmail] = useState("");
  const [state, setState] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);

  const join = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setState(null);
    try {
      await api.waitlist(email, language, currentSource());
      setState({ ok: true, text: t("waitlist.done") });
      setEmail("");
    } catch (reason) {
      setState({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <section id="waitlist" className="scroll-mt-20 px-4 pb-20 sm:px-6">
      <div className="relative mx-auto max-w-6xl overflow-hidden rounded-2xl bg-gradient-to-br from-indigo-900 via-indigo-800 to-indigo-600 p-8 text-white shadow-card sm:p-12">
        <Rocket aria-hidden className="pointer-events-none absolute -right-6 -top-6 h-44 w-44 text-white/[0.07]" strokeWidth={1.25} />
        <div className="relative max-w-2xl space-y-4">
          <p className="text-xs font-semibold uppercase tracking-wider text-brand-yellow">{t("hero.badge")}</p>
          <h2 className="text-2xl font-semibold tracking-tight sm:text-3xl">{t("waitlist.title")}</h2>
          <p className="leading-relaxed text-indigo-100">{t("waitlist.body")}</p>
          <form className="flex max-w-lg flex-col gap-2 pt-2 sm:flex-row" onSubmit={join}>
            <input className="input h-11 flex-1 dark:border-transparent dark:bg-white dark:text-zinc-900" type="email" required placeholder={t("waitlist.email")} value={email} onChange={(e) => setEmail(e.target.value)} aria-label={t("signin.email")} />
            <button type="submit" disabled={busy} className="btn-yellow">
              {t("waitlist.submit")}
            </button>
          </form>
          {state && <p className={state.ok ? "font-medium text-brand-yellow" : "text-rose-200"}>{state.text}</p>}
        </div>
      </div>
    </section>
  );
}
