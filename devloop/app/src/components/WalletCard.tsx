import { CreditCard, Wallet } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { core, type AutoTopUp, type TopUps, type WalletSummary } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, Skeleton } from "../ui";
import { money } from "./LimitsCard";

/** The AI credit balance (F4.4): what is left, what a run usually costs, what expires and the latest entries. */
export function WalletCard() {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [wallet, setWallet] = useState<WalletSummary | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    core.wallet().then(setWallet, (reason) => setError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const date = (iso: string) => new Date(iso).toLocaleDateString(language, { dateStyle: "medium" });

  return (
    <Card>
      <CardHeader title={t("wallet.title")} description={t("wallet.hint", { margin: wallet?.marginPercent ?? 30 })} icon={Wallet} />
      <CardBody className="space-y-4">
        {!wallet ? (
          error ? <p className="text-sm text-red-600 dark:text-red-400">{error}</p> : <Skeleton className="h-20" />
        ) : (
          <>
            {!wallet.enforced && <Badge tone="blue">{t("wallet.beta")}</Badge>}
            <div className="grid gap-4 sm:grid-cols-2">
              <div>
                <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("wallet.balance")}</p>
                <p className="text-2xl font-semibold tabular-nums text-zinc-900 dark:text-zinc-100">US$ {wallet.balanceUsd.toFixed(2)}</p>
              </div>
              <div>
                <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("wallet.estimate")}</p>
                <p className="text-2xl font-semibold tabular-nums text-zinc-900 dark:text-zinc-100">US$ {money(wallet.estimateUsd)}</p>
              </div>
            </div>
            {wallet.topUps && <TopUpSection topUps={wallet.topUps} />}
            {wallet.lots.length > 0 && (
              <ul className="space-y-1 text-xs text-zinc-500">
                {wallet.lots.map((lot) => (
                  <li key={lot.expiresAt + lot.source}>{t("wallet.expires", { amount: lot.remainingUsd.toFixed(2), date: date(lot.expiresAt) })}</li>
                ))}
              </ul>
            )}
            <div>
              <p className="mb-2 text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("wallet.history")}</p>
              {wallet.entries.length === 0 ? (
                <p className="text-sm text-zinc-500">{t("wallet.empty")}</p>
              ) : (
                <ul className="divide-y divide-zinc-100 text-sm dark:divide-zinc-800">
                  {wallet.entries.slice(0, 12).map((entry, i) => (
                    <li key={i} className="flex flex-wrap items-center gap-2 py-1.5">
                      <span className="text-zinc-900 dark:text-zinc-100">
                        {t(`wallet.kind.${entry.kind}`)}
                        {entry.usage && <span className="text-zinc-500"> · {t(`wallet.usage.${entry.usage}`)}</span>}
                      </span>
                      <span className="text-xs text-zinc-500">{new Date(entry.createdAt).toLocaleString(language, { dateStyle: "short", timeStyle: "short" })}</span>
                      <span className={`ml-auto tabular-nums ${entry.amountUsd >= 0 ? "text-emerald-700 dark:text-emerald-300" : "text-zinc-700 dark:text-zinc-300"}`}>
                        {entry.amountUsd >= 0 ? "+" : "−"}US$ {money(Math.abs(entry.amountUsd))}
                      </span>
                      {entry.unpaidUsd > 0 && <span className="w-full text-xs text-amber-700 dark:text-amber-300">{t("wallet.unpaid", { amount: money(entry.unpaidUsd) })}</span>}
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </>
        )}
      </CardBody>
    </Card>
  );
}

/** Buying credit (F4.5): Paddle's checkout opens in the browser; the automatic top-up charges the subscription. */
function TopUpSection({ topUps }: { topUps: TopUps }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [auto, setAuto] = useState<AutoTopUp>(topUps.auto);
  const left = topUps.cap.windowUsd - topUps.cap.usedUsd;

  const buy = async (amount: number) => {
    setBusy(true);
    setMessage(null);
    try {
      await core.walletTopup(amount);
      setMessage({ ok: true, text: t("wallet.topup.opened") });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  const saveAuto = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setMessage(null);
    try {
      setAuto(await core.setAutoTopup({ ...auto, thresholdUsd: Number(auto.thresholdUsd) }));
      setMessage({ ok: true, text: t("wallet.auto.saved") });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  if (topUps.blocked) return <p className="text-sm text-red-600 dark:text-red-400">{t("wallet.blocked")}</p>;
  return (
    <div className="space-y-4 rounded-lg border border-zinc-100 p-3 dark:border-zinc-800">
      {topUps.frozen && <p className="text-sm text-amber-700 dark:text-amber-300">{t("wallet.frozen")}</p>}
      {!topUps.configured ? (
        <p className="text-sm text-zinc-500">{t("wallet.topup.unavailable")}</p>
      ) : (
        <>
          <div className="space-y-2">
            <p className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("wallet.topup.title")}</p>
            <div className="flex flex-wrap gap-2">
              {topUps.amountsUsd.map((amount) => (
                <Button key={amount} icon={CreditCard} disabled={busy || topUps.frozen || amount > topUps.cap.perTopUpUsd || amount > left} onClick={() => void buy(amount)}>
                  {t("wallet.topup.button", { amount })}
                </Button>
              ))}
            </div>
            <p className="text-xs text-zinc-500">{t("wallet.topup.cap", { per: topUps.cap.perTopUpUsd, window: topUps.cap.windowUsd, used: topUps.cap.usedUsd.toFixed(2) })}</p>
          </div>
          <form className="space-y-2" onSubmit={saveAuto}>
            <p className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("wallet.auto.title")}</p>
            <label className="flex items-center gap-2 text-sm text-zinc-700 dark:text-zinc-300">
              <input type="checkbox" checked={auto.enabled} onChange={(e) => setAuto({ ...auto, enabled: e.target.checked })} />
              {t("wallet.auto.enabled")}
            </label>
            <div className="flex flex-wrap items-end gap-3">
              <label className="block">
                <span className="text-xs text-zinc-500">{t("wallet.auto.threshold")}</span>
                <input className="input mt-1 block w-28 tabular-nums" type="number" min={1} max={50} step="1" value={auto.thresholdUsd} onChange={(e) => setAuto({ ...auto, thresholdUsd: Number(e.target.value) })} />
              </label>
              <label className="block">
                <span className="text-xs text-zinc-500">{t("wallet.auto.amount")}</span>
                <select className="input mt-1 block w-28" value={auto.amountUsd} onChange={(e) => setAuto({ ...auto, amountUsd: Number(e.target.value) })}>
                  {topUps.amountsUsd.filter((a) => a <= topUps.cap.perTopUpUsd).map((a) => (
                    <option key={a} value={a}>
                      US$ {a}
                    </option>
                  ))}
                </select>
              </label>
              <Button type="submit" variant="primary" disabled={busy}>
                {t("wallet.auto.save")}
              </Button>
            </div>
            <p className="text-xs text-zinc-500">{t("wallet.auto.hint")}</p>
          </form>
        </>
      )}
      {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
    </div>
  );
}
