import { Activity, Copy, Download, ExternalLink, KeyRound, Trash2 } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type TelemetryGame } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader } from "../ui";
import { Term } from "./Term";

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

  // The Secret's domain and the experience's Secrets page, for the steps.
  const [host, setHost] = useState("");
  const [universe, setUniverse] = useState<number | null>(null);
  useEffect(() => {
    core.serverHost().then(setHost, () => undefined);
    core.projectSettings(path).then((s) => setUniverse(s.universeId), () => undefined);
  }, [path]);
  const copy = (text: string) => void navigator.clipboard.writeText(text).then(() => setMessage({ ok: true, text: t("telemetry.copied") }));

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
      <CardHeader title={<Term id="telemetry">{t("telemetry.title")}</Term>} description={t("telemetry.hint")} icon={Activity} />
      <CardBody className="space-y-4">
        {active ? (
          <div className="flex flex-wrap items-center gap-2 text-sm">
            <Badge tone="green">{t("telemetry.on")}</Badge>
            <span className="font-mono text-xs text-zinc-500">{game.tokenHint}</span>
            <span className="text-zinc-600 dark:text-zinc-400">{game.lastDay ? t("telemetry.lastDay", { day: game.lastDay }) : t("telemetry.noData")}</span>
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
            <ol className="list-decimal space-y-3 pl-5 text-amber-900 dark:text-amber-200">
              <li className="space-y-1.5">
                <p>
                  {t("telemetry.guide.open")} <Term id="secret">{t("glossary.secret.term")}</Term>
                </p>
                {universe && (
                  <Button size="sm" icon={ExternalLink} onClick={() => void core.openCreatorHub(`https://create.roblox.com/dashboard/creations/experiences/${universe}/secrets`)}>
                    {t("telemetry.guide.openButton")}
                  </Button>
                )}
              </li>
              <li className="space-y-1.5">
                <p>{t("telemetry.guide.fill")}</p>
                <dl className="grid grid-cols-[auto_1fr_auto] items-center gap-x-3 gap-y-1.5 text-xs">
                  {[
                    { label: t("telemetry.guide.name"), value: "pilotblox_telemetry" },
                    { label: t("telemetry.guide.secret"), value: token },
                    { label: t("telemetry.guide.domain"), value: host },
                  ].map((row) => (
                    <div key={row.label} className="contents">
                      <dt className="font-medium">{row.label}</dt>
                      <dd className="min-w-0 truncate rounded bg-white px-2 py-1 font-mono dark:bg-zinc-900">{row.value}</dd>
                      <dd>
                        <Button size="sm" variant="ghost" icon={Copy} onClick={() => copy(row.value)}>
                          {t("telemetry.copy")}
                        </Button>
                      </dd>
                    </div>
                  ))}
                </dl>
              </li>
              <li>{t("telemetry.guide.install")}</li>
              <li>{t("telemetry.guide.publish")}</li>
            </ol>
            <p className="text-xs text-amber-800/80 dark:text-amber-200/70">{t("telemetry.guide.studio")}</p>
          </div>
        )}
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}
