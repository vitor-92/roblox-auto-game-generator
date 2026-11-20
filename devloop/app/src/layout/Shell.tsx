import { invoke } from "@tauri-apps/api/core";
import clsx from "clsx";
import {
  Gamepad2,
  LayoutDashboard,
  Lightbulb,
  Menu,
  Moon,
  Orbit,
  RefreshCw,
  Sun,
  X,
  type LucideIcon,
} from "lucide-react";
import { useEffect, useState, type ReactNode } from "react";
import type { PortfolioOverview } from "../types";
import { timeAgo } from "../format";
import { Button, Dot, type Tone } from "../ui";

export type Route = { page: "overview" } | { page: "game"; slot: string } | { page: "ideas" };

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

type Theme = "light" | "dark";

function useTheme(): [Theme, () => void] {
  const [theme, setTheme] = useState<Theme>(() => {
    try {
      const saved = localStorage.getItem("devloop.theme");
      if (saved === "light" || saved === "dark") return saved;
    } catch {
      // ignore
    }
    return window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
  });
  useEffect(() => {
    document.documentElement.classList.toggle("dark", theme === "dark");
    try {
      localStorage.setItem("devloop.theme", theme);
    } catch {
      // ignore
    }
  }, [theme]);
  return [theme, () => setTheme(theme === "dark" ? "light" : "dark")];
}

const STATUS_TONE: Record<string, Tone> = {
  live: "green",
  "private-test": "amber",
  building: "blue",
  planned: "neutral",
  empty: "neutral",
  dead: "red",
};

function NavItem({ href, icon: Icon, label, active, onClick }: { href: string; icon: LucideIcon; label: string; active: boolean; onClick: () => void }) {
  return (
    <a
      href={href}
      onClick={onClick}
      className={clsx(
        "focus-ring flex items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm font-medium transition-colors",
        active
          ? "bg-zinc-100 text-zinc-900 dark:bg-zinc-800 dark:text-zinc-50"
          : "text-zinc-600 hover:bg-zinc-100/70 hover:text-zinc-900 dark:text-zinc-400 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100",
      )}
    >
      <Icon className="h-4 w-4" />
      {label}
    </a>
  );
}

export function Shell({
  route,
  data,
  loading,
  onRefresh,
  children,
}: {
  route: Route;
  data: PortfolioOverview | null;
  loading: boolean;
  onRefresh: () => void;
  children: ReactNode;
}) {
  const [theme, toggleTheme] = useTheme();
  const coreVersion = useCoreVersion();
  const [open, setOpen] = useState(false);
  const close = () => setOpen(false);

  const sidebar = (
    <div className="flex h-full flex-col">
      <div className="flex h-14 items-center gap-2.5 px-4">
        <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-gradient-to-br from-indigo-500 to-violet-600 text-white shadow-sm">
          <Orbit className="h-[18px] w-[18px]" />
        </div>
        <div className="leading-tight">
          <div className="text-sm font-semibold text-zinc-900 dark:text-zinc-50">DevLoop</div>
          <div className="text-[11px] text-zinc-500 dark:text-zinc-400">{coreVersion ? `Core ${coreVersion} · preview` : "Preview"}</div>
        </div>
      </div>
      <nav className="flex-1 space-y-6 overflow-y-auto px-3 py-4">
        <div className="space-y-0.5">
          <NavItem href="#/" icon={LayoutDashboard} label="Visão geral" active={route.page === "overview"} onClick={close} />
          <NavItem href="#/ideas" icon={Lightbulb} label="Ideias" active={route.page === "ideas"} onClick={close} />
        </div>
        <div>
          <div className="px-2.5 pb-1.5 text-[11px] font-semibold uppercase tracking-wider text-zinc-400 dark:text-zinc-500">Jogos</div>
          <div className="space-y-0.5">
            {data?.games.map((game) => (
              <a
                key={game.slot.slot}
                href={`#/game/${game.slot.slot}`}
                onClick={close}
                className={clsx(
                  "focus-ring flex items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-sm transition-colors",
                  route.page === "game" && route.slot === game.slot.slot
                    ? "bg-zinc-100 font-medium text-zinc-900 dark:bg-zinc-800 dark:text-zinc-50"
                    : "text-zinc-600 hover:bg-zinc-100/70 dark:text-zinc-400 dark:hover:bg-zinc-800/60",
                )}
              >
                <span className="flex min-w-0 items-center gap-2.5">
                  <Gamepad2 className="h-4 w-4 shrink-0" />
                  <span className="truncate">{game.slot.game ?? game.slot.slot}</span>
                </span>
                <Dot tone={STATUS_TONE[game.slot.status]} />
              </a>
            ))}
            {!data && <div className="px-2.5 py-2 text-sm text-zinc-400">Carregando...</div>}
          </div>
        </div>
      </nav>
      <div className="border-t border-zinc-200 p-3 dark:border-zinc-800">
        <Button variant="ghost" className="w-full justify-start" icon={theme === "dark" ? Sun : Moon} onClick={toggleTheme}>
          {theme === "dark" ? "Tema claro" : "Tema escuro"}
        </Button>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen">
      {/* Desktop sidebar */}
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-64 border-r border-zinc-200 bg-white lg:block dark:border-zinc-800 dark:bg-zinc-900">
        {sidebar}
      </aside>

      {/* Mobile drawer */}
      {open && (
        <div className="fixed inset-0 z-40 lg:hidden">
          <div className="absolute inset-0 bg-zinc-950/40 backdrop-blur-sm" onClick={close} />
          <aside className="absolute inset-y-0 left-0 w-72 border-r border-zinc-200 bg-white shadow-xl dark:border-zinc-800 dark:bg-zinc-900">
            <button className="focus-ring absolute right-3 top-3.5 rounded-lg p-1.5 text-zinc-500" onClick={close} aria-label="Fechar menu">
              <X className="h-5 w-5" />
            </button>
            {sidebar}
          </aside>
        </div>
      )}

      <div className="lg:pl-64">
        <header className="sticky top-0 z-20 flex h-14 items-center justify-between gap-3 border-b border-zinc-200 bg-white/80 px-4 backdrop-blur sm:px-6 dark:border-zinc-800 dark:bg-zinc-950/80">
          <div className="flex items-center gap-2">
            <button className="focus-ring rounded-lg p-1.5 text-zinc-600 lg:hidden dark:text-zinc-300" onClick={() => setOpen(true)} aria-label="Abrir menu">
              <Menu className="h-5 w-5" />
            </button>
            <span className="text-sm text-zinc-500 dark:text-zinc-400">
              {data ? `Dados de exemplo · ${timeAgo(data.generatedAt)}` : "Carregando..."}
            </span>
          </div>
          <Button size="sm" icon={RefreshCw} onClick={onRefresh} disabled={loading} className={loading ? "[&>svg]:animate-spin" : ""}>
            {loading ? "Atualizando" : "Atualizar"}
          </Button>
        </header>
        <main className="mx-auto max-w-7xl px-4 py-8 sm:px-6 lg:px-8">{children}</main>
      </div>
    </div>
  );
}
