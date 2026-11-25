import { open as pickFile } from "@tauri-apps/plugin-dialog";
import clsx from "clsx";
import { Bot, Check, ExternalLink, FolderOpen, Loader2, MonitorPlay, Play, RefreshCw, ScrollText, Square } from "lucide-react";
import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import { useRobloxStatus } from "../../components/RobloxSignIn";
import { Term } from "../../components/Term";
import { asCoreError, core, type ProjectSettings, type StudioInstall } from "../../core";
import { offerTask } from "../../handoff";
import { publishedHere } from "../../journey";
import { useErrorText, useLanguage } from "../../language";
import { projectHref, settingsHref } from "../../routes";
import { Button, LinkButton } from "../../ui";
import { CreateExperience, ExperienceLinkForm } from "./ConnectGuide";

/** How long the automatic play test runs before reading the errors. */
const SMOKE_SECONDS = 20;
const STUDIO_SETUP_URL = "https://create.roblox.com/docs/studio/setup";
const CREATIONS_URL = "https://create.roblox.com/dashboard/creations";

/** One numbered step, ticked green when it is done. */
function StepRow({ n, done, title, children }: { n: number; done: boolean; title: ReactNode; children?: ReactNode }) {
  return (
    <li className="flex gap-3">
      <span
        className={clsx(
          "mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full text-[11px] font-semibold",
          done ? "bg-emerald-500 text-white" : "bg-zinc-100 text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300",
        )}
      >
        {done ? <Check className="h-3 w-3" strokeWidth={3.5} /> : n}
      </span>
      <div className="min-w-0 flex-1 space-y-1.5">
        <p className="text-zinc-800 dark:text-zinc-200">{title}</p>
        {children}
      </div>
    </li>
  );
}

type Found = "checking" | "open" | "other" | "closed" | "unavailable";

/** Lines of Studio's output that look like errors, for the agent and the screen. */
export function errorLines(output: string): string[] {
  const lines = output
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) =>
      /\berror\b|exception|stack begin|attempt to (index|call|perform)|infinite yield|is not a valid member|failed to load|failed due to|not approved/i.test(line),
    );
  // The same failure repeats every time it happens (a sound on each throw): show it once.
  return [...new Set(lines)].slice(-30);
}

/** Problems with a known cause and what the creator does about it, by the text Studio prints. */
export const KNOWN_PROBLEMS: { pattern: RegExp; hint: "apiAccess" | "assetDenied" | "template" }[] = [
  { pattern: /Studio access to APIs is not allowed/i, hint: "apiAccess" },
  { pattern: /rbxassetid:\/\/203785492\b/, hint: "template" },
  { pattern: /not approved for the requester/i, hint: "assetDenied" },
];

/** A line from Roblox's empty template (not the game's code): nothing to fix. */
export function isTemplateNoise(line: string): boolean {
  return KNOWN_PROBLEMS.some((known) => known.hint === "template" && known.pattern.test(line));
}

/** The hints that apply to these output lines, each once. */
export function problemHints(lines: string[]): ("apiAccess" | "assetDenied" | "template")[] {
  const found = new Set<"apiAccess" | "assetDenied" | "template">();
  for (const line of lines) for (const known of KNOWN_PROBLEMS) if (known.pattern.test(line)) found.add(known.hint);
  return [...found];
}

/**
 * Hands the errors to the agent: the run starts at once (like every request the
 * app writes) and Build opens on it. If it cannot start (the agent is busy on
 * this game, no credit), the request waits on Build instead, written.
 */
export async function askAgentToFix(path: string, request: string): Promise<void> {
  try {
    await core.startSession(request, "fix", path);
  } catch {
    offerTask(path, request, "fix");
  }
  window.location.hash = projectHref(path, "build");
}

/** With the Roblox sign-in: turns on Studio's access to the game's APIs (one click instead of Game Settings). */
function ApiAccessButton({ path }: { path: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [state, setState] = useState<"idle" | "busy" | "done" | string>("idle");
  if (state === "done") return <span className="font-medium text-emerald-700 dark:text-emerald-300">{t("play.apiAccess.done")}</span>;
  return (
    <>
      <Button
        size="sm"
        disabled={state === "busy"}
        onClick={() => {
          setState("busy");
          core.robloxStudioApiAccess(path).then(
            () => setState("done"),
            (reason) => setState(errorText(reason)),
          );
        }}
      >
        {t("play.apiAccess.run")}
      </Button>
      {state !== "idle" && state !== "busy" && <span className="w-full text-red-600 dark:text-red-400">{state}</span>}
    </>
  );
}

/**
 * Playing the game for real: install Studio, open the place, then start and
 * stop the play test from here and read what went wrong.
 */
/**
 * `auto`: tests are approved automatically, so Studio opens without asking.
 * `smoke`: each new value runs a short play test (open Studio if needed, play
 * a few seconds, stop and read the errors).
 */
export function StudioPlay({ path, onConnected, auto = false, smoke = 0 }: { path: string; onConnected?: () => void; auto?: boolean; smoke?: number }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [found, setFound] = useState<Found>("checking");
  const [playing, setPlaying] = useState(false);
  const [busy, setBusy] = useState(false);
  const [output, setOutput] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [install, setInstall] = useState<StudioInstall | null>(null);
  const [opening, setOpening] = useState(false);
  // Play or Read errors pressed while Studio was not open with this game: PilotBlox asks to open it, then does it.
  const [asked, setAsked] = useState<"play" | "output" | null>(null);
  const pending = useRef<"play" | "output" | null>(null);
  const [changing, setChanging] = useState(false);
  // The experience and place this game publishes to: Studio opens that place.
  const [ids, setIds] = useState<ProjectSettings | null>(null);
  const linked = ids ? ids.universeId !== null && ids.placeId !== null : null;
  const loadIds = useCallback(() => {
    core.projectSettings(path).then(setIds, () => setIds({ universeId: null, placeId: null }));
  }, [path]);
  useEffect(loadIds, [loadIds]);
  // Signed in to Roblox, the experience is created from here (no Studio, no link to paste).
  const { status: roblox } = useRobloxStatus();
  const canCreate = ids !== null && ids.universeId === null;

  const check = useCallback(async (quiet = false): Promise<Found> => {
    if (!quiet) setFound("checking");
    let next: Found;
    try {
      const state = (await core.studioStatus(path)) as { studios?: unknown[]; chosen?: string | null };
      next = state.chosen ? "open" : (state.studios?.length ?? 0) > 0 ? "other" : "closed";
    } catch (reason) {
      next = asCoreError(reason).code === "studio_unavailable" ? "unavailable" : "closed";
    }
    setFound(next);
    return next;
  }, [path]);

  useEffect(() => {
    void check();
    core.studioInstall().then(setInstall, () => setInstall({ path: null, custom: false }));
  }, [check]);

  // After opening Studio, look for the game every 5 s for up to 2 minutes.
  const watching = useRef<number | null>(null);
  useEffect(
    () => () => {
      if (watching.current) window.clearInterval(watching.current);
    },
    [],
  );
  const watchForStudio = () => {
    if (watching.current) window.clearInterval(watching.current);
    let tries = 0;
    watching.current = window.setInterval(() => {
      tries += 1;
      void check(true).then((next) => {
        if ((next === "open" || tries >= 24) && watching.current) {
          window.clearInterval(watching.current);
          watching.current = null;
          setOpening(false);
          // What the creator asked for before Studio was open, now that it is.
          const then = pending.current;
          pending.current = null;
          if (next === "open" && then === "play") void play(true);
          if (next === "open" && then === "output") void readOutput();
        }
      });
    }, 5000);
  };

  const openStudio = async () => {
    setError(null);
    try {
      await core.openInStudio(path);
      setOpening(true);
      watchForStudio();
    } catch (reason) {
      setError(errorText(reason));
      if (asCoreError(reason).code === "studio_not_found") setInstall({ path: null, custom: false });
    }
  };

  const chooseStudio = async () => {
    setError(null);
    const chosen = await pickFile({ multiple: false, directory: false, filters: [{ name: "Roblox Studio", extensions: ["exe"] }] });
    if (typeof chosen !== "string") return;
    try {
      setInstall(await core.setStudioPath(chosen));
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const useDefaultStudio = async () => {
    setError(null);
    try {
      setInstall(await core.setStudioPath(null));
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  /** Studio is not open with this game: re-check, and ask to open it for this action (or open it, when tests are approved automatically). */
  const notOpen = (action: "play" | "output") => {
    void check(true);
    setOutput(null);
    if (auto && install?.path && linked === true) {
      pending.current = action;
      void openStudio();
      return;
    }
    setAsked(action);
  };

  const play = async (start: boolean) => {
    setBusy(true);
    setError(null);
    try {
      // Stopping clears the play test's output in Studio: read it first.
      if (!start) await readOutput();
      await core.studioPlay(path, start);
      setPlaying(start);
      setAsked(null);
    } catch (reason) {
      if (asCoreError(reason).code === "studio_not_open") notOpen("play");
      else setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const readOutput = async () => {
    setError(null);
    try {
      const answer = (await core.studioOutput(path)) as { output?: string };
      setOutput(answer.output ?? "");
      setAsked(null);
    } catch (reason) {
      if (asCoreError(reason).code === "studio_not_open") notOpen("output");
      else {
        setOutput(null);
        setError(errorText(reason));
      }
    }
  };

  /** Play and Read errors check first: Studio may have been closed since the last look. */
  const whenOpen = async (action: "play" | "output") => {
    const now = await check(true);
    if (now !== "open") return notOpen(action);
    if (action === "play") await play(true);
    else await readOutput();
  };

  /** The creator said yes: open Studio with this game, then do what was asked. */
  const openAndGo = async () => {
    pending.current = asked;
    setAsked(null);
    await openStudio();
  };

  const launchStudio = async () => {
    setError(null);
    try {
      await core.launchStudio();
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  // A short play test on its own: play, wait a few seconds, stop and read the errors.
  const [smoking, setSmoking] = useState(false);
  useEffect(() => {
    if (!smoke || !auto) return;
    setSmoking(true);
    void whenOpen("play");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [smoke]);
  useEffect(() => {
    if (!smoking || !playing) return;
    const timer = window.setTimeout(() => {
      setSmoking(false);
      void play(false);
    }, SMOKE_SECONDS * 1000);
    return () => window.clearTimeout(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [smoking, playing]);

  // Lines Roblox's own template prints are not the game's problems: shown apart, never counted.
  const allErrors = output ? errorLines(output) : [];
  const errors = allErrors.filter((line) => !isTemplateNoise(line));
  const ignored = allErrors.length - errors.length;

  return (
    <div className="space-y-4">
      <ol className="space-y-4 text-sm">
        <StepRow n={1} done={Boolean(install?.path)} title={<>{t("play.install")} <Term id="studio">{t("glossary.studio.term")}</Term></>}>
          {install?.path ? (
            <p className="flex flex-wrap items-center gap-x-2 text-xs text-zinc-500">
              <span className="min-w-0 truncate font-mono" title={install.path}>
                {t("play.studioAt", { path: install.path })}
              </span>
              <button type="button" className="focus-ring rounded font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-300" onClick={() => void chooseStudio()}>
                {t("play.studioChange")}
              </button>
              {install.custom && (
                <button type="button" className="focus-ring rounded font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-300" onClick={() => void useDefaultStudio()}>
                  {t("play.studioDefault")}
                </button>
              )}
            </p>
          ) : (
            install && (
              <div className="space-y-2 rounded-lg border border-amber-200 bg-amber-50 p-3 dark:border-amber-500/30 dark:bg-amber-500/10">
                <p className="text-sm text-amber-800 dark:text-amber-200">{t("play.studioMissing")}</p>
                <div className="flex flex-wrap gap-2">
                  <Button size="sm" icon={ExternalLink} onClick={() => void core.openCreatorHub(STUDIO_SETUP_URL)}>
                    {t("play.installOpen")}
                  </Button>
                  <Button size="sm" icon={FolderOpen} onClick={() => void chooseStudio()}>
                    {t("play.studioPick")}
                  </Button>
                </div>
              </div>
            )
          )}
        </StepRow>

        <StepRow n={2} done={linked === true && !changing} title={t("play.link")}>
          {linked === true && !changing ? (
            <p className="flex flex-wrap items-center gap-x-2 text-xs text-zinc-500">
              <span>{t("play.linked", { universe: ids?.universeId ?? "", place: ids?.placeId ?? "" })}</span>
              <button type="button" className="focus-ring rounded font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-300" onClick={() => setChanging(true)}>
                {t("play.changeExperience")}
              </button>
            </p>
          ) : (
            linked !== null && (
              <div className="space-y-3 rounded-lg border border-indigo-200 bg-indigo-50/60 p-3 dark:border-indigo-500/30 dark:bg-indigo-500/5">
                {!changing && <p className="text-zinc-700 dark:text-zinc-300">{t("play.linkWhy")}</p>}
                {/* Signed in to Roblox, PilotBlox creates the private experience itself; Studio stays as the other way. */}
                {roblox?.signedIn && canCreate && (
                  <CreateExperience
                    path={path}
                    onConnected={() => {
                      void loadIds();
                      onConnected?.();
                    }}
                  />
                )}
                {roblox && !roblox.signedIn && canCreate && (
                  <p className="text-zinc-700 dark:text-zinc-300">
                    {t("connect.create.signInHint")}{" "}
                    <a className="font-medium text-indigo-600 underline dark:text-indigo-300" href={settingsHref("key")}>
                      {t("robloxAccount.signIn")}
                    </a>
                  </p>
                )}
                <div className="space-y-1.5">
                  {roblox?.signedIn && canCreate && <p className="font-medium text-zinc-700 dark:text-zinc-300">{t("connect.create.orStudio")}</p>}
                  <p className="font-medium text-zinc-800 dark:text-zinc-200">{t("play.create.title")}</p>
                  <p className="text-zinc-600 dark:text-zinc-400">{t("connect.create.how")}</p>
                  <Button size="sm" icon={MonitorPlay} disabled={!install?.path} onClick={() => void launchStudio()}>
                    {t("play.launchStudio")}
                  </Button>
                </div>
                <div className="space-y-1.5">
                  <p className="font-medium text-zinc-800 dark:text-zinc-200">{t("play.paste.title")}</p>
                  <p className="text-zinc-600 dark:text-zinc-400">{t("connect.link.how")}</p>
                  <Button size="sm" icon={ExternalLink} onClick={() => void core.openCreatorHub(CREATIONS_URL)}>
                    {t("connect.create.open")}
                  </Button>
                  <ExperienceLinkForm
                    path={path}
                    onConnected={() => {
                      setChanging(false);
                      void loadIds();
                      // The game page knows the ids too (Publish step, the steps' status).
                      onConnected?.();
                    }}
                  />
                </div>
                {changing && (
                  <Button size="sm" variant="ghost" onClick={() => setChanging(false)}>
                    {t("play.cancel")}
                  </Button>
                )}
              </div>
            )
          )}
        </StepRow>

        <StepRow n={3} done={publishedHere(path)} title={t("play.send")}>
          <LinkButton href={projectHref(path, "publish")} size="sm">
            {t("test.play.send")}
          </LinkButton>
        </StepRow>

        {/* One button: Play opens Studio with this game when it is not open (after asking), then starts the test. */}
        <StepRow n={4} done={playing} title={t("play.press")}>
          <p className="text-xs text-zinc-500">{linked === false ? t("play.openNeedsLink") : t("play.openStudioHint")}</p>
        </StepRow>
      </ol>

      <div className="rounded-xl border border-zinc-200 p-4 dark:border-zinc-800">
        <div className="flex flex-wrap items-center gap-3">
          <MonitorPlay className="h-5 w-5 shrink-0 text-indigo-500 dark:text-indigo-300" />
          <p className={clsx("min-w-0 flex-1 text-sm", found === "open" ? "text-emerald-700 dark:text-emerald-400" : "text-zinc-600 dark:text-zinc-400")}>
            {found === "checking" ? t("play.checking") : t(`play.found.${found}`)}
          </p>
          <Button size="sm" variant="ghost" icon={RefreshCw} onClick={() => void check()}>
            {t("play.recheck")}
          </Button>
          {(found === "open" || linked === true) &&
            (playing ? (
              <Button size="sm" icon={busy ? Loader2 : Square} disabled={busy} onClick={() => void play(false)}>
                {t("play.stop")}
              </Button>
            ) : (
              <Button size="sm" variant="primary" icon={busy ? Loader2 : Play} disabled={busy || opening} onClick={() => void whenOpen("play")}>
                {t("play.start")}
              </Button>
            ))}
          {(found === "open" || linked === true) && (
            <Button size="sm" variant="ghost" icon={ScrollText} disabled={opening} onClick={() => void whenOpen("output")}>
              {t("play.output")}
            </Button>
          )}
        </div>
        {asked && (
          <div className="mt-3 flex flex-wrap items-center gap-3 rounded-lg border border-amber-200 bg-amber-50 p-3 dark:border-amber-500/30 dark:bg-amber-500/10">
            <p className="min-w-0 flex-1 text-sm text-amber-900 dark:text-amber-100">
              {!install?.path ? t("play.ask.needsStudio") : linked !== true ? t("play.ask.needsLink") : t(asked === "play" ? "play.ask.play" : "play.ask.output")}
            </p>
            {install?.path && linked === true && (
              <Button size="sm" variant="primary" icon={MonitorPlay} onClick={() => void openAndGo()}>
                {t("play.ask.yes")}
              </Button>
            )}
            <Button size="sm" variant="ghost" onClick={() => setAsked(null)}>
              {t("play.ask.no")}
            </Button>
          </div>
        )}
        {opening && <p className="mt-3 text-sm text-zinc-600 dark:text-zinc-400">{t("play.opening")}</p>}
        {error && <p className="mt-3 text-sm text-red-600 dark:text-red-400">{error}</p>}
        {output !== null && (
          <div className="mt-3 space-y-2">
            {errors.length === 0 ? (
              <>
                <p className="text-sm text-emerald-700 dark:text-emerald-400">{t("play.noErrors")}</p>
                {ignored > 0 && <p className="text-xs text-zinc-500 dark:text-zinc-400">{t("play.hint.template")}</p>}
              </>
            ) : (
              <>
                <p className="text-sm font-medium text-red-700 dark:text-red-400">{t("play.errors", { n: errors.length })}</p>
                <pre className="max-h-48 overflow-auto rounded-lg bg-zinc-50 p-3 font-mono text-xs text-red-700 dark:bg-zinc-950 dark:text-red-300">{errors.join("\n")}</pre>
                {problemHints(errors).map((hint) => (
                  <div key={hint} className="flex flex-wrap items-center gap-2 rounded-lg bg-amber-50 p-2 text-xs text-amber-800 dark:bg-amber-500/10 dark:text-amber-200">
                    <span className="min-w-0 flex-1">{t(`play.hint.${hint}`)}</span>
                    {hint === "apiAccess" && <ApiAccessButton path={path} />}
                  </div>
                ))}
                <Button size="sm" variant="primary" icon={Bot} onClick={() => void askAgentToFix(path, t("play.fixTask", { errors: errors.join("\n") }))}>
                  {t("test.askFix")}
                </Button>
              </>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
