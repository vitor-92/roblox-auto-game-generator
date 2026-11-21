import { FileWarning } from "lucide-react";
import { legalDoc, type LegalKind } from "../legal";
import { useLanguage } from "../language";
import { Callout, Card, CardBody, Page, PageHeader } from "../ui";

/** Terms of use or privacy policy (draft until reviewed by a lawyer). */
export function Legal({ kind }: { kind: LegalKind }) {
  const { t, language } = useLanguage();
  const { doc, fallback } = legalDoc(kind, language);
  return (
    <Page width="medium">
      <PageHeader eyebrow={doc.updated} title={doc.title} />
      <Callout tone="amber" icon={FileWarning}>
        {doc.draft}
        {fallback && <span className="mt-1 block">{t("legal.englishOnly")}</span>}
      </Callout>
      <Card>
        <CardBody className="space-y-6 py-6">
          {doc.sections.map((section) => (
            <section key={section.heading} className="space-y-2">
              <h2 className="font-semibold text-zinc-900 dark:text-zinc-50">{section.heading}</h2>
              {section.body.map((paragraph, i) => (
                <p key={i} className="text-sm leading-relaxed text-zinc-700 dark:text-zinc-300">
                  {paragraph}
                </p>
              ))}
            </section>
          ))}
        </CardBody>
      </Card>
    </Page>
  );
}
