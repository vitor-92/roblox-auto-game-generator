import { useEffect, useState } from "react";
import { api } from "../api";
import { useErrorText, useLanguage } from "../language";

type Overview = Awaited<ReturnType<typeof api.adminOverview>>;

const usd = (n: number) => `US$ ${n.toFixed(2)}`;

/** Operators only (F6.1): accounts, sessions, AI cost, what the wallet charged, margin, failures. */
export function Admin() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [data, setData] = useState<Overview | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api.adminOverview().then(setData, (reason) => setError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  if (!data) return <section className="mx-auto max-w-5xl px-4 py-16 sm:px-6">{error ? <p className="text-red-600">{error}</p> : <div className="card h-40 animate-pulse" />}</section>;

  const cards: [string, string][] = [
    [t("admin.accounts"), `${data.accounts.total} (${t("admin.new", { n: data.accounts.new })})`],
    [t("admin.paying"), String(data.accounts.paying)],
    [t("admin.sessions"), `${data.totals.sessions} (${t("admin.failed", { n: data.totals.failed })})`],
    [t("admin.cost"), usd(data.totals.costUsd)],
    [t("admin.charged"), usd(data.totals.chargedUsd)],
    [t("admin.margin"), usd(data.totals.marginUsd)],
  ];

  return (
    <section className="mx-auto max-w-5xl space-y-6 px-4 py-16 sm:px-6">
      <div>
        <h1 className="text-3xl font-bold text-zinc-900 dark:text-zinc-50">{t("admin.title")}</h1>
        <p className="text-zinc-500">{t("admin.hint", { days: data.days })}</p>
      </div>
      <div className="grid gap-4 sm:grid-cols-3">
        {cards.map(([label, value]) => (
          <div key={label} className="card p-4">
            <p className="text-sm text-zinc-500">{label}</p>
            <p className="text-xl font-semibold tabular-nums text-zinc-900 dark:text-zinc-50">{value}</p>
          </div>
        ))}
      </div>
      <div className="card overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="text-left text-zinc-500">
            <tr>
              {[t("admin.day"), t("admin.sessions"), t("admin.failedShort"), t("admin.ideas"), t("admin.cost"), t("admin.charged"), t("admin.margin")].map((h) => (
                <th key={h} className="px-3 py-2 font-medium">
                  {h}
                </th>
              ))}
            </tr>
          </thead>
          <tbody className="divide-y divide-zinc-100 tabular-nums dark:divide-zinc-800">
            {[...data.perDay].reverse().map((row) => (
              <tr key={row.day}>
                <td className="px-3 py-1.5">{row.day}</td>
                <td className="px-3 py-1.5">{row.sessions}</td>
                <td className="px-3 py-1.5">{row.failed}</td>
                <td className="px-3 py-1.5">{row.ideas}</td>
                <td className="px-3 py-1.5">{usd(row.costUsd)}</td>
                <td className="px-3 py-1.5">{usd(row.chargedUsd)}</td>
                <td className="px-3 py-1.5">{usd(row.marginUsd)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <div className="grid gap-4 sm:grid-cols-2">
        <div className="card space-y-1 p-4 text-sm">
          <p className="font-semibold text-zinc-900 dark:text-zinc-50">{t("admin.guard")}</p>
          {data.guard.length === 0 ? <p className="text-zinc-500">{t("admin.none")}</p> : data.guard.map((g) => <p key={g.kind}>{`${g.kind}: ${g.n}`}</p>)}
          <p className="pt-2 text-zinc-500">{t("admin.unpaid", { usd: usd(data.totals.unpaidUsd) })}</p>
          <p className="text-zinc-500">{t("admin.blocked", { n: data.accounts.blocked })}</p>
        </div>
        <div className="card space-y-1 p-4 text-sm">
          <p className="font-semibold text-zinc-900 dark:text-zinc-50">{t("admin.top")}</p>
          {data.topAccounts.length === 0 ? <p className="text-zinc-500">{t("admin.none")}</p> : data.topAccounts.map((a) => <p key={a.account} className="font-mono">{`${a.account}…  ${usd(a.usd)}`}</p>)}
        </div>
      </div>
    </section>
  );
}
