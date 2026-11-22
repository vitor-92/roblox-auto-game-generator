import { CalendarDays, Megaphone, ShieldAlert, TriangleAlert } from "lucide-react";
import { useEffect, useState } from "react";
import { api } from "../api";
import { useErrorText, useLanguage } from "../language";
import { Callout, Card, CardBody, CardHeader, Page, PageHeader, Skeleton, Stat } from "../ui";

type Overview = Awaited<ReturnType<typeof api.adminOverview>>;
type SourceRow = NonNullable<Overview["sources"]>[number];

const usd = (n: number) => `US$ ${n.toFixed(2)}`;

/** Share of visits that turned into the next step, or a dash without visits. */
export function rate(part: number, visits: number): string {
  if (!visits) return "–";
  return `${Math.round((part / visits) * 1000) / 10}%`;
}

/** Operators only (F6.1): accounts, sessions, AI cost, what the wallet charged, margin, failures, and where sign-ups come from (U4). */
export function Admin() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [data, setData] = useState<Overview | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api.adminOverview().then(setData, (reason) => setError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  if (!data)
    return (
      <Page>
        {error ? <p className="text-red-600">{error}</p> : <Skeleton className="h-40" />}
      </Page>
    );

  const cards: [string, string][] = [
    [t("admin.accounts"), `${data.accounts.total} (${t("admin.new", { n: data.accounts.new })})`],
    [t("admin.paying"), String(data.accounts.paying)],
    [t("admin.sessions"), `${data.totals.sessions} (${t("admin.failed", { n: data.totals.failed })})`],
    [t("admin.cost"), usd(data.totals.costUsd)],
    [t("admin.charged"), usd(data.totals.chargedUsd)],
    [t("admin.margin"), usd(data.totals.marginUsd)],
  ];
  const sources: SourceRow[] = data.sources ?? [];

  return (
    <Page>
      <PageHeader eyebrow={t("admin.eyebrow")} title={t("admin.title")} description={t("admin.hint", { days: data.days })} />
      {data.market?.stale && (
        <Callout tone="amber" icon={TriangleAlert}>
          {t("admin.marketStale", { days: data.market.days ?? "?", date: data.market.updated ?? "?" })}
        </Callout>
      )}
      <div className="grid gap-4 sm:grid-cols-3">
        {cards.map(([label, value]) => (
          <Stat key={label} label={label} value={value} />
        ))}
      </div>

      <Card>
        <CardHeader title={t("admin.sources.title")} description={t("admin.sources.hint")} icon={Megaphone} />
        {sources.length === 0 ? (
          <CardBody>
            <p className="text-sm text-zinc-500">{t("admin.sources.none")}</p>
          </CardBody>
        ) : (
          <Table
            head={[t("admin.sources.source"), t("admin.sources.visits"), t("admin.sources.waitlist"), t("admin.sources.accounts"), t("admin.sources.paying"), t("admin.sources.toWaitlist"), t("admin.sources.toAccount")]}
            rows={sources.map((s) => [s.source, s.visits, s.waitlist, s.accounts, s.paying, rate(s.waitlist, s.visits), rate(s.accounts, s.visits)])}
          />
        )}
      </Card>

      <Card>
        <CardHeader title={t("admin.days")} icon={CalendarDays} />
        <Table
          head={[t("admin.day"), t("admin.sessions"), t("admin.failedShort"), t("admin.ideas"), t("admin.cost"), t("admin.charged"), t("admin.margin")]}
          rows={[...data.perDay].reverse().map((row) => [row.day, row.sessions, row.failed, row.ideas, usd(row.costUsd), usd(row.chargedUsd), usd(row.marginUsd)])}
        />
      </Card>

      <div className="grid gap-4 sm:grid-cols-2">
        <Card>
          <CardHeader title={t("admin.other")} icon={ShieldAlert} />
          <CardBody className="space-y-1 text-sm">
            <p className="font-medium text-zinc-900 dark:text-zinc-50">{t("admin.guard")}</p>
            {data.guard.length === 0 ? <p className="text-zinc-500">{t("admin.none")}</p> : data.guard.map((g) => <p key={g.kind}>{`${g.kind}: ${g.n}`}</p>)}
            <p className="pt-2 text-zinc-500">{t("admin.unpaid", { usd: usd(data.totals.unpaidUsd) })}</p>
            <p className="text-zinc-500">{t("admin.blocked", { n: data.accounts.blocked })}</p>
          </CardBody>
        </Card>
        <Card>
          <CardHeader title={t("admin.top")} icon={CalendarDays} />
          <CardBody className="space-y-1 text-sm">
            {data.topAccounts.length === 0 ? <p className="text-zinc-500">{t("admin.none")}</p> : data.topAccounts.map((a) => <p key={a.account} className="font-mono">{`${a.account}…  ${usd(a.usd)}`}</p>)}
          </CardBody>
        </Card>
      </div>
    </Page>
  );
}

function Table({ head, rows }: { head: string[]; rows: (string | number)[][] }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead className="text-left text-zinc-500">
          <tr>
            {head.map((h) => (
              <th key={h} className="whitespace-nowrap px-5 py-2.5 font-medium">
                {h}
              </th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y divide-zinc-100 tabular-nums dark:divide-zinc-800">
          {rows.map((row) => (
            <tr key={String(row[0])}>
              {row.map((cell, i) => (
                <td key={i} className="whitespace-nowrap px-5 py-2">
                  {cell}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
