// The app's screens, by hash. A game's screens follow the journey: build,
// publish, launch, measure, grow (the idea comes before the game exists).

export const STAGES = ["overview", "build", "publish", "launch", "metrics", "grow"] as const;
export type Stage = (typeof STAGES)[number];

/** The numbered steps of a game's journey; "idea" lives outside the game. */
export const JOURNEY = ["idea", "build", "publish", "launch", "metrics", "grow"] as const;
export type JourneyStep = (typeof JOURNEY)[number];

export const SETTINGS_TABS = ["account", "key", "appearance"] as const;
export type SettingsTab = (typeof SETTINGS_TABS)[number];

export type Route =
  | { page: "home"; create?: boolean }
  | { page: "project"; path: string; stage: Stage }
  | { page: "settings"; tab: SettingsTab }
  | { page: "ideas" }
  | { page: "notifications" }
  | { page: "legal"; kind: "terms" | "privacy" };

function decode(text: string): string | null {
  try {
    return decodeURIComponent(text);
  } catch {
    return null;
  }
}

export function parseRoute(hash: string): Route {
  const project = /^#\/project\/([^/]+)(?:\/([a-z]+))?$/.exec(hash);
  if (project) {
    const path = decode(project[1]);
    const stage = (STAGES as readonly string[]).includes(project[2] ?? "") ? (project[2] as Stage) : "overview";
    return path === null ? { page: "home" } : { page: "project", path, stage };
  }
  // Older links (notices, bookmarks) to the launch screen and the dashboard.
  const old = /^#\/(launch|dashboard)\/(.+)$/.exec(hash);
  if (old) {
    const path = decode(old[2]);
    return path === null ? { page: "home" } : { page: "project", path, stage: old[1] === "launch" ? "launch" : "metrics" };
  }
  if (hash.startsWith("#/settings/")) {
    const tab = hash.slice("#/settings/".length);
    return { page: "settings", tab: (SETTINGS_TABS as readonly string[]).includes(tab) ? (tab as SettingsTab) : "account" };
  }
  if (hash.startsWith("#/key")) return { page: "settings", tab: "key" };
  if (hash.startsWith("#/account") || hash.startsWith("#/settings")) return { page: "settings", tab: "account" };
  if (hash.startsWith("#/legal/terms")) return { page: "legal", kind: "terms" };
  if (hash.startsWith("#/legal/privacy")) return { page: "legal", kind: "privacy" };
  if (hash.startsWith("#/ideas")) return { page: "ideas" };
  if (hash.startsWith("#/notifications")) return { page: "notifications" };
  if (hash.startsWith("#/new")) return { page: "home", create: true };
  return { page: "home" };
}

export function projectHref(path: string, stage: Stage = "overview"): string {
  const base = `#/project/${encodeURIComponent(path)}`;
  return stage === "overview" ? base : `${base}/${stage}`;
}

export function settingsHref(tab: SettingsTab): string {
  return `#/settings/${tab}`;
}

/** Where a journey step opens for a game. */
export function stepHref(path: string, step: JourneyStep): string {
  return step === "idea" ? "#/ideas" : projectHref(path, step);
}
