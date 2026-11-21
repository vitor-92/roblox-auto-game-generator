import { Lightbulb } from "lucide-react";
import type { MessageKey } from "../i18n";
import { useLanguage } from "../language";
import { Card, CardBody, CardHeader, Page, PageHeader, StepNumber } from "../ui";

/** The first-steps guide (F6.1): from installing to the first cycle. */
export const GUIDE_STEPS = 8;

export function Start() {
  const { t } = useLanguage();
  return (
    <Page width="medium">
      <PageHeader eyebrow={t("guide.eyebrow")} title={t("guide.title")} description={t("guide.subtitle")} />
      <Card>
        <ol className="divide-y divide-zinc-100 dark:divide-zinc-800">
          {Array.from({ length: GUIDE_STEPS }, (_, i) => i + 1).map((n) => (
            <li key={n} className="flex gap-4 px-5 py-4">
              <StepNumber n={n} state={n === 1 ? "next" : "todo"} />
              <div className="min-w-0 space-y-1">
                <h2 className="font-semibold text-zinc-900 dark:text-zinc-50">{t(`guide.${n}.title` as MessageKey)}</h2>
                <p className="text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">{t(`guide.${n}.body` as MessageKey)}</p>
              </div>
            </li>
          ))}
        </ol>
      </Card>
      <Card>
        <CardHeader title={t("guide.tips.title")} icon={Lightbulb} />
        <CardBody>
          <ul className="space-y-2 text-sm leading-relaxed text-zinc-700 dark:text-zinc-300">
            {([1, 2, 3] as const).map((n) => (
              <li key={n} className="flex gap-2.5">
                <span className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-brand-orange" />
                {t(`guide.tips.${n}`)}
              </li>
            ))}
          </ul>
        </CardBody>
      </Card>
    </Page>
  );
}
