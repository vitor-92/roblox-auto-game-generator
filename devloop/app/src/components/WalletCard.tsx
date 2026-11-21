import { CreditCard, Wallet } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { core, type AutoTopUp, type TopUpRow, type TopUps, type WalletSummary } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, Skeleton } from "../ui";
import { money } from "./LimitsCard";

/** The AI credit balance (F4.4): what is left, what a run usually costs, what expires and the latest entries. */
export function WalletCard() {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [wallet, setWallet] = useState<WalletSummary | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = () => core.wallet().then(setWallet, (reason) => setError(errorText(reason)));
  useEffect(() => {
    void load();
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
            {wallet.topUps && <TopUpSection topUps={wallet.topUps} onChanged={() => void load()} />}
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

/**
 * Buying credit (F4.5): Paddle's checkout opens in the browser; the automatic
 * top-up charges the subscription. Both need the consent that used credit is
 * not refundable; unused credit of a recent top-up can be refunded here.
 */
function TopUpSection({ topUps, onChanged }: { topUps: TopUps; onChanged: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [auto, setAuto] = useState<AutoTopUp>(topUps.auto);
  const [consent, setConsent] = useState(false);
  const left = topUps.cap.windowUsd - topUps.cap.usedUsd;
  const refundRows = topUps.recent.filter((row) => row.refundableUsd > 0 || row.refund);

  const buy = async (amount: number) => {
    setBusy(true);
    setMessage(null);
    try {
      await core.walletTopup(amount, consent);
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
      setAuto(await core.setAutoTopup({ ...auto, thresholdUsd: Number(auto.thresholdUsd), acceptUsedCredit: consent }));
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
            <label className="flex items-start gap-2 text-sm text-zinc-700 dark:text-zinc-300">
              <input type="checkbox" className="mt-0.5" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
              <span>{t("wallet.consent", { days: topUps.refundDays })}</span>
            </label>
            <div className="flex flex-wrap gap-2">
              {topUps.amountsUsd.map((amount) => (
                <Button key={amount} icon={CreditCard} disabled={busy || !consent || topUps.frozen || amount > topUps.cap.perTopUpUsd || amount > left} onClick={() => void buy(amount)}>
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
              <Button type="submit" variant="primary" disabled={busy || (auto.enabled && !consent)}>
                {t("wallet.auto.save")}
              </Button>
            </div>
            <p className="text-xs text-zinc-500">{t("wallet.auto.hint")}</p>
            {auto.enabled && !consent && <p className="text-xs text-amber-700 dark:text-amber-300">{t("wallet.consent.needed")}</p>}
          </form>
          {refundRows.length > 0 && (
            <div className="space-y-2">
              <p className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("wallet.refunds.title")}</p>
              <p className="text-xs text-zinc-500">{t("wallet.refunds.hint", { days: topUps.refundDays })}</p>
              <ul className="divide-y divide-zinc-100 text-sm dark:divide-zinc-800">
                {refundRows.map((row) => (
                  <RefundRow key={row.id} row={row} busy={busy} setBusy={setBusy} setMessage={setMessage} onChanged={onChanged} />
                ))}
              </ul>
            </div>
          )}
        </>
      )}
      {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
    </div>
  );
}

/** One recent top-up whose unused credit can be refunded, or whose refund is under way: refunding asks for a confirmation first. */
function RefundRow({
  row,
  busy,
  setBusy,
  setMessage,
  onChanged,
}: {
  row: TopUpRow;
  busy: boolean;
  setBusy: (busy: boolean) => void;
  setMessage: (message: { ok: boolean; text: string } | null) => void;
  onChanged: () => void;
}) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [confirming, setConfirming] = useState(false);
  const date = (iso: string) => new Date(iso).toLocaleDateString(language, { dateStyle: "medium" });
  const amount = money(row.refundableUsd);

  const refund = async () => {
    setBusy(true);
    setMessage(null);
    try {
      const done = await core.refundTopup(row.id);
      setMessage({ ok: true, text: t("wallet.refunds.done", { amount: money(done.refundUsd) }) });
      onChanged();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
      onChanged();
    } finally {
      setBusy(false);
      setConfirming(false);
    }
  };

  return (
    <li className="flex flex-wrap items-center gap-2 py-2">
      <span className="text-zinc-900 dark:text-zinc-100">{t("wallet.refunds.row", { amount: money(row.amountUsd), date: date(row.createdAt) })}</span>
      {row.refund && (row.refund.status === "requested" || row.refund.status === "approved" || row.refundableUsd === 0) && (
        <span className="text-xs text-zinc-500">{t(`wallet.refunds.status.${row.refund.status}`, { amount: money(row.refund.amountUsd) })}</span>
      )}
      {row.refundableUsd > 0 &&
        (confirming ? (
          <span className="flex w-full flex-wrap items-center gap-2">
            <span className="text-xs text-zinc-600 dark:text-zinc-400">{t("wallet.refunds.confirm", { amount })}</span>
            <Button variant="primary" disabled={busy} onClick={() => void refund()}>
              {t("wallet.refunds.yes")}
            </Button>
            <Button disabled={busy} onClick={() => setConfirming(false)}>
              {t("wallet.refunds.no")}
            </Button>
          </span>
        ) : (
          <span className="ml-auto flex items-center gap-2">
            {row.refundUntil && <span className="text-xs text-zinc-500">{t("wallet.refunds.until", { date: date(row.refundUntil) })}</span>}
            <Button disabled={busy} onClick={() => setConfirming(true)}>
              {t("wallet.refunds.button", { amount })}
            </Button>
          </span>
        ))}
    </li>
  );
}
