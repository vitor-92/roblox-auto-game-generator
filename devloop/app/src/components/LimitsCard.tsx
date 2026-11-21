import { Gauge } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { core, type SpendLimits, type UsageSummary } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Button, Card, CardBody, CardHeader, Progress, Skeleton } from "../ui";
import { CREDITS_PER_USD, formatCredits } from "../credits";
import { CreditIcon } from "./Credits";

const FIELDS: (keyof SpendLimits)[] = ["sessionUsd", "dailyUsd", "monthlyUsd"];

/** The creator's spending caps (per run, day and month) and what was spent, in credits (the server keeps them as dollar prices). */
export function LimitsCard() {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [summary, setSummary] = useState<UsageSummary | null>(null);
  const [draft, setDraft] = useState<Record<keyof SpendLimits, string> | null>(null);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);

  const show = (next: UsageSummary) => {
    setSummary(next);
    const credits = (usd: number) => String(Math.round(usd * CREDITS_PER_USD));
    setDraft({ sessionUsd: credits(next.limits.sessionUsd), dailyUsd: credits(next.limits.dailyUsd), monthlyUsd: credits(next.limits.monthlyUsd) });
  };

  useEffect(() => {
    core.usage().then(show, (reason) => setMessage({ ok: false, text: errorText(reason) }));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const save = async (event: FormEvent) => {
    event.preventDefault();
    if (!draft) return;
    setBusy(true);
    setMessage(null);
    try {
      const usd = (credits: string) => Number(credits) / CREDITS_PER_USD;
      const limits = { sessionUsd: usd(draft.sessionUsd), dailyUsd: usd(draft.dailyUsd), monthlyUsd: usd(draft.monthlyUsd) };
      show(await core.setLimits(limits));
      setMessage({ ok: true, text: t("limits.saved") });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader title={t("limits.title")} description={t("limits.hint")} icon={Gauge} />
      <CardBody className="space-y-5">
        {!summary || !draft ? (
          message ? null : <Skeleton className="h-24" />
        ) : (
          <>
            <div className="grid gap-4 sm:grid-cols-2">
              {[
                { label: t("limits.today"), spent: summary.todayUsd, cap: summary.limits.dailyUsd },
                { label: t("limits.month"), spent: summary.monthUsd, cap: summary.limits.monthlyUsd },
              ].map((row) => (
                <div key={row.label} className="space-y-1.5">
                  <div className="flex justify-between text-sm">
                    <span className="text-zinc-600 dark:text-zinc-400">{row.label}</span>
                    <span className="inline-flex items-center gap-1 tabular-nums text-zinc-900 dark:text-zinc-100">
                      <CreditIcon />
                      {formatCredits(row.spent, language)} / {formatCredits(row.cap, language)}
                    </span>
                  </div>
                  <Progress value={row.cap > 0 ? row.spent / row.cap : 0} />
                </div>
              ))}
            </div>
            <form className="space-y-3" onSubmit={save}>
              <div className="grid gap-3 sm:grid-cols-3">
                {FIELDS.map((field) => (
                  <label key={field} className="block">
                    <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t(`limits.${field}`)}</span>
                    <span className="mt-1 flex items-center gap-1.5">
                      <CreditIcon />
                      <input
                        className="input w-full tabular-nums"
                        type="number"
                        inputMode="numeric"
                        step="1"
                        min={Math.round(summary.ranges[field][0] * CREDITS_PER_USD)}
                        max={Math.round(summary.ranges[field][1] * CREDITS_PER_USD)}
                        value={draft[field]}
                        onChange={(e) => setDraft({ ...draft, [field]: e.target.value })}
                      />
                    </span>
                  </label>
                ))}
              </div>
              <Button type="submit" variant="primary" disabled={busy}>
                {t("limits.save")}
              </Button>
            </form>
          </>
        )}
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}
