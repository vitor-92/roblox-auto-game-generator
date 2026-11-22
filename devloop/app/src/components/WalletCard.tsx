import clsx from "clsx";
import { useEffect, useMemo, useState, type FormEvent } from "react";
import { core, type AutoTopUp, type TopUpRow, type TopUps, type WalletSummary } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, Skeleton, type Tone } from "../ui";
import { groupEntries, type SpendStage } from "../walletEntries";

const STAGE_TONE: Record<SpendStage, Tone> = { idea: "amber", build: "blue", test: "amber", launch: "green", grow: "neutral" };

/** The app's project id of each listed game -> its name, to say which game a run was for. */
function useGameNames(): Record<string, string> {
  const [names, setNames] = useState<Record<string, string>>({});
  useEffect(() => {
    core.listProjects().then(
      (projects) =>
        Promise.all(projects.map((p) => core.projectId(p.path).then((id) => [id, p.name] as const, () => null))).then((pairs) =>
          setNames(Object.fromEntries(pairs.filter((pair): pair is readonly [string, string] => pair !== null))),
        ),
      () => undefined,
    );
  }, []);
  return names;
}
import { CREDITS_PER_USD, formatCredits, formatUsd } from "../credits";
import { CreditIcon, Credits } from "./Credits";

/** The credit balance (F4.4): what is left, what a run usually uses, what expires and the latest entries. Amounts in credits (100 = US$ 1). */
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
  const games = useGameNames();
  const lines = useMemo(() => groupEntries(wallet?.entries ?? []).slice(0, 15), [wallet]);

  return (
    <Card>
      <CardHeader
        title={
          <span className="inline-flex items-center gap-1.5">
            <CreditIcon className="h-5 w-5" />
            {t("wallet.title")}
          </span>
        }
        description={t("wallet.hint")}
      />
      <CardBody className="space-y-4">
        {!wallet ? (
          error ? <p className="text-sm text-red-600 dark:text-red-400">{error}</p> : <Skeleton className="h-20" />
        ) : (
          <>
            {!wallet.enforced && <Badge tone="blue">{t("wallet.beta")}</Badge>}
            <div className="grid gap-4 sm:grid-cols-2">
              <div>
                <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("wallet.balance")}</p>
                <Credits usd={wallet.balanceUsd} className="text-2xl font-semibold text-zinc-900 dark:text-zinc-100" iconClassName="h-6 w-6" />
              </div>
              <div>
                <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("wallet.estimate")}</p>
                <Credits usd={wallet.estimateUsd} className="text-2xl font-semibold text-zinc-900 dark:text-zinc-100" iconClassName="h-6 w-6" />
              </div>
            </div>
            {wallet.topUps && <TopUpSection topUps={wallet.topUps} onChanged={() => void load()} />}
            {wallet.lots.length > 0 && (
              <ul className="space-y-1 text-xs text-zinc-500">
                {wallet.lots.map((lot) => (
                  <li key={lot.expiresAt + lot.source}>{t("wallet.expires", { amount: formatCredits(lot.remainingUsd, language), date: date(lot.expiresAt) })}</li>
                ))}
              </ul>
            )}
            <div>
              <p className="mb-2 text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("wallet.history")}</p>
              {lines.length === 0 ? (
                <p className="text-sm text-zinc-500">{t("wallet.empty")}</p>
              ) : (
                <ul className="divide-y divide-zinc-100 text-sm dark:divide-zinc-800">
                  {lines.map((entry, i) => (
                    <li key={i} className="flex flex-wrap items-center gap-2 py-2">
                      {entry.stage && <Badge tone={STAGE_TONE[entry.stage]}>{t(`journey.${entry.stage}.title`)}</Badge>}
                      <span className="min-w-0 text-zinc-900 dark:text-zinc-100">
                        {entry.what ? t(`wallet.what.${entry.what}`) : t(`wallet.kind.${entry.kind}`)}
                        {entry.projectId && games[entry.projectId] && <span className="text-zinc-500"> · {games[entry.projectId]}</span>}
                        {entry.calls > 1 && <span className="text-zinc-500"> · {t("wallet.calls", { n: entry.calls })}</span>}
                      </span>
                      <span className="text-xs text-zinc-500">{new Date(entry.createdAt).toLocaleString(language, { dateStyle: "short", timeStyle: "short" })}</span>
                      <Credits usd={entry.amountUsd} sign className={`ml-auto ${entry.amountUsd >= 0 ? "text-emerald-700 dark:text-emerald-300" : "text-zinc-700 dark:text-zinc-300"}`} />
                      {entry.unpaidUsd > 0 && <span className="w-full text-xs text-amber-700 dark:text-amber-300">{t("wallet.unpaid", { amount: formatCredits(entry.unpaidUsd, language) })}</span>}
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
  const { t, language } = useLanguage();
  const credits = (amountUsd: number) => new Intl.NumberFormat(language).format(amountUsd * CREDITS_PER_USD);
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
            <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
              {topUps.amountsUsd.map((amount) => {
                const disabled = busy || !consent || topUps.frozen || amount > topUps.cap.perTopUpUsd || amount > left;
                return (
                  <button
                    key={amount}
                    type="button"
                    disabled={disabled}
                    onClick={() => void buy(amount)}
                    className={clsx(
                      "focus-ring flex h-20 flex-col items-center justify-center gap-1 rounded-xl border px-3 text-center transition-colors",
                      disabled
                        ? "cursor-not-allowed border-zinc-200 opacity-50 dark:border-zinc-800"
                        : "border-zinc-200 bg-white hover:border-indigo-400 hover:bg-indigo-50 dark:border-zinc-700 dark:bg-zinc-900 dark:hover:border-indigo-500/60 dark:hover:bg-indigo-500/10",
                    )}
                  >
                    <span className="inline-flex items-center gap-1.5 text-base font-semibold tabular-nums text-zinc-900 dark:text-zinc-100">
                      <CreditIcon className="h-4 w-4" />
                      {credits(amount)}
                    </span>
                    <span className="text-sm tabular-nums text-zinc-500 dark:text-zinc-400">{t("wallet.topup.price", { amount })}</span>
                  </button>
                );
              })}
            </div>
            <p className="text-xs text-zinc-500">{t("wallet.topup.cap", { per: topUps.cap.perTopUpUsd, window: topUps.cap.windowUsd, used: formatUsd(topUps.cap.usedUsd, language) })}</p>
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
                <input className="input mt-1 block w-28 tabular-nums" type="number" min={100} max={5000} step="100" value={Math.round(auto.thresholdUsd * CREDITS_PER_USD)} onChange={(e) => setAuto({ ...auto, thresholdUsd: Number(e.target.value) / CREDITS_PER_USD })} />
              </label>
              <label className="block">
                <span className="text-xs text-zinc-500">{t("wallet.auto.amount")}</span>
                <select className="input mt-1 block w-60" value={auto.amountUsd} onChange={(e) => setAuto({ ...auto, amountUsd: Number(e.target.value) })}>
                  {topUps.amountsUsd.filter((a) => a <= topUps.cap.perTopUpUsd).map((a) => (
                    <option key={a} value={a}>
                      {t("wallet.auto.option", { credits: credits(a), amount: a })}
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
  const amount = formatCredits(row.refundableUsd, language);
  const usd = formatUsd(row.refundableUsd, language);

  const refund = async () => {
    setBusy(true);
    setMessage(null);
    try {
      const done = await core.refundTopup(row.id);
      setMessage({ ok: true, text: t("wallet.refunds.done", { amount: formatUsd(done.refundUsd, language) }) });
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
      <span className="text-zinc-900 dark:text-zinc-100">{t("wallet.refunds.row", { amount: formatCredits(row.amountUsd, language), usd: formatUsd(row.amountUsd, language), date: date(row.createdAt) })}</span>
      {row.refund && (row.refund.status === "requested" || row.refund.status === "approved" || row.refundableUsd === 0) && (
        <span className="text-xs text-zinc-500">{t(`wallet.refunds.status.${row.refund.status}`, { amount: formatUsd(row.refund.amountUsd, language) })}</span>
      )}
      {row.refundableUsd > 0 &&
        (confirming ? (
          <span className="flex w-full flex-wrap items-center gap-2">
            <span className="text-xs text-zinc-600 dark:text-zinc-400">{t("wallet.refunds.confirm", { amount, usd })}</span>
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
              {t("wallet.refunds.button", { amount, usd })}
            </Button>
          </span>
        ))}
    </li>
  );
}
