import clsx from "clsx";
import { KeyRound, Rocket } from "lucide-react";
import { useEffect, useState } from "react";
import { core } from "../../core";
import { rememberPublished } from "../../journey";
import { useErrorText, useLanguage } from "../../language";
import { settingsHref } from "../../routes";
import { Term } from "../../components/Term";
import { Button, Callout, Card, CardBody, CardHeader, LinkButton } from "../../ui";
import { ConnectGuide } from "./ConnectGuide";
import { confirmed } from "../../confirm";
import { noteLivePublish } from "../../boardRunner";

function idText(value: number | null): string {
  return value === null ? "" : String(value);
}

function parseId(text: string): number | null {
  const trimmed = text.trim();
  return /^\d{1,19}$/.test(trimmed) ? Number(trimmed) : null;
}

function RobloxCard({ path, onPublished, refresh }: { path: string; onPublished: () => void; refresh: number }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [universe, setUniverse] = useState("");
  const [place, setPlace] = useState("");
  const [saved, setSaved] = useState<{ universeId: number | null; placeId: number | null } | null>(null);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<{ ok: boolean; text: string } | null>(null);

  useEffect(() => {
    core.projectSettings(path).then(
      (settings) => {
        setSaved(settings);
        setUniverse(idText(settings.universeId));
        setPlace(idText(settings.placeId));
      },
      (reason) => setNotice({ ok: false, text: errorText(reason) }),
    );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, refresh]);

  const dirty = idText(saved?.universeId ?? null) !== universe.trim() || idText(saved?.placeId ?? null) !== place.trim();
  const valid = parseId(universe) !== null && parseId(place) !== null;

  const saveIds = async () => {
    setNotice(null);
    try {
      setSaved(await core.saveProjectSettings(path, { universeId: parseId(universe), placeId: parseId(place) }));
      onPublished();
    } catch (reason) {
      setNotice({ ok: false, text: errorText(reason) });
    }
  };

  const publish = async (live: boolean) => {
    const placeId = saved?.placeId ?? null;
    if (live && (placeId === null || !(await confirmed(t("roblox.liveConfirm", { place: placeId }))))) return;
    setBusy(true);
    setNotice(null);
    try {
      const done = await core.publish(path, live, live ? placeId : null);
      rememberPublished(path, done.version_number);
      if (done.live) await noteLivePublish(path).catch(() => undefined);
      onPublished();
      setNotice({ ok: true, text: t(done.live ? "roblox.publishedLive" : "roblox.published", { version: done.version_number }) });
    } catch (reason) {
      setNotice({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader title={t("roblox.title")} description={t("roblox.hint")} icon={Rocket} />
      <CardBody className="space-y-4">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <label className="block">
            <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">
              <Term id="ids">{t("roblox.universe")}</Term>
            </span>
            <input className="input mt-1 w-full font-mono" inputMode="numeric" value={universe} onChange={(e) => setUniverse(e.target.value)} />
          </label>
          <label className="block">
            <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">
              <Term id="place">{t("roblox.place")}</Term>
            </span>
            <input className="input mt-1 w-full font-mono" inputMode="numeric" value={place} onChange={(e) => setPlace(e.target.value)} />
          </label>
        </div>
        <div className="flex flex-wrap gap-2">
          {dirty && (
            <Button onClick={() => void saveIds()} disabled={!valid}>
              {t("roblox.saveIds")}
            </Button>
          )}
          <Button variant="primary" icon={Rocket} onClick={() => void publish(false)} disabled={busy || dirty || !valid}>
            {busy ? t("roblox.publishing") : t("roblox.publishSaved")}
          </Button>
          <Button variant="ghost" onClick={() => void publish(true)} disabled={busy || dirty || !valid}>
            {t("roblox.publishLive")}
          </Button>
        </div>
        {notice && <p className={clsx("text-sm", notice.ok ? "text-emerald-700 dark:text-emerald-400" : "text-red-600 dark:text-red-400")}>{notice.text}</p>}
      </CardBody>
    </Card>
  );
}

/** Step 3: tell PilotBlox which experience this is and send versions to Roblox. */
export function PublishStage({ path, keySaved, idsSet, onChanged }: { path: string; keySaved: boolean; idsSet: boolean; onChanged: () => void }) {
  const { t } = useLanguage();
  const [refresh, setRefresh] = useState(0);
  return (
    <div className="space-y-6">
      {(!idsSet || !keySaved) && (
        <ConnectGuide
          path={path}
          idsSet={idsSet}
          keySaved={keySaved}
          onConnected={() => {
            setRefresh((n) => n + 1);
            onChanged();
          }}
        />
      )}
      {idsSet && !keySaved && (
        <Callout tone="amber" icon={KeyRound} action={<LinkButton href={settingsHref("key")}>{t("setup.key.action")}</LinkButton>}>
          {t("journey.publish.needsKey")}
        </Callout>
      )}
      <RobloxCard path={path} onPublished={onChanged} refresh={refresh} />
    </div>
  );
}
