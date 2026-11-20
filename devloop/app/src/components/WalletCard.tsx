import { Wallet } from "lucide-react";
import { useEffect, useState } from "react";
import { core, type WalletSummary } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Card, CardBody, CardHeader, Skeleton } from "../ui";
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
