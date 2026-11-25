import { listen } from "@tauri-apps/api/event";
import { ArrowUpCircle, Download, Loader2, RotateCcw, ShieldAlert, Sparkles } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type UpdateInfo } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Button } from "../ui";

/** How often a running app looks for a newer version (it also looks at start). */
const CHECK_EVERY_MS = 60 * 60 * 1000;
// "Continue" on an optional update: not asked again for that version until the app starts again.
const DISMISSED_KEY = "pilotblox.updateDismissed";

function dismissed(version: string): boolean {
  try {
    return sessionStorage.getItem(DISMISSED_KEY) === version;
  } catch {
    return false;
  }
}

function dismiss(version: string): void {
  try {
    sessionStorage.setItem(DISMISSED_KEY, version);
  } catch {
    // storage unavailable: the dialog just closes
  }
}

/** Whether the dialog opens by itself: always for a mandatory update, once per start for an optional one. */
export function opensByItself(update: UpdateInfo, wasDismissed: boolean): boolean {
  return update.mandatory || !wasDismissed;
}

/**
 * A newer signed version on the update feed: checked at start and every
 * hour. The dialog opens by itself when one is found (an optional one can be
 * put off until the next start; a mandatory one cannot), and the sidebar's
 * button opens it any time.
 */
export function useUpdate(): {
  update: UpdateInfo | null;
  open: boolean;
  show: () => void;
  hide: () => void;
  /** Looks now (the creator asked): opens the dialog when there is one. */
  checkNow: () => Promise<"found" | "latest" | "failed">;
} {
  const [update, setUpdate] = useState<UpdateInfo | null>(null);
  const [open, setOpen] = useState(false);
  useEffect(() => {
    let alive = true;
    const check = () =>
      core.checkUpdate().then(
        (found) => {
          if (!alive) return;
          setUpdate(found);
          if (found && opensByItself(found, dismissed(found.version))) setOpen(true);
        },
        () => undefined,
      );
    void check();
    const timer = setInterval(check, CHECK_EVERY_MS);
    return () => {
      alive = false;
      clearInterval(timer);
    };
  }, []);
  const show = useCallback(() => setOpen(true), []);
  const checkNow = useCallback(async () => {
    try {
      const found = await core.checkUpdate();
      setUpdate(found);
      if (!found) return "latest";
      setOpen(true);
      return "found";
    } catch {
      return "failed";
    }
  }, []);
  const hide = useCallback(() => {
    setOpen(false);
    if (update) dismiss(update.version);
  }, [update]);
  return { update, open: open && update !== null, show, hide, checkNow };
}

/** The sidebar's button next to the logo, while a newer version waits. */
export function UpdateButton({ update, onClick }: { update: UpdateInfo; onClick: () => void }) {
  const { t } = useLanguage();
  return (
    <button
      type="button"
      onClick={onClick}
      title={t("update.available", { version: update.version })}
      className="focus-ring ml-auto inline-flex items-center gap-1 rounded-full bg-brand-yellow px-2.5 py-1 text-xs font-semibold text-zinc-950 shadow-sm transition-colors hover:bg-amber-300 focus-visible:ring-offset-indigo-950"
    >
      <ArrowUpCircle className="h-3.5 w-3.5" />
      {t("update.button")}
    </button>
  );
}

/** Asks to update (or, for an optional update, to go on), then downloads, installs and restarts. */
export function UpdateDialog({ update, onClose }: { update: UpdateInfo; onClose: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [installing, setInstalling] = useState(false);
  const [progress, setProgress] = useState<{ downloaded: number; total: number | null } | null>(null);
  const [error, setError] = useState<string | null>(null);
  // Agent runs going on now: updating restarts the app and stops them where they are.
  const [running, setRunning] = useState(0);
  useEffect(() => {
    core.listSessions().then(
      (list) => setRunning(list.sessions.filter((s) => ["queued", "running", "waiting_tool", "waiting_approval", "paused"].includes(s.status)).length),
      () => undefined,
    );
  }, []);

  useEffect(() => {
    let stop: (() => void) | undefined;
    listen<{ downloaded: number; total: number | null }>("update-progress", (event) => setProgress(event.payload)).then(
      (unlisten) => {
        stop = unlisten;
      },
      () => undefined,
    );
    return () => stop?.();
  }, []);

  // An optional update closes with Escape; a mandatory one does not.
  useEffect(() => {
    if (update.mandatory || installing) return;
    const onKey = (event: KeyboardEvent) => event.key === "Escape" && onClose();
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [update.mandatory, installing, onClose]);

  const install = async () => {
    setInstalling(true);
    setError(null);
    setProgress(null);
    try {
      // The app restarts at the end: nothing after this line runs on success.
      await core.installUpdate();
    } catch (reason) {
      setError(errorText(reason));
      setInstalling(false);
    }
  };

  const percent = progress?.total ? Math.min(100, Math.round((progress.downloaded / progress.total) * 100)) : null;
  const megabytes = progress ? (progress.downloaded / (1024 * 1024)).toFixed(1) : null;

  return (
    <div className="fixed inset-0 z-[60] flex items-center justify-center bg-zinc-950/60 p-4 backdrop-blur-sm" role="dialog" aria-modal="true" aria-labelledby="update-title">
      <div className="w-full max-w-lg overflow-hidden rounded-xl border border-zinc-200 bg-white shadow-2xl dark:border-zinc-800 dark:bg-zinc-900">
        <div className="flex items-start gap-3 border-b border-zinc-100 p-5 dark:border-zinc-800">
          <span className={update.mandatory ? "rounded-lg bg-amber-100 p-2 text-amber-700 dark:bg-amber-500/15 dark:text-amber-300" : "rounded-lg bg-indigo-50 p-2 text-indigo-600 dark:bg-indigo-500/15 dark:text-indigo-300"}>
            {update.mandatory ? <ShieldAlert className="h-5 w-5" /> : <Sparkles className="h-5 w-5" />}
          </span>
          <div className="min-w-0">
            <h2 id="update-title" className="text-base font-semibold text-zinc-900 dark:text-zinc-50">
              {t(update.mandatory ? "update.titleMandatory" : "update.title", { version: update.version })}
            </h2>
            <p className="mt-0.5 text-sm text-zinc-600 dark:text-zinc-400">{t("update.versions", { current: update.current, version: update.version })}</p>
          </div>
        </div>
        <div className="space-y-3 p-5">
          {update.mandatory && <p className="rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-900 dark:bg-amber-500/10 dark:text-amber-100">{t("update.mandatoryHint")}</p>}
          {update.notes?.trim() && (
            <div>
              <p className="mb-1 text-xs font-medium uppercase tracking-wide text-zinc-500">{t("update.notes")}</p>
              <pre className="max-h-48 overflow-auto whitespace-pre-wrap rounded-lg bg-zinc-50 p-3 font-sans text-sm text-zinc-700 dark:bg-zinc-950 dark:text-zinc-300">{update.notes.trim()}</pre>
            </div>
          )}
          {running > 0 && <p className="rounded-lg bg-amber-50 px-3 py-2 text-sm font-medium text-amber-900 dark:bg-amber-500/10 dark:text-amber-100">{t("update.runsGoing", { n: running })}</p>}
          <p className="text-xs text-zinc-500">{t("update.restartHint")}</p>
          {installing && (
            <div className="space-y-1">
              <div className="h-2 overflow-hidden rounded-full bg-zinc-100 dark:bg-zinc-800">
                <div className={percent === null ? "h-full w-1/3 animate-pulse rounded-full bg-indigo-500" : "h-full rounded-full bg-indigo-500 transition-[width]"} style={percent === null ? undefined : { width: `${percent}%` }} />
              </div>
              <p className="text-xs text-zinc-500">{percent === null ? t("update.starting") : percent >= 100 ? t("update.installingNow") : t("update.downloading", { percent, mb: megabytes ?? "0" })}</p>
            </div>
          )}
          {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
        </div>
        <div className="flex flex-wrap justify-end gap-2 border-t border-zinc-100 bg-zinc-50/60 px-5 py-3 dark:border-zinc-800 dark:bg-zinc-950/40">
          {!update.mandatory && (
            <Button disabled={installing} onClick={onClose}>
              {t("update.later")}
            </Button>
          )}
          <Button variant="primary" icon={installing ? Loader2 : error ? RotateCcw : Download} disabled={installing} onClick={() => void install()}>
            {installing ? t("update.installing") : error ? t("update.retry") : t("update.now")}
          </Button>
        </div>
      </div>
    </div>
  );
}
