import clsx from "clsx";
import { Check, Coins } from "lucide-react";
import type { MessageKey } from "../i18n";
import { useLanguage } from "../language";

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
    <section className="mx-auto max-w-6xl space-y-12 px-4 py-16 sm:px-6">
      <div className="max-w-2xl space-y-3">
        <h1 className="text-3xl font-bold text-zinc-900 dark:text-zinc-50">{t("pricing.title")}</h1>
        <p className="text-lg text-zinc-600 dark:text-zinc-400">{t("pricing.subtitle")}</p>
      </div>
      <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">
        {PLANS.map((plan) => (
          <div key={plan.id} className={clsx("card flex flex-col p-6", plan.highlight && "ring-2 ring-indigo-600 dark:ring-indigo-400")}>
            <h2 className="text-lg font-semibold text-zinc-900 dark:text-zinc-50">{t(`pricing.${plan.id}` as MessageKey)}</h2>
            <p className="my-4">
              <span className="text-4xl font-bold text-zinc-900 dark:text-zinc-50">US$ {plan.price}</span>
              <span className="text-zinc-500">{t("pricing.month")}</span>
            </p>
            <ul className="space-y-2 text-sm text-zinc-700 dark:text-zinc-300">
              {Array.from({ length: plan.features }, (_, i) => (
                <li key={i} className="flex gap-2">
                  <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" />
                  {t(`pricing.${plan.id}.${i + 1}` as MessageKey)}
                </li>
              ))}
            </ul>
          </div>
        ))}
      </div>
      <div className="card flex flex-col gap-4 p-6 sm:flex-row">
        <Coins className="h-8 w-8 shrink-0 text-brand-orange" />
        <div className="space-y-2">
          <h2 className="text-lg font-semibold text-zinc-900 dark:text-zinc-50">{t("credits.title")}</h2>
          <ul className="list-disc space-y-1 pl-5 text-zinc-700 dark:text-zinc-300">
            {([1, 2, 3, 4] as const).map((n) => (
              <li key={n}>{t(`credits.${n}`)}</li>
            ))}
          </ul>
        </div>
      </div>
    </section>
  );
}
