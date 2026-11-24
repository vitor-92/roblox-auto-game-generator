import clsx from "clsx";
import { Check, ExternalLink, Link2, Loader2, MonitorPlay, Plus, Search } from "lucide-react";
import { useEffect, useState, type FormEvent, type ReactNode } from "react";
import { KeyGuide } from "../../components/KeyGuide";
import { useRobloxStatus } from "../../components/RobloxSignIn";
import { Term } from "../../components/Term";
import { core, type Experience } from "../../core";
import { useErrorText, useLanguage } from "../../language";
import { settingsHref } from "../../routes";
import { Button, Card, CardBody, CardHeader, LinkButton } from "../../ui";

const CREATIONS_URL = "https://create.roblox.com/dashboard/creations";

function Step({ n, done, title, children }: { n: number; done: boolean; title: ReactNode; children: ReactNode }) {
  return (
    <li className="flex gap-4">
      <span className={clsx("flex h-8 w-8 shrink-0 items-center justify-center rounded-full text-sm font-semibold", done ? "bg-emerald-500 text-white" : "bg-indigo-50 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-300")}>
        {done ? <Check className="h-4 w-4" strokeWidth={3} /> : n}
      </span>
      <div className="min-w-0 flex-1 pb-6">
        <h3 className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">{title}</h3>
        <div className="mt-1.5 space-y-3 text-sm text-zinc-600 dark:text-zinc-400">{children}</div>
      </div>
    </li>
  );
}

/**
 * Paste the experience's link: PilotBlox finds its ids and saves them in the
 * game's `pilotblox.json`. Used by Publish and by the Studio steps of Test.
 */
export function ExperienceLinkForm({ path, onConnected }: { path: string; onConnected: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [link, setLink] = useState("");
  const [found, setFound] = useState<Experience | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState(false);

  const look = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    setFound(null);
    try {
      setFound(await core.resolveExperience(link));
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const use = async () => {
    if (!found) return;
    try {
      const current = await core.projectSettings(path);
      await core.saveProjectSettings(path, { ...current, universeId: found.universeId, placeId: found.placeId });
      setDone(true);
      onConnected();
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  return (
    <>
      <form className="flex flex-col gap-2 sm:flex-row" onSubmit={look}>
        <input className="input flex-1 font-mono text-xs" placeholder={t("connect.link.placeholder")} value={link} onChange={(e) => setLink(e.target.value)} />
        <Button type="submit" icon={busy ? Loader2 : Search} disabled={busy || !link.trim()}>
          {t("connect.link.find")}
        </Button>
      </form>
      {found && (
        <div className="flex flex-wrap items-center gap-3 rounded-lg bg-emerald-50 px-3 py-2 text-emerald-900 dark:bg-emerald-500/10 dark:text-emerald-100">
          <span className="min-w-0 flex-1">
            <span className="font-medium">{found.name ?? t("connect.link.unnamed")}</span>
            <span className="ml-2 font-mono text-xs opacity-70">{t("connect.link.ids", { universe: found.universeId, place: found.placeId })}</span>
          </span>
          {!done && (
            <Button size="sm" variant="primary" icon={Check} onClick={() => void use()}>
              {t("connect.link.use")}
            </Button>
          )}
        </div>
      )}
      {done && <p className="text-emerald-700 dark:text-emerald-400">{t("connect.link.saved")}</p>}
      {error && <p className="text-red-600 dark:text-red-400">{error}</p>}
    </>
  );
}

/** With the creator signed in to Roblox: names and creates a private experience and links the game to it. */
export function CreateExperience({ path, onConnected }: { path: string; onConnected: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [name, setName] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [made, setMade] = useState(false);

  useEffect(() => {
    // The game's name from its page text, or the name it was created with ("Critter Trail", not the folder's "critter-trail").
    void Promise.all([core.launchOverview(path).catch(() => null), core.listProjects().catch(() => [])]).then(([view, projects]) => {
      const listed = projects.find((p) => p.path === path)?.name;
      setName((current) => current || view?.page?.name || listed || path.split(/[\\/]/).pop() || "");
    });
  }, [path]);

  const create = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await core.robloxCreateExperience(path, name.trim());
      setMade(true);
      onConnected();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="space-y-2 rounded-lg border border-emerald-200 bg-emerald-50/60 p-3 dark:border-emerald-500/30 dark:bg-emerald-500/5">
      <p className="text-emerald-900 dark:text-emerald-100">{t("connect.create.signedIn")}</p>
      <form className="flex flex-col gap-2 sm:flex-row" onSubmit={create}>
        <input className="input flex-1" aria-label={t("connect.create.name")} placeholder={t("connect.create.name")} maxLength={50} value={name} onChange={(e) => setName(e.target.value)} />
        <Button type="submit" variant="primary" icon={busy ? Loader2 : Plus} disabled={busy || made || !name.trim()}>
          {t("connect.create.make")}
        </Button>
      </form>
      {made && <p className="text-emerald-700 dark:text-emerald-400">{t("connect.create.made")}</p>}
      {error && <p className="text-red-600 dark:text-red-400">{error}</p>}
    </div>
  );
}

/**
 * Connecting a game to Roblox for someone who never did it: create the
 * experience, paste its link (the ids come from it), create the key.
 */
export function ConnectGuide({ path, idsSet, keySaved, onConnected }: { path: string; idsSet: boolean; keySaved: boolean; onConnected: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [done, setDone] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const { status: roblox } = useRobloxStatus();
  const connected = idsSet || done;
  const linked = () => {
    setDone(true);
    onConnected();
  };
  return (
    <Card>
      <CardHeader title={t("connect.title")} description={t("connect.hint")} icon={Link2} />
      <CardBody>
        <ol>
          <Step n={1} done={connected} title={<>{t("connect.create.title")} <Term id="experience">{t("glossary.experience.term")}</Term></>}>
            {roblox?.signedIn && !connected && <CreateExperience path={path} onConnected={linked} />}
            {roblox?.signedIn && !connected && <p className="font-medium text-zinc-700 dark:text-zinc-300">{t("connect.create.orStudio")}</p>}
            <p>{t("connect.create.how")}</p>
            {roblox && !roblox.signedIn && !connected && (
              <p>
                {t("connect.create.signInHint")}{" "}
                <a className="font-medium text-indigo-600 underline dark:text-indigo-300" href={settingsHref("key")}>
                  {t("robloxAccount.signIn")}
                </a>
              </p>
            )}
            {/* Without the sign-in, the experience is made in Studio (File > Publish to Roblox), so the button opens Studio. */}
            <Button size="sm" icon={MonitorPlay} onClick={() => void core.launchStudio().catch((reason) => setError(errorText(reason)))}>
              {t("play.launchStudio")}
            </Button>
            {error && <p className="text-red-600 dark:text-red-400">{error}</p>}
          </Step>
          <Step n={2} done={connected} title={t("connect.link.title")}>
            <p>{t("connect.link.how")}</p>
            <Button size="sm" icon={ExternalLink} onClick={() => void core.openCreatorHub(CREATIONS_URL)}>
              {t("connect.create.open")}
            </Button>
            <ExperienceLinkForm path={path} onConnected={linked} />
          </Step>
          <Step n={3} done={keySaved} title={<>{t("connect.key.title")} <Term id="openCloud">{t("glossary.openCloud.term")}</Term></>}>
            {keySaved ? (
              <p>{t("connect.key.saved")}</p>
            ) : (
              <>
                <KeyGuide />
                <LinkButton href={settingsHref("key")} size="sm" variant="primary">
                  {t("connect.key.paste")}
                </LinkButton>
              </>
            )}
          </Step>
        </ol>
      </CardBody>
    </Card>
  );
}
