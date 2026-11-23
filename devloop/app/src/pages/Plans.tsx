import clsx from "clsx";
import { ArrowUpCircle, Check, CreditCard, ExternalLink, Loader2 } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { core } from "../core";
import type { MessageKey } from "../i18n";
import { refreshLicense, useLicense } from "../license";
import { useErrorText, useLanguage } from "../language";
import { settingsHref } from "../routes";
import { Badge, Button, Callout, Card, PageHeader } from "../ui";
import { confirmed } from "../confirm";

// Prices and features as on the site's pricing page (platform/DESKTOP.md section 12).
export const PLANS: { id: "free" | "creator" | "pro" | "studio"; price: number; features: number; highlight?: boolean }[] = [
  { id: "free", price: 0, features: 2 },
  { id: "creator", price: 29, features: 4 },
  { id: "pro", price: 79, features: 3, highlight: true },
  { id: "studio", price: 199, features: 3 },
];

/** The account's plan as the license says it ("free" when there is none). */
export function planOf(license: ReturnType<typeof useLicense>): string {
  return license?.plan && license.plan !== "" ? license.plan : "free";
}

/** After the checkout opens: look at the license every 10 s for 15 minutes. */
const WATCH_MS = 10_000;
const WATCH_FOR_MS = 15 * 60 * 1000;

/** The plans, the current one marked, and the checkout for a paid one (opens in the browser). */
export function Plans() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const license = useLicense();
  const current = planOf(license);
  const signedOut = license?.reason === "signed_out";
  const [busy, setBusy] = useState<string | null>(null);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const started = useRef<{ from: string; at: number } | null>(null);
  // The subscription itself: a failed payment or a scheduled cancellation means no upgrade buttons.
  const [billing, setBilling] = useState<Awaited<ReturnType<typeof core.billingStatus>> | null>(null);
  useEffect(() => {
    if (signedOut) return;
    core.billingStatus().then(setBilling, () => setBilling(null));
  }, [signedOut, license?.plan]);

  // The plan changes here on its own once Paddle confirms the payment.
  useEffect(() => {
    const timer = setInterval(() => {
      const watch = started.current;
      if (!watch) return;
      if (Date.now() - watch.at > WATCH_FOR_MS) {
        started.current = null;
        return;
      }
      void refreshLicense()
        .then((status) => {
          const now = planOf(status);
          if (now !== watch.from) {
            started.current = null;
            setMessage({ ok: true, text: t("plans.changed", { plan: t(`plan.${now}` as MessageKey) }) });
          }
        })
        .catch(() => undefined);
    }, WATCH_MS);
    return () => clearInterval(timer);
  }, [t]);

  const subscribe = async (plan: string) => {
    setBusy(plan);
    setMessage(null);
    try {
      if (paid) {
        // Same subscription, bigger plan: charged now for the rest of the month.
        if (!(await confirmed(t("plans.upgradeConfirm", { plan: t(`plan.${plan}` as MessageKey) })))) return;
        await core.upgradePlan(plan);
        started.current = { from: current, at: Date.now() };
        setMessage({ ok: true, text: t("plans.upgrading") });
        return;
      }
      await core.subscribe(plan);
      started.current = { from: current, at: Date.now() };
      setMessage({ ok: true, text: t("plans.opened") });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(null);
    }
  };

  const paid = current !== "free";
  const rank = (id: string) => PLANS.findIndex((p) => p.id === id);
  const overdue = paid && billing?.status === "past_due";
  const ending = paid && billing?.cancelScheduled === true;
  // A paid plan can grow only while its subscription is in good standing (the server checks again).
  const canGrow = !paid || (billing?.status === "active" && !ending);
  return (
    <div className="space-y-6">
      <PageHeader eyebrow={t("plans.eyebrow")} title={t("plans.title")} description={t("plans.subtitle")} />
      {signedOut && (
        <Callout tone="amber">
          <a className="font-medium underline" href={settingsHref("account")}>
            {t("plans.signIn")}
          </a>
        </Callout>
      )}
      {message && <Callout tone={message.ok ? "brand" : "red"}>{message.text}</Callout>}
      {overdue && <Callout tone="amber">{t("plans.overdue")}</Callout>}
      {ending && <Callout tone="amber">{t("plans.ending", { date: billing?.periodEnd ? new Date(billing.periodEnd).toLocaleDateString() : "" })}</Callout>}
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {PLANS.map((plan) => {
          const mine = plan.id === current;
          return (
            <Card key={plan.id} className={clsx("flex flex-col p-5", mine ? "ring-2 ring-emerald-500" : plan.highlight && "ring-2 ring-indigo-500/60")}>
              <div className="flex items-center justify-between gap-2">
                <h2 className="text-sm font-semibold uppercase tracking-wider text-indigo-600 dark:text-indigo-300">{t(`plan.${plan.id}` as MessageKey)}</h2>
                {mine && <Badge tone="green">{t("plans.currentPlan")}</Badge>}
              </div>
              <p className="my-3 flex items-baseline gap-1">
                <span className="text-3xl font-semibold tracking-tight text-zinc-900 dark:text-zinc-50">US$ {plan.price}</span>
                <span className="text-sm text-zinc-500">{t("plan.month")}</span>
              </p>
              <ul className="flex-1 space-y-2 text-sm text-zinc-700 dark:text-zinc-300">
                {Array.from({ length: plan.features }, (_, i) => (
                  <li key={i} className="flex gap-2">
                    <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-500" strokeWidth={3} />
                    {t(`plan.${plan.id}.${i + 1}` as MessageKey)}
                  </li>
                ))}
              </ul>
              {plan.id !== "free" && rank(plan.id) > rank(current) && canGrow && (
                <Button className="mt-4" variant={plan.highlight || paid ? "primary" : "secondary"} icon={busy === plan.id ? Loader2 : paid ? ArrowUpCircle : CreditCard} disabled={busy !== null || signedOut} onClick={() => void subscribe(plan.id)}>
                  {paid ? t("plans.upgradeTo", { plan: t(`plan.${plan.id}` as MessageKey) }) : t("plans.subscribe", { plan: t(`plan.${plan.id}` as MessageKey) })}
                </Button>
              )}
            </Card>
          );
        })}
      </div>
      <p className="flex items-center gap-1.5 text-sm text-zinc-500">
        <ExternalLink className="h-4 w-4" />
        {paid ? t("plans.manage") : t("plans.credits")}
      </p>
    </div>
  );
}
