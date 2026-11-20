import type { MessageKey } from "../i18n";
import { useLanguage } from "../language";

/** The first-steps guide (F6.1): from installing to the first cycle. */
export const GUIDE_STEPS = 8;

export function Start() {
  const { t } = useLanguage();
  return (
    <article className="mx-auto max-w-3xl space-y-8 px-4 py-16 sm:px-6">
      <header className="space-y-2">
        <h1 className="text-3xl font-bold text-zinc-900 dark:text-zinc-50">{t("guide.title")}</h1>
        <p className="text-lg text-zinc-600 dark:text-zinc-400">{t("guide.subtitle")}</p>
      </header>
      <ol className="space-y-6">
        {Array.from({ length: GUIDE_STEPS }, (_, i) => i + 1).map((n) => (
          <li key={n} className="flex gap-4">
            <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-brand-orange font-bold text-white">{n}</span>
            <div className="space-y-1">
              <h2 className="font-semibold text-zinc-900 dark:text-zinc-50">{t(`guide.${n}.title` as MessageKey)}</h2>
              <p className="leading-relaxed text-zinc-700 dark:text-zinc-300">{t(`guide.${n}.body` as MessageKey)}</p>
            </div>
          </li>
        ))}
      </ol>
      <section className="card space-y-2 p-6">
        <h2 className="font-semibold text-zinc-900 dark:text-zinc-50">{t("guide.tips.title")}</h2>
        <ul className="list-disc space-y-1 pl-5 text-zinc-700 dark:text-zinc-300">
          {([1, 2, 3] as const).map((n) => (
            <li key={n}>{t(`guide.tips.${n}`)}</li>
          ))}
        </ul>
      </section>
    </article>
  );
}
