import { invoke } from "@tauri-apps/api/core";
import clsx from "clsx";
import { Bell, Check, Code2, Crown, Film, Gamepad2, Hammer, Home, Lightbulb, Loader2, Menu, Moon, Plus, RefreshCw, Settings, Sparkles, Sun, X, type LucideIcon } from "lucide-react";
import logo from "../assets/logo.png";
import logoOnDark from "../assets/logo-on-dark.png";
import { useEffect, useState, type ReactNode } from "react";
import { core, type BridgeState, type ProjectRow } from "../core";
import { useLanguage } from "../language";
import { ApprovalDialog } from "./ApprovalDialog";
import { UpdateButton, UpdateDialog, useUpdate } from "../components/Update";
import { startQueueRunner } from "../queueRunner";
import { QUEUE_EVENT, queuedPaths } from "../roadmapQueue";

/** The games with a roadmap queue going (a spinner by their name). */
function useQueuedPaths(): string[] {
  const [paths, setPaths] = useState<string[]>(queuedPaths);
  useEffect(() => {
    const update = () => setPaths(queuedPaths());
    window.addEventListener(QUEUE_EVENT, update);
    return () => window.removeEventListener(QUEUE_EVENT, update);
  }, []);
  return paths;
}
import { useJourney } from "../journey";
import { useGamesFromIdeas } from "../handoff";
import { ideaHref, latestVersions, useIdeas, VERDICT_DOT, versionsOf } from "../ideasStore";
import { useLicense } from "../license";
import { planOf } from "../pages/Plans";
import type { MessageKey } from "../i18n";
import { JOURNEY, projectHref, settingsHref, type Route, type Stage } from "../routes";
import { useTheme } from "../theme";
import { Dot } from "../ui";
import { useBoardScheduler } from "../boardScheduler";


type CoreInfo = { name: string; version: string };

/** Version of the Rust core, or null outside the Tauri window. */
function useCoreVersion(): string | null {
  const [version, setVersion] = useState<string | null>(null);
  useEffect(() => {
    invoke<CoreInfo>("core_info")
      .then((info) => setVersion(info.version))
      .catch(() => setVersion(null));
  }, []);
  return version;
}

/** Unread notices, polled every 30 s while signed in. */
function useUnread(signedIn: boolean, route: Route): number {
  const [unread, setUnread] = useState(0);
  useEffect(() => {
    if (!signedIn) {
      setUnread(0);
      return;
    }
    let alive = true;
    const poll = () => core.notifications().then((n) => alive && setUnread(n.unread), () => undefined);
    void poll();
    const timer = setInterval(poll, 30_000);
    return () => {
      alive = false;
      clearInterval(timer);
    };
  }, [signedIn, route]);
  return unread;
}

/** Connection to PilotBlox's server, polled every 3 s. */
function useBridgeState(): BridgeState | null {
  const [state, setState] = useState<BridgeState | null>(null);
  useEffect(() => {
    let alive = true;
    const poll = () => core.bridgeStatus().then((s) => alive && setState(s), () => alive && setState(null));
    void poll();
    const timer = setInterval(poll, 3000);
    return () => {
      alive = false;
      clearInterval(timer);
    };
  }, []);
  return state;
}

function NavItem({ href, icon: Icon, label, active, onClick, trailing }: { href: string; icon: LucideIcon; label: string; active: boolean; onClick: () => void; trailing?: ReactNode }) {
  return (
    <a
      href={href}
      onClick={onClick}
      aria-current={active ? "page" : undefined}
      className={clsx(
        "focus-ring relative flex items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-sm transition-colors focus-visible:ring-brand-yellow focus-visible:ring-offset-indigo-950",
        active ? "bg-white/10 font-medium text-white" : "text-indigo-100/70 hover:bg-white/5 hover:text-white",
      )}
    >
      {active && <span aria-hidden className="absolute inset-y-1.5 -left-3 w-1 rounded-r bg-brand-yellow" />}
      <span className="flex min-w-0 items-center gap-2.5">
        <Icon className="h-4 w-4 shrink-0" />
        <span className="truncate">{label}</span>
      </span>
      {trailing}
    </a>
  );
}

/** The open game's steps, in order, right under its name: one click from anywhere. */
function GameSteps({ path, stage, changed, onClick }: { path: string; stage: Stage; changed: number; onClick: () => void }) {
  const { t } = useLanguage();
  const { journey } = useJourney(path);
  return (
    <ol className="mb-2 ml-[1.15rem] mt-0.5 space-y-0.5 border-l border-white/10 pl-2">
      {JOURNEY.map((step, index) => {
        const view = journey?.steps[index];
        const state = view?.state;
        const active = stage === step;
        return (
          <li key={step}>
            <a
              href={projectHref(path, step)}
              onClick={onClick}
              aria-current={active ? "page" : undefined}
              title={view ? t(view.status, view.params) : undefined}
              className={clsx(
                "focus-ring flex items-center gap-2.5 rounded-lg px-2 py-1.5 text-sm transition-colors focus-visible:ring-brand-yellow focus-visible:ring-offset-indigo-950",
                active ? "bg-white/10 font-medium text-white" : "text-indigo-100/70 hover:bg-white/5 hover:text-white",
              )}
            >
              <span
                className={clsx(
                  "flex h-5 w-5 shrink-0 items-center justify-center rounded-full text-[11px] font-semibold",
                  state === "done" ? "bg-emerald-500 text-white" : state === "next" || state === "progress" ? "bg-brand-yellow text-zinc-950" : "bg-white/10 text-indigo-100/70",
                )}
              >
                {state === "done" ? <Check className="h-3 w-3" strokeWidth={3.5} /> : index + 1}
              </span>
              <span className="truncate">{t(`journey.${step}.title`)}</span>
              {state === "next" && <span className="ml-auto text-[10px] font-semibold uppercase tracking-wide text-brand-yellow">{t("journey.state.next")}</span>}
            </a>
          </li>
        );
      })}
      {/* The game's files: not a step, open from any of them. */}
      <li className="mt-1 border-t border-white/10 pt-1">
        <a
          href={projectHref(path, "code")}
          onClick={onClick}
          aria-current={stage === "code" ? "page" : undefined}
          className={clsx(
            "focus-ring flex items-center gap-2.5 rounded-lg px-2 py-1.5 text-sm transition-colors focus-visible:ring-brand-yellow focus-visible:ring-offset-indigo-950",
            stage === "code" ? "bg-white/10 font-medium text-white" : "text-indigo-100/70 hover:bg-white/5 hover:text-white",
          )}
        >
          <Code2 className="h-5 w-5 shrink-0 p-0.5" />
          <span className="truncate">{t("nav.code")}</span>
          {changed > 0 && <span className="ml-auto rounded-full bg-amber-400/20 px-1.5 text-[11px] font-semibold text-amber-200">{changed}</span>}
        </a>
      </li>
    </ol>
  );
}

/** The ideas under "Ideas": the latest version of each, with its score colored by verdict. */
function IdeaList({ open, onClick, projects }: { open?: string; onClick: () => void; projects: string[] | null }) {
  const { t } = useLanguage();
  const { ideas } = useIdeas();
  const built = useGamesFromIdeas(projects, ideas);
  if (!ideas || ideas.length === 0) return null;
  const latest = latestVersions(ideas);
  // The open idea's chain, so any of its versions lights its row; without one, the newest.
  const openChain = new Set(open ? versionsOf(open, ideas).map((i) => i.id) : [latest[0]?.id]);
  return (
    <ol className="ml-5 space-y-0.5 border-l border-white/10 py-1 pl-2">
      {latest.map((idea) => {
        const active = openChain.has(idea.id);
        return (
          <li key={idea.id}>
            <a
              href={ideaHref(idea.id)}
              onClick={onClick}
              aria-current={active ? "page" : undefined}
              title={`${idea.idea.title}: ${idea.total} (${t(`ideas.verdict.${idea.verdict}`)})`}
              className={clsx(
                "focus-ring flex items-center gap-2.5 rounded-lg px-2 py-1.5 text-sm transition-colors focus-visible:ring-brand-yellow focus-visible:ring-offset-indigo-950",
                active ? "bg-white/10 font-medium text-white" : "text-indigo-100/70 hover:bg-white/5 hover:text-white",
              )}
            >
              <span className={clsx("flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-[10px] font-bold tabular-nums", VERDICT_DOT[idea.verdict])}>{idea.total}</span>
              <span className="truncate">{idea.idea.title}</span>
              {versionsOf(idea.id, ideas).some((v) => built[v.id]) && <Hammer className="ml-auto h-3.5 w-3.5 shrink-0 text-brand-yellow" aria-label={t("ideas.building")} />}
            </a>
          </li>
        );
      })}
    </ol>
  );
}

/** The app's version, and a way to look for an update now (it also looks at start and every hour). */
function VersionLine({ version, checkNow }: { version: string | null; checkNow: () => Promise<"found" | "latest" | "failed"> }) {
  const { t } = useLanguage();
  const [state, setState] = useState<"idle" | "checking" | "latest" | "failed">("idle");
  const look = async () => {
    setState("checking");
    const result = await checkNow();
    setState(result === "found" ? "idle" : result);
    if (result !== "found") window.setTimeout(() => setState("idle"), 5000);
  };
  return (
    <div className="flex flex-wrap items-center gap-x-2 px-2.5 text-[11px] text-indigo-200/50">
      <span>{version ? t("app.coreVersion", { version }) : t("app.coreUnavailable")}</span>
      <button
        type="button"
        disabled={state === "checking"}
        onClick={() => void look()}
        className="focus-ring inline-flex items-center gap-1 rounded text-indigo-200/70 hover:text-white disabled:opacity-60 focus-visible:ring-offset-indigo-950"
      >
        <RefreshCw className={clsx("h-3 w-3", state === "checking" && "animate-spin")} />
        {state === "checking" ? t("update.checking") : state === "latest" ? t("update.latest") : state === "failed" ? t("update.checkFailed") : t("update.check")}
      </button>
    </div>
  );
}

export function Shell({ route, projects, children }: { route: Route; projects: ProjectRow[] | null; children: ReactNode }) {
  const { t, language } = useLanguage();
  const [theme, setTheme] = useTheme();
  const coreVersion = useCoreVersion();
  const bridge = useBridgeState();
  const unread = useUnread(bridge !== null && bridge.state !== "signed_out", route);
  const updates = useUpdate();
  // The roadmap's queues move on from here, whatever screen is open.
  useEffect(() => startQueueRunner(t), [t]);
  const queued = useQueuedPaths();
  // The improvement boards' schedules run while the app is open (in the tray too).
  useBoardScheduler();

  // The tray menu speaks the interface's language.
  useEffect(() => {
    core.setTrayLabels(t("tray.open"), t("tray.quit")).catch(() => undefined);
  }, [language, t]);
  const [open, setOpen] = useState(false);
  const close = () => setOpen(false);
  const license = useLicense();
  const plan = planOf(license);

  // The plan, always in view (signed in only); the free plan gets the way up.
  const planCard = license && license.reason !== "signed_out" && (
    <a
      href="#/plans"
      onClick={close}
      className={clsx(
        "focus-ring block space-y-2 rounded-lg px-2.5 py-2 text-sm focus-visible:ring-brand-yellow focus-visible:ring-offset-indigo-950",
        route.page === "plans" ? "bg-white/10" : plan === "free" ? "bg-white/5 hover:bg-white/10" : "hover:bg-white/5",
      )}
    >
      <span className="flex items-center gap-2.5">
        <Crown className={clsx("h-4 w-4 shrink-0", plan === "free" ? "text-indigo-100/60" : "text-brand-yellow")} />
        <span className="min-w-0 flex-1 truncate text-indigo-100/80">{t("plan.label", { plan: t(`plan.${plan}` as MessageKey) })}</span>
      </span>
      {plan === "free" && (
        <span className="flex items-center justify-center gap-1.5 rounded-md bg-brand-yellow px-2 py-1.5 text-xs font-semibold text-zinc-950">
          <Sparkles className="h-3.5 w-3.5" />
          {t("plan.upgrade")}
        </span>
      )}
    </a>
  );

  const connection = bridge && (
    <a href={settingsHref("account")} onClick={close} className="focus-ring flex min-w-0 flex-1 items-center gap-2 rounded-lg px-2.5 py-1.5 text-xs text-indigo-100/70 hover:text-white">
      <Dot tone={bridge.state === "connected" ? "green" : bridge.state === "signed_out" ? "neutral" : "amber"} />
      <span className="truncate">{bridge.state === "retrying" ? t("bridge.retrying", { seconds: bridge.wait_seconds }) : t(`bridge.${bridge.state}`)}</span>
    </a>
  );

  const sidebar = (
    <div className="flex h-full flex-col bg-indigo-950 text-white">
      <div className="flex h-16 items-center gap-2 pr-3">
        <a href="#/" onClick={close} className="focus-ring flex min-w-0 items-center gap-3 rounded-lg px-4 py-2">
          <img src={logoOnDark} alt="" className="h-9 w-9 shrink-0" draggable={false} />
          <span className="text-base font-semibold tracking-tight">PilotBlox</span>
        </a>
        {updates.update && <UpdateButton update={updates.update} onClick={updates.show} />}
      </div>
      <nav className="scrollbar-none flex-1 space-y-6 overflow-y-auto px-3 py-3">
        <div className="space-y-0.5">
          <NavItem href="#/" icon={Home} label={t("nav.home")} active={route.page === "home"} onClick={close} />
          <NavItem href="#/ideas" icon={Lightbulb} label={t("nav.ideas")} active={route.page === "ideas"} onClick={close} />
          {/Windows/i.test(navigator.userAgent) && <NavItem href="#/tiktok" icon={Film} label={t("nav.tiktok")} active={route.page === "tiktok"} onClick={close} />}
          {route.page === "ideas" && <IdeaList open={route.id} onClick={close} projects={projects ? projects.map((p) => p.path) : null} />}
        </div>
        <div className="space-y-0.5">
          <p className="px-2.5 pb-1 text-[11px] font-semibold uppercase tracking-wider text-indigo-200/50">{t("nav.games")}</p>
          {projects?.map((project) => {
            const open = route.page === "project" && route.path === project.path;
            return (
              <div key={project.path}>
                <NavItem
                  href={projectHref(project.path)}
                  icon={Gamepad2}
                  label={project.name}
                  active={open && route.stage === "overview"}
                  onClick={close}
                  trailing={
                    queued.includes(project.path) ? (
                      <Loader2 className="h-3.5 w-3.5 animate-spin text-brand-yellow" aria-label={t("roadmap.queueOn")} />
                    ) : (
                      <Dot tone={!project.exists ? "red" : project.uncommitted > 0 ? "amber" : "green"} />
                    )
                  }
                />
                {open && <GameSteps path={project.path} stage={route.stage} changed={project.uncommitted} onClick={close} />}
              </div>
            );
          })}
          <NavItem href="#/new" icon={Plus} label={t("projects.new")} active={false} onClick={close} />
        </div>
      </nav>
      <div className="space-y-2 border-t border-white/10 p-3">
        {planCard}
        <div className="space-y-0.5">
          <NavItem
            href="#/notifications"
            icon={Bell}
            label={t("nav.notifications")}
            active={route.page === "notifications"}
            onClick={close}
            trailing={unread > 0 ? <span className="rounded-full bg-brand-yellow px-1.5 text-[11px] font-semibold text-zinc-950">{unread}</span> : undefined}
          />
          <NavItem href={settingsHref("account")} icon={Settings} label={t("nav.settings")} active={route.page === "settings"} onClick={close} />
        </div>
        <div className="flex items-center gap-1">
          {connection}
          <button
            className="focus-ring ml-auto rounded-lg p-2 text-indigo-100/70 hover:bg-white/5 hover:text-white focus-visible:ring-brand-yellow focus-visible:ring-offset-indigo-950"
            onClick={() => setTheme(theme === "dark" ? "light" : "dark")}
            aria-label={theme === "dark" ? t("theme.light") : t("theme.dark")}
            title={theme === "dark" ? t("theme.light") : t("theme.dark")}
          >
            {theme === "dark" ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />}
          </button>
        </div>
        <VersionLine version={coreVersion} checkNow={updates.checkNow} />
      </div>
    </div>
  );

  return (
    <div className="min-h-screen">
      <ApprovalDialog />
      {updates.open && updates.update && <UpdateDialog update={updates.update} onClose={updates.hide} />}
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-60 lg:block">{sidebar}</aside>
      {open && (
        <div className="fixed inset-0 z-40 lg:hidden">
          <div className="absolute inset-0 bg-zinc-950/40 backdrop-blur-sm" onClick={close} />
          <aside className="absolute inset-y-0 left-0 w-72 shadow-xl">
            <button className="focus-ring absolute right-3 top-4 z-10 rounded-lg p-1.5 text-indigo-100/70" onClick={close} aria-label={t("menu.close")}>
              <X className="h-5 w-5" />
            </button>
            {sidebar}
          </aside>
        </div>
      )}
      <div className="lg:pl-60">
        <header className="sticky top-0 z-20 flex h-14 items-center gap-3 border-b border-zinc-200 bg-white/80 px-4 backdrop-blur sm:px-6 lg:hidden dark:border-zinc-800 dark:bg-zinc-950/80">
          <button className="focus-ring rounded-lg p-1.5 text-zinc-600 dark:text-zinc-300" onClick={() => setOpen(true)} aria-label={t("menu.open")}>
            <Menu className="h-5 w-5" />
          </button>
          <img src={logo} alt="" className="h-7 w-7 dark:hidden" draggable={false} />
          <img src={logoOnDark} alt="" className="hidden h-7 w-7 dark:block" draggable={false} />
          <span className="text-sm font-semibold">PilotBlox</span>
        </header>
        <main className={clsx("mx-auto px-4 py-8 sm:px-6 lg:px-10", (route.page === "project" && route.stage === "code") || route.page === "ideas" ? "max-w-[100rem]" : "max-w-6xl")}>{children}</main>
      </div>
    </div>
  );
}
