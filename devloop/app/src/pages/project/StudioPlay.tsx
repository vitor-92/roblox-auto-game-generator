import clsx from "clsx";
import { Bot, ExternalLink, Loader2, MonitorPlay, Play, RefreshCw, ScrollText, Square } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { Term } from "../../components/Term";
import { asCoreError, core } from "../../core";
import { offerTask } from "../../handoff";
import { useErrorText, useLanguage } from "../../language";
import { projectHref } from "../../routes";
import { Button, LinkButton } from "../../ui";

const STUDIO_SETUP_URL = "https://create.roblox.com/docs/studio/setup";

type Found = "checking" | "open" | "other" | "closed" | "unavailable";

/** Lines of Studio's output that look like errors, for the agent and the screen. */
export function errorLines(output: string): string[] {
  return output
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => /\berror\b|exception|stack begin|attempt to (index|call|perform)|infinite yield|is not a valid member/i.test(line))
    .slice(-30);
}

/** Hands the errors to the agent: the Build step opens with the request written. */
export function askAgentToFix(path: string, request: string): void {
  offerTask(path, request, "fix");
  window.location.hash = projectHref(path, "build");
}

/**
 * Playing the game for real: install Studio, open the place, then start and
 * stop the play test from here and read what went wrong.
 */
export function StudioPlay({ path }: { path: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [found, setFound] = useState<Found>("checking");
  const [playing, setPlaying] = useState(false);
  const [busy, setBusy] = useState(false);
  const [output, setOutput] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const check = useCallback(async () => {
    setFound("checking");
    try {
      const state = (await core.studioStatus(path)) as { studios?: unknown[]; chosen?: string | null };
      setFound(state.chosen ? "open" : (state.studios?.length ?? 0) > 0 ? "other" : "closed");
    } catch (reason) {
      setFound(asCoreError(reason).code === "studio_unavailable" ? "unavailable" : "closed");
    }
  }, [path]);

  useEffect(() => {
    void check();
  }, [check]);

  const play = async (start: boolean) => {
    setBusy(true);
    setError(null);
    try {
      await core.studioPlay(path, start);
      setPlaying(start);
      if (!start) await readOutput();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const readOutput = async () => {
    try {
      const answer = (await core.studioOutput(path)) as { output?: string };
      setOutput(answer.output ?? "");
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const errors = output ? errorLines(output) : [];

  return (
    <div className="space-y-4">
      <ol className="space-y-3 text-sm">
        <li className="flex gap-3">
          <span className="mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-zinc-100 text-[11px] font-semibold text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300">1</span>
          <div className="space-y-1.5">
            <p className="text-zinc-800 dark:text-zinc-200">
              {t("play.install")} <Term id="studio">{t("glossary.studio.term")}</Term>
            </p>
            <Button size="sm" variant="ghost" icon={ExternalLink} onClick={() => void core.openCreatorHub(STUDIO_SETUP_URL)}>
              {t("play.installOpen")}
            </Button>
          </div>
        </li>
        <li className="flex gap-3">
          <span className="mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-zinc-100 text-[11px] font-semibold text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300">2</span>
          <div className="space-y-1.5">
            <p className="text-zinc-800 dark:text-zinc-200">{t("play.send")}</p>
            <LinkButton href={projectHref(path, "publish")} size="sm">
              {t("test.play.send")}
            </LinkButton>
          </div>
        </li>
        <li className="flex gap-3">
          <span className="mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-zinc-100 text-[11px] font-semibold text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300">3</span>
          <p className="text-zinc-800 dark:text-zinc-200">{t("play.open")}</p>
        </li>
        <li className="flex gap-3">
          <span className="mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-zinc-100 text-[11px] font-semibold text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300">4</span>
          <p className="text-zinc-800 dark:text-zinc-200">{t("play.press")}</p>
        </li>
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
          {found === "open" &&
            (playing ? (
              <Button size="sm" icon={busy ? Loader2 : Square} disabled={busy} onClick={() => void play(false)}>
                {t("play.stop")}
              </Button>
            ) : (
              <Button size="sm" variant="primary" icon={busy ? Loader2 : Play} disabled={busy} onClick={() => void play(true)}>
                {t("play.start")}
              </Button>
            ))}
          {found === "open" && (
            <Button size="sm" variant="ghost" icon={ScrollText} onClick={() => void readOutput()}>
              {t("play.output")}
            </Button>
          )}
        </div>
        {error && <p className="mt-3 text-sm text-red-600 dark:text-red-400">{error}</p>}
        {output !== null && (
          <div className="mt-3 space-y-2">
            {errors.length === 0 ? (
              <p className="text-sm text-emerald-700 dark:text-emerald-400">{t("play.noErrors")}</p>
            ) : (
              <>
                <p className="text-sm font-medium text-red-700 dark:text-red-400">{t("play.errors", { n: errors.length })}</p>
                <pre className="max-h-48 overflow-auto rounded-lg bg-zinc-50 p-3 font-mono text-xs text-red-700 dark:bg-zinc-950 dark:text-red-300">{errors.join("\n")}</pre>
                <Button size="sm" variant="primary" icon={Bot} onClick={() => askAgentToFix(path, t("play.fixTask", { errors: errors.join("\n") }))}>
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
