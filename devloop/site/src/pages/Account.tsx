import { CreditCard, LogOut, Monitor, ShieldCheck } from "lucide-react";
import creditIcon from "../assets/credit.png";
import { useCallback, useEffect, useState } from "react";
import { api, ApiError, signedIn } from "../api";
import type { MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { justPaid } from "../paddle";
import { PLANS } from "./Pricing";
import { Badge, Callout, Card, CardBody, CardHeader, Page, PageHeader, Skeleton, Stat } from "../ui";

type State = {
  me: Awaited<ReturnType<typeof api.me>>;
  billing: Awaited<ReturnType<typeof api.billing>> | null;
  wallet: Awaited<ReturnType<typeof api.wallet>> | null;
};

/** The account area: plan, credits, computers, subscribe and cancel. */
export function Account() {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [state, setState] = useState<State | null>(null);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      const me = await api.me();
      const [billing, wallet] = await Promise.all([api.billing().catch(() => null), api.wallet().catch(() => null)]);
      setState({ me, billing, wallet });
    } catch (reason) {
      if (reason instanceof ApiError && reason.status === 401) window.location.hash = "#/signin";
      else setMessage({ ok: false, text: errorText(reason) });
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    if (!signedIn()) window.location.hash = "#/signin";
    else void load();
  }, [load]);

  // Right after paying, Paddle's notice can take a few seconds: look again every 3 s for 30 s.
  useEffect(() => {
    if (!justPaid()) return;
    let tries = 0;
    const timer = setInterval(() => {
      tries += 1;
      void load();
      if (tries >= 10) clearInterval(timer);
    }, 3000);
    return () => clearInterval(timer);
  }, [load]);

  const act = async (action: () => Promise<void>) => {
    setBusy(true);
    setMessage(null);
    try {
      await action();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  if (!state)
    return (
      <Page width="medium">
        {message ? <p className="text-red-600">{message.text}</p> : <Skeleton className="h-40" />}
      </Page>
    );

  const { me, billing, wallet } = state;
  const status = billing?.status ?? "free";
  const paid = billing && billing.plan !== "free" && status !== "canceled";
  const beta = billing?.enforced === false;

  return (
    <Page width="medium">
      <PageHeader
        eyebrow={t("account.eyebrow")}
        title={t("account.title")}
        description={me.email}
        actions={
          <button className="btn-secondary" onClick={() => void act(async () => { await api.signOut(); window.location.hash = "#/"; })}>
            <LogOut className="h-4 w-4" />
            {t("account.signout")}
          </button>
        }
      />

      {beta && <Callout tone="amber">{t("account.beta")}</Callout>}

      <div className="grid gap-4 sm:grid-cols-2">
        <Stat
          label={t("account.plan")}
          value={<span className="capitalize">{billing?.plan ?? "free"}</span>}
          hint={
            <>
              {t(`account.status.${status}` as MessageKey)}
              {billing?.periodEnd && ` · ${t("account.renews", { date: new Date(billing.periodEnd).toLocaleDateString(language, { dateStyle: "medium" }) })}`}
            </>
          }
        />
        <Stat
          label={t("account.balance")}
          value={
            <span className="inline-flex items-center gap-2">
              <img src={creditIcon} alt="" className="h-7 w-7" />
              {new Intl.NumberFormat(language).format(Math.round((wallet?.balanceUsd ?? 0) * 100))}
            </span>
          }
        />
      </div>

      {!beta && (
        <Card>
          <CardHeader title={t("account.plan")} icon={CreditCard} />
          <CardBody className="flex flex-wrap gap-3">
          {!paid &&
            PLANS.filter((p) => p.id !== "free").map((plan) => (
              <button key={plan.id} className="btn-primary" disabled={busy} onClick={() => void act(async () => { window.location.href = (await api.checkout(plan.id)).url; })}>
                {t("account.subscribe", { plan: t(`pricing.${plan.id}` as MessageKey) })}
              </button>
            ))}
          {paid && (
            <button
              className="btn-secondary"
              disabled={busy}
              onClick={() =>
                window.confirm(t("account.cancelConfirm")) &&
                void act(async () => {
                  await api.cancel();
                  setMessage({ ok: true, text: t("account.cancelled") });
                })
              }
            >
              {t("account.cancel")}
            </button>
          )}
          </CardBody>
        </Card>
      )}

      <Card>
        <CardHeader title={t("account.computers", { n: me.devices.length })} description={t("account.devicesHint")} icon={Monitor} />
        <CardBody>
        {me.devices.length === 0 ? (
          <p className="text-sm text-zinc-500">{t("account.none")}</p>
        ) : (
          <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
            {me.devices.map((device) => (
              <li key={device.id} className="flex items-center gap-3 py-2">
                <Monitor className="h-4 w-4 text-zinc-400" />
                <span className="mr-auto text-zinc-800 dark:text-zinc-200">{device.name}</span>
                <button className="text-sm text-red-600 hover:underline dark:text-red-400" disabled={busy} onClick={() => void act(async () => { await api.removeDevice(device.id); await load(); })}>
                  {t("account.remove")}
                </button>
              </li>
            ))}
          </ul>
        )}
        </CardBody>
      </Card>
      {me.admin && (
        <a href="#/admin" className="btn-secondary">
          <ShieldCheck className="h-4 w-4" />
          {t("admin.title")}
          <Badge tone="brand">{t("admin.eyebrow")}</Badge>
        </a>
      )}
      {message && <p className={message.ok ? "text-emerald-700 dark:text-emerald-300" : "text-red-600 dark:text-red-400"}>{message.text}</p>}
    </Page>
  );
}
