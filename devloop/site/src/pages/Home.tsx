import { BarChart3, Bot, Lightbulb, ShieldCheck, type LucideIcon } from "lucide-react";
import { useState, type FormEvent } from "react";
import logo from "../assets/logo.png";
import logoOnDark from "../assets/logo-on-dark.png";
import { api } from "../api";
import type { MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";

const FEATURES: { icon: LucideIcon; key: "agent" | "metrics" | "approve" | "ideas" }[] = [
  { icon: Bot, key: "agent" },
  { icon: BarChart3, key: "metrics" },
  { icon: ShieldCheck, key: "approve" },
  { icon: Lightbulb, key: "ideas" },
];

export function Home() {
  const { t } = useLanguage();
  return (
    <>
      <section className="mx-auto grid max-w-6xl items-center gap-10 px-4 py-16 sm:px-6 lg:grid-cols-[1.3fr_1fr] lg:py-24">
        <div className="space-y-6">
          <span className="inline-flex rounded-full bg-brand-yellow/20 px-3 py-1 text-xs font-semibold text-amber-800 ring-1 ring-brand-yellow/60 dark:text-brand-yellow">{t("hero.badge")}</span>
          <h1 className="text-4xl font-bold tracking-tight text-zinc-900 sm:text-5xl dark:text-zinc-50">{t("hero.title")}</h1>
          <p className="text-lg text-zinc-600 dark:text-zinc-400">{t("hero.subtitle")}</p>
          <div className="flex flex-wrap gap-3">
            <a href="#waitlist" className="btn-primary px-5 py-3 text-base">
              {t("hero.cta")}
            </a>
            <a href="#/pricing" className="btn-secondary px-5 py-3 text-base">
              {t("hero.pricing")}
            </a>
          </div>
        </div>
        <img src={logo} alt="PilotBlox" className="mx-auto w-56 sm:w-72 dark:hidden" />
        <img src={logoOnDark} alt="PilotBlox" className="mx-auto hidden w-56 sm:w-72 dark:block" />
      </section>

      <section className="border-y border-zinc-200 bg-white py-16 dark:border-zinc-800 dark:bg-zinc-900/40">
        <div className="mx-auto max-w-6xl px-4 sm:px-6">
          <h2 className="mb-10 text-2xl font-bold text-zinc-900 dark:text-zinc-50">{t("features.title")}</h2>
          <div className="grid gap-6 sm:grid-cols-2">
            {FEATURES.map(({ icon: Icon, key }) => (
              <div key={key} className="card p-6">
                <Icon className="mb-3 h-6 w-6 text-indigo-600 dark:text-indigo-300" />
                <h3 className="mb-2 font-semibold text-zinc-900 dark:text-zinc-50">{t(`features.${key}.title` as MessageKey)}</h3>
                <p className="text-zinc-600 dark:text-zinc-400">{t(`features.${key}.body` as MessageKey)}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      <section className="mx-auto max-w-6xl px-4 py-16 sm:px-6">
        <h2 className="mb-8 text-2xl font-bold text-zinc-900 dark:text-zinc-50">{t("how.title")}</h2>
        <ol className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">
          {([1, 2, 3, 4] as const).map((n) => (
            <li key={n} className="space-y-2">
              <span className="flex h-9 w-9 items-center justify-center rounded-full bg-brand-orange font-bold text-white">{n}</span>
              <p className="text-zinc-700 dark:text-zinc-300">{t(`how.${n}`)}</p>
            </li>
          ))}
        </ol>
      </section>

      <Waitlist />
    </>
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
      await api.waitlist(email, language);
      setState({ ok: true, text: t("waitlist.done") });
      setEmail("");
    } catch (reason) {
      setState({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <section id="waitlist" className="bg-brand-purple py-16 text-white">
      <div className="mx-auto max-w-2xl space-y-4 px-4 text-center sm:px-6">
        <h2 className="text-2xl font-bold">{t("waitlist.title")}</h2>
        <p className="text-indigo-100">{t("waitlist.body")}</p>
        <form className="mx-auto flex max-w-md flex-col gap-2 sm:flex-row" onSubmit={join}>
          <input className="input flex-1 text-zinc-900" type="email" required placeholder={t("waitlist.email")} value={email} onChange={(e) => setEmail(e.target.value)} aria-label={t("signin.email")} />
          <button type="submit" disabled={busy} className="rounded-lg bg-brand-yellow px-5 py-2.5 font-semibold text-brand-purple hover:brightness-105 disabled:opacity-60">
            {t("waitlist.submit")}
          </button>
        </form>
        {state && <p className={state.ok ? "font-medium text-brand-yellow" : "text-red-200"}>{state.text}</p>}
      </div>
    </section>
  );
}
