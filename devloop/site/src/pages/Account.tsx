import { LogOut, Monitor } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { api, ApiError, signedIn } from "../api";
import type { MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { PLANS } from "./Pricing";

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

  if (!state) return <section className="mx-auto max-w-3xl px-4 py-16 sm:px-6">{message ? <p className="text-red-600">{message.text}</p> : <div className="card h-40 animate-pulse" />}</section>;

  const { me, billing, wallet } = state;
  const status = billing?.status ?? "free";
  const paid = billing && billing.plan !== "free" && status !== "canceled";
  const beta = billing?.enforced === false;

  return (
    <section className="mx-auto max-w-3xl space-y-6 px-4 py-16 sm:px-6">
      <div className="flex flex-wrap items-center gap-3">
        <div className="mr-auto">
          <h1 className="text-3xl font-bold text-zinc-900 dark:text-zinc-50">{t("account.title")}</h1>
          <p className="text-zinc-500">{me.email}</p>
        </div>
        <button className="btn-secondary" onClick={() => void act(async () => { await api.signOut(); window.location.hash = "#/"; })}>
          <LogOut className="h-4 w-4" />
          {t("account.signout")}
        </button>
      </div>

      {beta && <p className="rounded-lg bg-brand-yellow/20 px-4 py-3 text-sm text-amber-900 ring-1 ring-brand-yellow/60 dark:text-brand-yellow">{t("account.beta")}</p>}

      <div className="grid gap-6 sm:grid-cols-2">
        <div className="card space-y-2 p-6">
          <p className="text-sm text-zinc-500">{t("account.plan")}</p>
          <p className="text-2xl font-semibold capitalize text-zinc-900 dark:text-zinc-50">{billing?.plan ?? "free"}</p>
          <p className="text-sm text-zinc-600 dark:text-zinc-400">{t(`account.status.${status}` as MessageKey)}</p>
          {billing?.periodEnd && <p className="text-xs text-zinc-500">{t("account.renews", { date: new Date(billing.periodEnd).toLocaleDateString(language, { dateStyle: "medium" }) })}</p>}
        </div>
        <div className="card space-y-2 p-6">
          <p className="text-sm text-zinc-500">{t("account.balance")}</p>
          <p className="text-2xl font-semibold text-zinc-900 dark:text-zinc-50">US$ {(wallet?.balanceUsd ?? 0).toFixed(2)}</p>
        </div>
      </div>

      {!beta && (
        <div className="card flex flex-wrap gap-3 p-6">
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
        </div>
      )}

      <div className="card space-y-3 p-6">
        <p className="font-semibold text-zinc-900 dark:text-zinc-50">{t("account.computers", { n: me.devices.length })}</p>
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
      </div>
      {me.admin && (
        <a href="#/admin" className="btn-secondary">
          {t("admin.title")}
        </a>
      )}
      {message && <p className={message.ok ? "text-emerald-700 dark:text-emerald-300" : "text-red-600 dark:text-red-400"}>{message.text}</p>}
    </section>
  );
}
