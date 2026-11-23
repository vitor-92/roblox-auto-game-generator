import { Megaphone, Pause, Play } from "lucide-react";
import { useCallback, useEffect, useState, type FormEvent } from "react";
import { core, type AdsOverview } from "../core";
import type { MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader } from "../ui";
import { confirmed } from "../confirm";

/** Tomorrow at 00:00 UTC, so a new campaign can be reviewed before it serves. */
export function tomorrowUtc(now = new Date()): string {
  const d = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1));
  return d.toISOString().replace(".000Z", "Z");
}

/** Ad campaigns (F5.7): the creator's daily ceiling, their campaigns, and a new one created paused. */
export function AdsCard({ path }: { path: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [view, setView] = useState<AdsOverview | null>(null);
  const [ceiling, setCeiling] = useState("0");
  const [draft, setDraft] = useState({ name: "", budget: "5", days: "7", assets: "", payment: "ADS_CREDIT" });
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);

  const load = useCallback(() => {
    core.adsOverview(path).then(
      (next) => {
        setView(next);
        setCeiling(String(next.ceilingUsd));
      },
      (reason) => setMessage({ ok: false, text: errorText(reason) }),
    );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);
  useEffect(load, [load]);

  const run = async (action: () => Promise<void>) => {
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

  const create = async (event: FormEvent) => {
    event.preventDefault();
    const budget = Number(draft.budget);
    const days = Number(draft.days);
    const assets = draft.assets.split(/[\s,]+/).filter(Boolean).map(Number);
    if (!(await confirmed(t("ads.confirm", { name: draft.name, budget: budget.toFixed(2), days, total: (budget * days).toFixed(2) })))) return;
    void run(async () => {
      await core.adsCreate(path, { name: draft.name, dailyBudgetUsd: budget, days, creativeAssetIds: assets, startTime: tomorrowUtc(), paymentType: draft.payment });
      setMessage({ ok: true, text: t("ads.created") });
      load();
    });
  };

  return (
    <Card>
      <CardHeader title={t("ads.title")} description={t("ads.hint")} icon={Megaphone} />
      <CardBody className="space-y-4">
        <form
          className="flex flex-wrap items-end gap-2"
          onSubmit={(e) => {
            e.preventDefault();
            void run(async () => {
              await core.adsSetCeiling(path, Number(ceiling));
              setMessage({ ok: true, text: t("ads.ceilingSaved") });
              load();
            });
          }}
        >
          <label className="block">
            <span className="text-sm text-zinc-600 dark:text-zinc-400">{t("ads.ceiling")}</span>
            <input className="input mt-1 block w-32 tabular-nums" type="number" min={0} step="1" value={ceiling} onChange={(e) => setCeiling(e.target.value)} />
          </label>
          <Button type="submit" disabled={busy}>
            {t("ads.saveCeiling")}
          </Button>
        </form>
        {view?.problem && <p className="text-sm text-amber-700 dark:text-amber-300">{t(`ads.problem.${view.problem}` as MessageKey)}</p>}
        {view && view.campaigns.length > 0 && (
          <ul className="divide-y divide-zinc-100 text-sm dark:divide-zinc-800">
            {view.campaigns.map((c) => (
              <li key={c.id} className="flex flex-wrap items-center gap-2 py-2">
                <span className="mr-auto text-zinc-900 dark:text-zinc-100">{c.name}</span>
                <Badge tone={c.status === "ACTIVE" ? "green" : "neutral"}>{t(`ads.status.${c.status}` as MessageKey)}</Badge>
                <span className="text-xs text-zinc-500">{t(`ads.delivery.${c.delivery_status}` as MessageKey)}</span>
                <span className="tabular-nums text-zinc-500">{t("ads.perDay", { budget: c.daily_budget_usd.toFixed(2) })}</span>
                {c.status === "ACTIVE" ? (
                  <Button size="sm" icon={Pause} disabled={busy} onClick={() => void run(async () => { await core.adsSetStatus(path, c.id, false); load(); })}>
                    {t("ads.pause")}
                  </Button>
                ) : c.status === "PAUSED" ? (
                  <Button
                    size="sm"
                    icon={Play}
                    disabled={busy}
                    onClick={() => void confirmed(t("ads.resumeConfirm", { name: c.name, budget: c.daily_budget_usd.toFixed(2) })).then((yes) => { if (yes) void run(async () => { await core.adsSetStatus(path, c.id, true); load(); }); })}
                  >
                    {t("ads.resume")}
                  </Button>
                ) : null}
              </li>
            ))}
          </ul>
        )}
        <form className="grid gap-2 sm:grid-cols-2" onSubmit={(event) => void create(event)}>
          <label className="block sm:col-span-2">
            <span className="text-sm text-zinc-600 dark:text-zinc-400">{t("ads.name")}</span>
            <input className="input mt-1 w-full" required maxLength={100} value={draft.name} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
          </label>
          <label className="block">
            <span className="text-sm text-zinc-600 dark:text-zinc-400">{t("ads.budget")}</span>
            <input className="input mt-1 w-full tabular-nums" type="number" min={1} step="1" value={draft.budget} onChange={(e) => setDraft({ ...draft, budget: e.target.value })} />
          </label>
          <label className="block">
            <span className="text-sm text-zinc-600 dark:text-zinc-400">{t("ads.days")}</span>
            <input className="input mt-1 w-full tabular-nums" type="number" min={1} max={365} value={draft.days} onChange={(e) => setDraft({ ...draft, days: e.target.value })} />
          </label>
          <label className="block">
            <span className="text-sm text-zinc-600 dark:text-zinc-400">{t("ads.assets")}</span>
            <input className="input mt-1 w-full font-mono" required value={draft.assets} onChange={(e) => setDraft({ ...draft, assets: e.target.value })} />
          </label>
          <label className="block">
            <span className="text-sm text-zinc-600 dark:text-zinc-400">{t("ads.payment")}</span>
            <select className="input mt-1 w-full" value={draft.payment} onChange={(e) => setDraft({ ...draft, payment: e.target.value })}>
              <option value="ADS_CREDIT">{t("ads.payment.credit")}</option>
              <option value="CREDIT_CARD">{t("ads.payment.card")}</option>
            </select>
          </label>
          <div className="sm:col-span-2">
            <Button type="submit" variant="primary" icon={Megaphone} disabled={busy || !view || view.ceilingUsd <= 0}>
              {t("ads.create")}
            </Button>
            {view && view.ceilingUsd <= 0 && <p className="mt-1 text-xs text-zinc-500">{t("ads.needsCeiling")}</p>}
          </div>
        </form>
        <p className="text-xs text-zinc-500">{t("ads.measure")}</p>
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}
