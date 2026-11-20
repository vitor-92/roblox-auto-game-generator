import clsx from "clsx";
import { KeyRound, Rocket } from "lucide-react";
import { useEffect, useState } from "react";
import { core } from "../../core";
import { rememberPublished } from "../../journey";
import { useErrorText, useLanguage } from "../../language";
import { settingsHref } from "../../routes";
import { Button, Callout, Card, CardBody, CardHeader, LinkButton } from "../../ui";

function idText(value: number | null): string {
  return value === null ? "" : String(value);
}

function parseId(text: string): number | null {
  const trimmed = text.trim();
  return /^\d{1,19}$/.test(trimmed) ? Number(trimmed) : null;
}

function RobloxCard({ path, onPublished }: { path: string; onPublished: () => void }) {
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
  }, [path]);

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
    if (live && (placeId === null || !window.confirm(t("roblox.liveConfirm", { place: placeId })))) return;
    setBusy(true);
    setNotice(null);
    try {
      const done = await core.publish(path, live, live ? placeId : null);
      rememberPublished(path, done.version_number);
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
            <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("roblox.universe")}</span>
            <input className="input mt-1 w-full font-mono" inputMode="numeric" value={universe} onChange={(e) => setUniverse(e.target.value)} />
          </label>
          <label className="block">
            <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("roblox.place")}</span>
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
export function PublishStage({ path, keySaved, onChanged }: { path: string; keySaved: boolean; onChanged: () => void }) {
  const { t } = useLanguage();
  return (
    <div className="space-y-6">
      {!keySaved && (
        <Callout tone="amber" icon={KeyRound} action={<LinkButton href={settingsHref("key")}>{t("setup.key.action")}</LinkButton>}>
          {t("journey.publish.needsKey")}
        </Callout>
      )}
      <RobloxCard path={path} onPublished={onChanged} />
    </div>
  );
}
