import clsx from "clsx";
import { Check } from "lucide-react";
import creditIcon from "../assets/credit.png";
import type { MessageKey } from "../i18n";
import { useLanguage } from "../language";
import { Card, CardBody, CardHeader, Page, PageHeader } from "../ui";

// Prices and features from platform/DESKTOP.md section 12 (decision of 2026-11-19).
export const PLANS: { id: "free" | "creator" | "pro" | "studio"; price: number; features: number; highlight?: boolean }[] = [
  { id: "free", price: 0, features: 2 },
  { id: "creator", price: 29, features: 4 },
  { id: "pro", price: 79, features: 3, highlight: true },
  { id: "studio", price: 199, features: 3 },
];

export function Pricing() {
  const { t } = useLanguage();
  return (
    <Page>
      <PageHeader eyebrow={t("pricing.eyebrow")} title={t("pricing.title")} description={t("pricing.subtitle")} />
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {PLANS.map((plan) => (
          <Card key={plan.id} className={clsx("flex flex-col p-6", plan.highlight && "ring-2 ring-indigo-600 dark:ring-indigo-400")}>
            <h2 className="text-sm font-semibold uppercase tracking-wider text-indigo-600 dark:text-indigo-300">{t(`pricing.${plan.id}` as MessageKey)}</h2>
            <p className="my-4 flex items-baseline gap-1">
              <span className="text-4xl font-semibold tracking-tight text-zinc-900 dark:text-zinc-50">US$ {plan.price}</span>
              <span className="text-sm text-zinc-500">{t("pricing.month")}</span>
            </p>
            <ul className="space-y-2.5 text-sm text-zinc-700 dark:text-zinc-300">
              {Array.from({ length: plan.features }, (_, i) => (
                <li key={i} className="flex gap-2.5">
                  <span className="mt-0.5 flex h-4 w-4 shrink-0 items-center justify-center rounded-full bg-emerald-500 text-white">
                    <Check className="h-2.5 w-2.5" strokeWidth={4} />
                  </span>
                  {t(`pricing.${plan.id}.${i + 1}` as MessageKey)}
                </li>
              ))}
            </ul>
          </Card>
        ))}
      </div>
      <Card>
        <CardHeader
          title={
            <span className="inline-flex items-center gap-2">
              <img src={creditIcon} alt="" className="h-6 w-6" />
              {t("credits.title")}
            </span>
          }
        />
        <CardBody>
          <ul className="space-y-2 text-sm leading-relaxed text-zinc-700 dark:text-zinc-300">
            {([1, 2, 3, 4] as const).map((n) => (
              <li key={n} className="flex gap-2.5">
                <span className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-brand-orange" />
                {t(`credits.${n}`)}
              </li>
            ))}
          </ul>
        </CardBody>
      </Card>
    </Page>
  );
}
