import { ArrowLeft } from "lucide-react";
import { legalDoc, type LegalKind } from "../../../site/src/legal";
import { useLanguage } from "../language";
import { PageHeader } from "../ui";

/** Terms of use or privacy policy: the site's text (one source), shown inside the app. */
export function Legal({ kind }: { kind: LegalKind }) {
  const { t, language } = useLanguage();
  const { doc, fallback } = legalDoc(kind, language);
  return (
    <div className="max-w-3xl space-y-6">
      <PageHeader
        eyebrow={
          <a href="#/account" className="focus-ring inline-flex items-center gap-1 rounded hover:text-zinc-900 dark:hover:text-zinc-100">
            <ArrowLeft className="h-3.5 w-3.5" />
            {t("legal.back")}
          </a>
        }
        title={doc.title}
        description={doc.updated}
      />
      <p className="rounded-lg bg-amber-50 px-4 py-3 text-sm text-amber-900 dark:bg-amber-500/10 dark:text-amber-200">{doc.draft}</p>
      {fallback && <p className="text-sm text-zinc-500">{t("legal.englishOnly")}</p>}
      {doc.sections.map((section) => (
        <section key={section.heading} className="space-y-2">
          <h2 className="text-base font-semibold text-zinc-900 dark:text-zinc-50">{section.heading}</h2>
          {section.body.map((paragraph, i) => (
            <p key={i} className="text-sm leading-relaxed text-zinc-700 dark:text-zinc-300">
              {paragraph}
            </p>
          ))}
        </section>
      ))}
    </div>
  );
}
