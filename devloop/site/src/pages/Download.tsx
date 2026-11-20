import { Monitor, Terminal } from "lucide-react";
import { useLanguage } from "../language";

/** Installers come with F5 (signed Windows installer, AppImage and .deb); until then, the waiting list. */
export function Download() {
  const { t } = useLanguage();
  return (
    <section className="mx-auto max-w-3xl space-y-8 px-4 py-16 sm:px-6">
      <div className="space-y-3">
        <h1 className="text-3xl font-bold text-zinc-900 dark:text-zinc-50">{t("download.title")}</h1>
        <p className="text-lg text-zinc-600 dark:text-zinc-400">{t("download.body")}</p>
      </div>
      <div className="grid gap-4 sm:grid-cols-2">
        {[
          { icon: Monitor, label: t("download.windows") },
          { icon: Terminal, label: t("download.linux") },
        ].map(({ icon: Icon, label }) => (
          <div key={label} className="card flex items-center gap-4 p-5">
            <Icon className="h-8 w-8 text-indigo-600 dark:text-indigo-300" />
            <div>
              <p className="font-semibold text-zinc-900 dark:text-zinc-50">{label}</p>
              <p className="text-sm text-zinc-500">{t("download.soon")}</p>
            </div>
          </div>
        ))}
      </div>
      <a href="#/" onClick={() => setTimeout(() => document.getElementById("waitlist")?.scrollIntoView(), 50)} className="btn-primary inline-flex px-5 py-3">
        {t("hero.cta")}
      </a>
    </section>
  );
}
