import { invoke } from "@tauri-apps/api/core";
import clsx from "clsx";
import { Bell, Download, FolderGit2, Gamepad2, KeyRound, Lightbulb, Menu, Moon, Sun, UserRound, X, type LucideIcon } from "lucide-react";
import logo from "../assets/logo.png";
import { useEffect, useState, type ReactNode } from "react";
import { core, type BridgeState, type ProjectRow } from "../core";
import { LANGUAGE_NAMES, LANGUAGES, type Language } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { ApprovalDialog } from "./ApprovalDialog";
import { projectHref } from "../pages/Projects";
import { Button, Dot } from "../ui";

export type Route = { page: "projects" } | { page: "project"; path: string } | { page: "key" } | { page: "account" } | { page: "ideas" } | { page: "notifications" } | { page: "dashboard"; path: string } | { page: "legal"; kind: "terms" | "privacy" } | { page: "launch"; path: string };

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

type Theme = "light" | "dark";

function useTheme(): [Theme, () => void] {
  const [theme, setTheme] = useState<Theme>(() => (document.documentElement.classList.contains("dark") ? "dark" : "light"));
  useEffect(() => {
    document.documentElement.classList.toggle("dark", theme === "dark");
    try {
      localStorage.setItem("pilotblox.theme", theme);
    } catch {
      // storage unavailable
    }
  }, [theme]);
  return [theme, () => setTheme(theme === "dark" ? "light" : "dark")];
}

function NavItem({ href, icon: Icon, label, active, onClick, trailing }: { href: string; icon: LucideIcon; label: string; active: boolean; onClick: () => void; trailing?: ReactNode }) {
  return (
    <a
      href={href}
      onClick={onClick}
      className={clsx(
        "focus-ring flex items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-sm transition-colors",
        active
          ? "bg-zinc-100 font-medium text-zinc-900 dark:bg-zinc-800 dark:text-zinc-50"
          : "text-zinc-600 hover:bg-zinc-100/70 hover:text-zinc-900 dark:text-zinc-400 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100",
      )}
    >
      <span className="flex min-w-0 items-center gap-2.5">
        <Icon className="h-4 w-4 shrink-0" />
        <span className="truncate">{label}</span>
      </span>
      {trailing}
    </a>
  );
}

/** A newer signed version on the update feed: checked at start and every 12 hours (F5.4). */
function useUpdate(): { version: string } | null {
  const [update, setUpdate] = useState<{ version: string } | null>(null);
  useEffect(() => {
    const check = () => core.checkUpdate().then(setUpdate, () => undefined);
    check();
    const timer = setInterval(check, 12 * 60 * 60 * 1000);
    return () => clearInterval(timer);
  }, []);
  return update;
}

export function Shell({ route, projects, children }: { route: Route; projects: ProjectRow[] | null; children: ReactNode }) {
  const { t, language, setLanguage } = useLanguage();
  const errorText = useErrorText();
  const [theme, toggleTheme] = useTheme();
  const coreVersion = useCoreVersion();
  const bridge = useBridgeState();
  const unread = useUnread(bridge !== null && bridge.state !== "signed_out", route);
  const update = useUpdate();
  const [installing, setInstalling] = useState(false);
  const [updateError, setUpdateError] = useState<string | null>(null);
  const install = async () => {
    if (!update || !window.confirm(t("update.confirm", { version: update.version }))) return;
    setInstalling(true);
    setUpdateError(null);
    try {
      await core.installUpdate();
    } catch (reason) {
      setUpdateError(errorText(reason));
      setInstalling(false);
    }
  };

  // The tray menu speaks the interface's language.
  useEffect(() => {
    core.setTrayLabels(t("tray.open"), t("tray.quit")).catch(() => undefined);
  }, [language, t]);
  const [open, setOpen] = useState(false);
  const close = () => setOpen(false);

  const sidebar = (
    <div className="flex h-full flex-col">
      <div className="flex h-14 items-center gap-2.5 px-4">
        <img src={logo} alt="" className="h-9 w-9 shrink-0 rounded-lg bg-white p-0.5 ring-1 ring-zinc-200 dark:ring-0" draggable={false} />
        <div className="leading-tight">
          <div className="text-sm font-semibold text-zinc-900 dark:text-zinc-50">PilotBlox</div>
          <div className="text-[11px] text-zinc-500 dark:text-zinc-400">
            {coreVersion ? t("app.coreVersion", { version: coreVersion }) : t("app.coreUnavailable")}
          </div>
        </div>
      </div>
      <nav className="flex-1 space-y-6 overflow-y-auto px-3 py-4">
        <div className="space-y-0.5">
          <NavItem href="#/" icon={FolderGit2} label={t("nav.projects")} active={route.page === "projects"} onClick={close} />
          <NavItem
            href="#/notifications"
            icon={Bell}
            label={t("nav.notifications")}
            active={route.page === "notifications"}
            onClick={close}
            trailing={unread > 0 ? <span className="rounded-full bg-amber-500 px-1.5 text-[11px] font-semibold text-zinc-950">{unread}</span> : undefined}
          />
          <NavItem href="#/ideas" icon={Lightbulb} label={t("nav.ideas")} active={route.page === "ideas"} onClick={close} />
          <NavItem href="#/key" icon={KeyRound} label={t("nav.key")} active={route.page === "key"} onClick={close} />
          <NavItem href="#/account" icon={UserRound} label={t("nav.account")} active={route.page === "account"} onClick={close} />
        </div>
        {projects && projects.length > 0 && (
          <div className="space-y-0.5">
            {projects.map((project) => (
              <NavItem
                key={project.path}
                href={projectHref(project.path)}
                icon={Gamepad2}
                label={project.name}
                active={(route.page === "project" || route.page === "dashboard" || route.page === "launch") && route.path === project.path}
                onClick={close}
                trailing={<Dot tone={!project.exists ? "red" : project.uncommitted > 0 ? "amber" : "green"} />}
              />
            ))}
          </div>
        )}
      </nav>
      <div className="space-y-2 border-t border-zinc-200 p-3 dark:border-zinc-800">
        {bridge && (
          <a href="#/account" className="focus-ring flex items-center gap-2 rounded-lg px-2.5 py-1.5 text-sm text-zinc-600 dark:text-zinc-400">
            <Dot tone={bridge.state === "connected" ? "green" : bridge.state === "signed_out" ? "neutral" : "amber"} />
            {bridge.state === "retrying" ? t("bridge.retrying", { seconds: bridge.wait_seconds }) : t(`bridge.${bridge.state}`)}
          </a>
        )}
        {update && (
          <div className="mx-1 space-y-1.5 rounded-lg bg-brand-yellow/15 p-2.5 text-sm ring-1 ring-brand-yellow/50">
            <p className="font-medium text-zinc-900 dark:text-zinc-100">{t("update.available", { version: update.version })}</p>
            {updateError && <p className="text-xs text-red-600 dark:text-red-400">{updateError}</p>}
            <Button size="sm" variant="primary" icon={Download} disabled={installing} onClick={() => void install()}>
              {installing ? t("update.installing") : t("update.install")}
            </Button>
          </div>
        )}
        <label className="flex items-center justify-between gap-2 px-2.5 text-sm text-zinc-600 dark:text-zinc-400">
          {t("app.language")}
          <select className="input py-1" value={language} onChange={(e) => setLanguage(e.target.value as Language)}>
            {LANGUAGES.map((code) => (
              <option key={code} value={code}>
                {LANGUAGE_NAMES[code]}
              </option>
            ))}
          </select>
        </label>
        <Button variant="ghost" className="w-full justify-start" icon={theme === "dark" ? Sun : Moon} onClick={toggleTheme}>
          {theme === "dark" ? t("theme.light") : t("theme.dark")}
        </Button>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen">
      <ApprovalDialog />
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-64 border-r border-zinc-200 bg-white lg:block dark:border-zinc-800 dark:bg-zinc-900">{sidebar}</aside>
      {open && (
        <div className="fixed inset-0 z-40 lg:hidden">
          <div className="absolute inset-0 bg-zinc-950/40 backdrop-blur-sm" onClick={close} />
          <aside className="absolute inset-y-0 left-0 w-72 border-r border-zinc-200 bg-white shadow-xl dark:border-zinc-800 dark:bg-zinc-900">
            <button className="focus-ring absolute right-3 top-3.5 rounded-lg p-1.5 text-zinc-500" onClick={close} aria-label={t("menu.close")}>
              <X className="h-5 w-5" />
            </button>
            {sidebar}
          </aside>
        </div>
      )}
      <div className="lg:pl-64">
        <header className="sticky top-0 z-20 flex h-14 items-center gap-3 border-b border-zinc-200 bg-white/80 px-4 backdrop-blur sm:px-6 lg:hidden dark:border-zinc-800 dark:bg-zinc-950/80">
          <button className="focus-ring rounded-lg p-1.5 text-zinc-600 dark:text-zinc-300" onClick={() => setOpen(true)} aria-label={t("menu.open")}>
            <Menu className="h-5 w-5" />
          </button>
          <img src={logo} alt="" className="h-7 w-7 rounded-md bg-white p-0.5" draggable={false} />
          <span className="text-sm font-semibold">PilotBlox</span>
        </header>
        <main className="mx-auto max-w-7xl px-4 py-8 sm:px-6 lg:px-8">{children}</main>
      </div>
    </div>
  );
}
