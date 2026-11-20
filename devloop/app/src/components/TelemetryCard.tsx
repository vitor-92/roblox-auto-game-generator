import { Activity, BarChart3, Copy, Download, KeyRound, Trash2 } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type TelemetryGame } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader } from "../ui";

/** The game's telemetry token (created, replaced, revoked) and the kit install. */
export function TelemetryCard({ path, onChanged }: { path: string; onChanged: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [game, setGame] = useState<TelemetryGame | null>(null);
  const [token, setToken] = useState<string | null>(null);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [confirmRevoke, setConfirmRevoke] = useState(false);

  const load = useCallback(async () => {
    try {
      const [id, list] = await Promise.all([core.projectId(path), core.telemetryList()]);
      setGame(list.games.find((g) => g.projectId === id) ?? null);
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  useEffect(() => {
    void load();
  }, [load]);

  const run = async (action: () => Promise<string | void>) => {
    setBusy(true);
    setMessage(null);
    try {
      const text = await action();
      if (text) setMessage({ ok: true, text });
      await load();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
      setConfirmRevoke(false);
    }
  };

  const active = game && !game.revoked;

  return (
    <Card>
      <CardHeader title={t("telemetry.title")} description={t("telemetry.hint")} icon={Activity} />
      <CardBody className="space-y-4">
        {active ? (
          <div className="flex flex-wrap items-center gap-2 text-sm">
            <Badge tone="green">{t("telemetry.on")}</Badge>
            <span className="font-mono text-xs text-zinc-500">{game.tokenHint}</span>
            <span className="text-zinc-600 dark:text-zinc-400">{game.lastDay ? t("telemetry.lastDay", { day: game.lastDay }) : t("telemetry.noData")}</span>
            <a href={`#/dashboard/${encodeURIComponent(path)}`} className="focus-ring ml-auto inline-flex items-center gap-1 text-sm font-medium text-indigo-600 hover:underline dark:text-indigo-400">
              <BarChart3 className="h-4 w-4" />
              {t("telemetry.dashboard")}
            </a>
          </div>
        ) : (
          <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("telemetry.off")}</p>
        )}

        <div className="flex flex-wrap gap-2">
          <Button variant={active ? "secondary" : "primary"} icon={KeyRound} disabled={busy} onClick={() => void run(async () => setToken((await core.telemetryCreate(path)).token))}>
            {active ? t("telemetry.newToken") : t("telemetry.create")}
          </Button>
          {active && (
            <Button icon={Download} disabled={busy} onClick={() => void run(async () => {
              const result = await core.telemetryInstall(game.id);
              onChanged();
              return t("telemetry.installed", { files: result.files.length });
            })}>
              {t("telemetry.install")}
            </Button>
          )}
          {active &&
            (confirmRevoke ? (
              <>
                <Button variant="primary" disabled={busy} onClick={() => void run(async () => {
                  await core.telemetryRevoke(game.id);
                  setToken(null);
                  return t("telemetry.revoked");
                })}>
                  {t("telemetry.revokeConfirm")}
                </Button>
                <Button variant="ghost" onClick={() => setConfirmRevoke(false)}>
                  {t("common.cancel")}
                </Button>
              </>
            ) : (
              <Button variant="ghost" icon={Trash2} disabled={busy} onClick={() => setConfirmRevoke(true)}>
                {t("telemetry.revoke")}
              </Button>
            ))}
        </div>

        {token && (
          <div className="space-y-2 rounded-lg border border-amber-200 bg-amber-50 p-3 text-sm dark:border-amber-500/30 dark:bg-amber-500/10">
            <p className="font-medium text-amber-900 dark:text-amber-200">{t("telemetry.tokenOnce")}</p>
            <div className="flex items-center gap-2">
              <code className="min-w-0 flex-1 truncate rounded bg-white px-2 py-1 font-mono text-xs dark:bg-zinc-900">{token}</code>
              <Button size="sm" icon={Copy} onClick={() => void navigator.clipboard.writeText(token).then(() => setMessage({ ok: true, text: t("telemetry.copied") }))}>
                {t("telemetry.copy")}
              </Button>
            </div>
            <ol className="list-decimal space-y-1 pl-5 text-amber-900 dark:text-amber-200">
              <li>{t("telemetry.step1")}</li>
              <li>{t("telemetry.step2")}</li>
              <li>{t("telemetry.step3")}</li>
            </ol>
          </div>
        )}
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}
