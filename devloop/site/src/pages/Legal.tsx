import { legalDoc, type LegalKind } from "../legal";
import { useLanguage } from "../language";

/** Terms of use or privacy policy (draft until reviewed by a lawyer). */
export function Legal({ kind }: { kind: LegalKind }) {
  const { t, language } = useLanguage();
  const { doc, fallback } = legalDoc(kind, language);
  return (
    <article className="mx-auto max-w-3xl space-y-6 px-4 py-16 sm:px-6">
      <header className="space-y-2">
        <h1 className="text-3xl font-bold text-zinc-900 dark:text-zinc-50">{doc.title}</h1>
        <p className="text-sm text-zinc-500">{doc.updated}</p>
        <p className="rounded-lg bg-brand-yellow/20 px-4 py-3 text-sm text-amber-900 ring-1 ring-brand-yellow/60 dark:text-brand-yellow">{doc.draft}</p>
        {fallback && <p className="text-sm text-zinc-500">{t("legal.englishOnly")}</p>}
      </header>
      {doc.sections.map((section) => (
        <section key={section.heading} className="space-y-2">
          <h2 className="text-lg font-semibold text-zinc-900 dark:text-zinc-50">{section.heading}</h2>
          {section.body.map((paragraph, i) => (
            <p key={i} className="leading-relaxed text-zinc-700 dark:text-zinc-300">
              {paragraph}
            </p>
          ))}
        </section>
      ))}
    </article>
  );
}
