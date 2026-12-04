// The app's screens, by hash. A game's screens follow the journey: idea,
// build, test, publish, launch, measure, grow.

/** "code" is the game's files, open from any step; the others follow the journey. */
export const STAGES = ["overview", "idea", "build", "test", "publish", "launch", "metrics", "grow", "code"] as const;
export type Stage = (typeof STAGES)[number];

/** The numbered steps of a game's journey. */
export const JOURNEY = ["idea", "build", "test", "publish", "launch", "metrics", "grow"] as const;
export type JourneyStep = (typeof JOURNEY)[number];

export function isJourneyStep(stage: string): stage is JourneyStep {
  return (JOURNEY as readonly string[]).includes(stage);
}

export const SETTINGS_TABS = ["account", "claude", "key", "appearance"] as const;
export type SettingsTab = (typeof SETTINGS_TABS)[number];

export type Route =
  | { page: "home"; create?: boolean }
  | { page: "project"; path: string; stage: Stage; file?: string }
  | { page: "settings"; tab: SettingsTab }
  | { page: "ideas"; id?: string }
  | { page: "tiktok" }
  | { page: "plans" }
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
  const project = /^#\/project\/([^/]+)(?:\/([a-z]+)(?:\/([^/]+))?)?$/.exec(hash);
  if (project) {
    const path = decode(project[1]);
    const stage = (STAGES as readonly string[]).includes(project[2] ?? "") ? (project[2] as Stage) : "overview";
    if (path === null) return { page: "home" };
    // The code screen can open on one file.
    const file = stage === "code" && project[3] ? decode(project[3]) : null;
    return file ? { page: "project", path, stage, file } : { page: "project", path, stage };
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
  const idea = /^#\/ideas\/([0-9a-f-]{36})$/.exec(hash);
  if (idea) return { page: "ideas", id: idea[1] };
  if (hash.startsWith("#/ideas")) return { page: "ideas" };
  if (hash === "#/tiktok") return { page: "tiktok" };
  if (hash.startsWith("#/plans")) return { page: "plans" };
  if (hash.startsWith("#/notifications")) return { page: "notifications" };
  if (hash.startsWith("#/new")) return { page: "home", create: true };
  return { page: "home" };
}

export function projectHref(path: string, stage: Stage = "overview", file?: string): string {
  const base = `#/project/${encodeURIComponent(path)}`;
  if (stage === "overview") return base;
  return file && stage === "code" ? `${base}/code/${encodeURIComponent(file)}` : `${base}/${stage}`;
}

export function settingsHref(tab: SettingsTab): string {
  return `#/settings/${tab}`;
}

/** Where a journey step opens for a game. */
export function stepHref(path: string, step: JourneyStep): string {
  return projectHref(path, step);
}
