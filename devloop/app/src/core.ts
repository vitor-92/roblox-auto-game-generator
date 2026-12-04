// Typed calls to the Rust core (app/src-tauri/src/lib.rs). The core owns
// files, git, the vault and Roblox; this file only names the commands.
import { invoke } from "@tauri-apps/api/core";
import { isMessageKey, type MessageKey } from "./i18n";

export type CommitSummary = {
  id: string;
  short_id: string;
  summary: string;
  message: string;
  author: string;
  time: number;
  parents: number;
};

export type ChangeKind = "added" | "modified" | "deleted" | "renamed";

export type ProjectRow = {
  name: string;
  path: string;
  exists: boolean;
  last_commit: CommitSummary | null;
  uncommitted: number;
};

export type ProjectInfo = { name: string; path: string; last_commit: CommitSummary | null; uncommitted: number };
export type WorkingChange = { path: string; kind: ChangeKind };

export type FileChange = {
  path: string;
  old_path: string | null;
  kind: ChangeKind;
  additions: number;
  deletions: number;
  binary: boolean;
  patch: string;
  truncated: boolean;
};

export type CommitDiff = { commit: CommitSummary; files: FileChange[] };

export type StepKind = "build" | "format" | "lint" | "test";
export type Outcome = "passed" | "failed" | "skipped";
export type Diagnostic = { severity: "error" | "warning"; file: string | null; line: number | null; message: string };
/** `summary` is the English line; `code` and `params` let the app show it in the creator's language. */
export type StepReport = { kind: StepKind; outcome: Outcome; millis: number; summary: string; code?: string; params?: Record<string, string>; diagnostics: Diagnostic[]; output: string };

/** The game's `pilotblox.json`: where it publishes, and the idea it was made from (its server id). */
export type ProjectSettings = { universeId: number | null; placeId: number | null; ideaId?: string | null; audience?: string | null };
export type Published = { version_number: number; live: boolean; attempts: number };

export type Device = { id: string; name: string; createdAt: string; lastSeenAt: string };
export type AccountStatus = { signedIn: boolean; email: string | null; deviceId: string | null; devices: Device[] };

export type BridgeState =
  | { state: "signed_out" }
  | { state: "connecting" }
  | { state: "connected"; since: number }
  | { state: "retrying"; attempt: number; wait_seconds: number; reason: string };

export type ApprovalRequest = { id: number; kind: "publish_saved" | "publish_live" | "create_products"; project: string; details: string[]; reason: string };

export type SessionStatus = "queued" | "running" | "waiting_tool" | "waiting_approval" | "paused" | "done" | "failed" | "stopped";
export type SessionProgress = {
  id: string;
  task: string;
  status: SessionStatus;
  iterations: number;
  /** What the run costs the creator, in dollars (shown as credits). */
  priceUsd: number;
  steps: { tool: string; path?: string; ok: boolean; code?: string }[];
  finalText: string;
  stopCode?: "session_limit" | "daily_limit" | "monthly_limit" | "no_credits" | "max_iterations" | "claude_limit" | "codex_limit";
  /** Ran on the creator's own Claude account (Claude Code on this computer): no credits charged. */
  own?: boolean;
  /** Which of the creator's AI programs ran an own-account run. */
  provider?: "claude" | "codex";
  /** What the AI credits were charged (cost plus margin); null while credits are not charged (beta). */
  chargedUsd?: number | null;
  projectId?: string | null;
  createdAt: string;
};

/** The creator's Claude Code on this computer (never the account's e-mail or credentials). */
/** Who pays for the agent on this computer: PilotBlox credits, or the creator's own Claude or ChatGPT plan. */
export type AiAccount = "credits" | "claude" | "codex";
/** Who makes game page images: PilotBlox credits or the creator's ChatGPT plan (Claude makes no images). */
export type ImageAccount = "credits" | "codex";
export type ClaudeStatus = { found: boolean; signedIn: boolean; method: string | null; plan: string | null; version: string | null };

export type ScheduleKind = "cycle" | "analysis";
export type ScheduleRow = {
  id: string;
  projectId: string;
  projectName: string;
  kind: ScheduleKind;
  weekday: number | null;
  hour: number;
  minute: number;
  timezone: string;
  enabled: boolean;
  lastRun: { at: string; status: "started" | "missed" | "refused"; code: string | null; sessionId: string | null } | null;
};
export type ScheduleInput = { kind: ScheduleKind; hour: number; minute: number; weekday: number | null; timezone: string; enabled: boolean };

export type AutonomyCycle = { seq: number; sessionId: string | null; outcome: string | null; summary: string; priceUsd: number; commit: { id: string; shortId: string; summary: string } | null };
export type AutonomyRun = {
  id: string;
  projectId: string;
  projectName: string;
  maxCycles: number;
  status: "running" | "done" | "stopped";
  stopReason: string | null;
  createdAt: string;
  cycles: AutonomyCycle[];
};

export type TelemetryGame = { id: string; projectId: string; name: string; tokenHint: string; createdAt: string; revoked: boolean; lastDay: string | null };
export type MetricDay = { day: string; sums: Record<string, number>; maxes: Record<string, number>; errors: Record<string, number> };

export type DaySummary = {
  day: string;
  players: number;
  newPlayers: number;
  sessions: number;
  sessionMinutes: number | null;
  playersMax: number;
  robux: number;
  errors: number;
  d1: number | null;
  d7: number | null;
};
export type MetricsSummary = {
  from: string;
  to: string;
  days: DaySummary[];
  totals: { players: number; newPlayers: number; sessions: number; sessionMinutes: number | null; robux: number; errors: number };
  retention: { d1: number | null; d7: number | null };
  funnels: { name: string; steps: { index: number; step: string; count: number; ofFirst: number | null }[] }[];
  robuxByProduct: { productId: string; robux: number }[];
  errorsByVersion: { version: string; errors: number }[];
  topErrors: { message: string; count: number }[];
  events: { name: string; count: number }[];
};

export type Notice = { id: string; kind: string; title: string; body: string; params: Record<string, string | number | boolean>; read: boolean; createdAt: string };
export type Notices = { unread: number; notifications: Notice[] };

export type SpendLimits = { sessionUsd: number; dailyUsd: number; monthlyUsd: number };
export type WalletEntry = {
  kind: "topup" | "bonus" | "charge" | "expire" | "reversal" | "restored";
  amountUsd: number;
  balanceAfterUsd: number;
  unpaidUsd: number;
  sessionId: string | null;
  usage: "agent_turn" | "idea" | "image" | null;
  /** The agent run a charge paid for: what kind of run, and in which game (the app's project id). */
  sessionKind?: SessionKind | null;
  projectId?: string | null;
  createdAt: string;
};
export type WalletSummary = {
  enforced: boolean;
  balanceUsd: number;
  estimateUsd: number;
  lots: { source: "topup" | "bonus"; amountUsd: number; remainingUsd: number; expiresAt: string }[];
  entries: WalletEntry[];
  topUps: TopUps | null;
};
export type KitItem = { id: string; title: string; copy: string | null; link: string; steps: string[]; warnings: string[] };
export type ProductSpec = { key: string; name: string; price: number; description?: string };
export type LaunchOverview = {
  universeId: number | null;
  placeId: number | null;
  products: ProductSpec[] | null;
  productsProblem: "missing" | "invalid" | null;
  passes: ProductSpec[] | null;
  passesProblem: "missing" | "invalid" | null;
  page: { name: string; description: string; languages: string[]; icon: string | null; thumbnails: { file: string; altText: string }[] } | null;
  pageProblem: "missing" | "invalid" | null;
  questionnaireAnswers: number;
  kit: KitItem[];
};
export type AdCampaign = { id: string; name: string; status: string; delivery_status: string; daily_budget_usd: number };
export type AdsOverview = { ceilingUsd: number; campaigns: AdCampaign[]; problem: "no_ids" | "no_key" | "forbidden" | null };
export type ProductsPlan = { create: ProductSpec[]; reuse: { key: string; id: number }[]; token: string };
export type LicenseStatus = {
  mode: "full" | "reader";
  plan: string | null;
  features: string[];
  /** Unix seconds. */
  expiresAt: number | null;
  reason: "signed_out" | "no_plan" | "expired" | "invalid" | null;
  offline: boolean;
};
export type AutoTopUp = { enabled: boolean; thresholdUsd: number; amountUsd: number; acceptUsedCredit?: boolean };
export type TopUpRow = {
  id: string;
  kind: "manual" | "auto";
  amountUsd: number;
  status: "pending" | "paid" | "failed" | "reversed";
  createdAt: string;
  /** What of it can be refunded now (unused credit, within the refund window); 0 when nothing. */
  refundableUsd: number;
  refundUntil: string | null;
  refund: { status: "requested" | "approved" | "rejected" | "failed"; amountUsd: number } | null;
};
export type TopUps = {
  configured: boolean;
  amountsUsd: number[];
  cap: { perTopUpUsd: number; windowUsd: number; usedUsd: number; established: boolean };
  auto: AutoTopUp;
  blocked: boolean;
  frozen: boolean;
  refundDays: number;
  recent: TopUpRow[];
};
export type UsageSummary = { limits: SpendLimits; todayUsd: number; monthUsd: number; ranges: Record<keyof SpendLimits, [number, number]> };

export type IdeaVerdict = "toy_test" | "review" | "revise" | "discard" | "fails_requirement";
export type GameIdea = {
  title: string;
  pitch: string;
  coreAction: string;
  firstMinute: string;
  loop: string;
  comeBack: string;
  social: string;
  monetization: string;
  risks: string;
};
export type IdeaCriterion = { id: string; label: string; score: number; reason: string };
/** An idea being written on the server: its stage, the fields written so far, then the scored idea. */
export type IdeaJob = {
  stage: "concept" | "scoring" | "second_opinion" | "done" | "failed";
  seconds: number;
  partial: Partial<Record<keyof GameIdea | "changes", string>>;
  idea?: ScoredIdea;
  error?: { code: string; message: string };
};

/** What a run of the agent is for; the server picks its instructions from it. */
/** `board_check` fills the improvement board's backlog; `card` does one card of it. */
export type SessionKind = "cycle" | "first_build" | "launch_prepare" | "analysis" | "fix" | "board_check" | "card" | "showcase_study";
/** A card of the improvement board, as the server rewrote it (`polishCard`). */
export type CardDraft = { title: string; detail: string; why: string; size: "S" | "M" | "L"; human: boolean };
/** The polish job: like an idea job, its result is the card. */
export type PolishJob = Omit<IdeaJob, "idea"> & { idea?: CardDraft };

/** `revisionOf` is the idea this one improved, and `changes` what changed in the game. */
export type ScoredIdea = { id: string; idea: GameIdea; total: number; verdict: IdeaVerdict; criteria: IdeaCriterion[]; failedRequirements: string[]; createdAt?: string; revisionOf?: string | null; changes?: string | null };

export type KeyStatus = { saved: boolean; hint: string | null };
/** One picture of the game's gallery (an image straight in assets/). */
export type GalleryImage = { file: string; width: number | null; height: number | null; kind: "icon" | "thumbnail"; modified: number };
/** The creator's own Roblox sign-in (decision 14), without the session itself. */
export type RobloxAccount = { id: number; name: string; displayName: string };
export type RobloxStatus = { signedIn: boolean; account: RobloxAccount | null; ended: boolean };
export type FileList = { files: { path: string; size: number }[]; truncated: boolean };
export type FileText = { path: string; text: string | null; size: number; binary: boolean; tooLarge: boolean; hash: string };
export type RemoteStatus = { url: string | null; branch: string | null; autoSync: boolean; ahead: number; behind: number };
export type Experience = { universeId: number; placeId: number; name: string | null };
export type MadeImage = { kind: "icon" | "thumbnail"; size: string; png: string; priceUsd: number; own?: "codex" };
export type SyncReport = { outcome: "up_to_date" | "pushed" | "pulled"; commits: number };
export type KeyAction = "publish_place" | "developer_products" | "game_page_images";
export type KeyProblem =
  | { code: "rejected" | "disabled" | "expired" }
  | { code: "missing"; action: KeyAction; scope: string; operations: string[]; message: string };
export type KeyReport = { name: string | null; expiration_time: string | null; problems: KeyProblem[] };

/** An error from the core: `{code, message}`, or anything else thrown. */
export type CoreError = { code: string; message: string };

export function asCoreError(reason: unknown): CoreError {
  if (reason && typeof reason === "object" && "code" in reason && "message" in reason) {
    return { code: String(reason.code), message: String(reason.message) };
  }
  return { code: "unknown", message: reason instanceof Error ? reason.message : String(reason) };
}

/** The message key for an error code, `error.unknown` when there is none. */
export function errorKey(error: CoreError): MessageKey {
  const key = `error.${error.code}`;
  return isMessageKey(key) ? key : "error.unknown";
}

/** A newer version on the update feed; `mandatory` when the app may not go on without it. */
export type UpdateInfo = { version: string; notes: string | null; mandatory: boolean; current: string };

/** Where Roblox Studio is on this computer (`path` null when not found; `custom` when the creator picked it). */
export type StudioInstall = { path: string | null; custom: boolean };

export const core = {
  listProjects: () => invoke<ProjectRow[]>("list_projects"),
  defaultGamesFolder: () => invoke<string | null>("default_games_folder"),
  createProject: (parent: string, name: string) => invoke<ProjectInfo>("create_project", { parent, name }),
  addProject: (path: string) => invoke<ProjectInfo>("add_project", { path }),
  forgetProject: (path: string) => invoke<boolean>("forget_project", { path }),
  history: (path: string, limit = 100) => invoke<CommitSummary[]>("project_history", { path, limit }),
  commitDiff: (path: string, id: string) => invoke<CommitDiff>("commit_diff", { path, id }),
  workingChanges: (path: string) => invoke<WorkingChange[]>("working_changes", { path }),
  commitChanges: (path: string, message: string) => invoke<CommitSummary | null>("commit_changes", { path, message }),
  revertCommit: (path: string, id: string) => invoke<CommitSummary>("revert_commit", { path, id }),
  runChecks: (path: string) => invoke<StepReport[]>("run_checks", { path }),
  projectSettings: (path: string) => invoke<ProjectSettings>("project_settings", { path }),
  saveProjectSettings: (path: string, settings: ProjectSettings) => invoke<ProjectSettings>("save_project_settings", { path, settings }),
  linkIdea: (path: string, ideaId: string) => invoke<ProjectSettings>("link_idea", { path, ideaId }),
  publish: (path: string, live: boolean, confirmedPlace: number | null) => invoke<Published>("publish", { path, live, confirmedPlace }),
  bridgeStatus: () => invoke<BridgeState>("bridge_status"),
  pendingApproval: () => invoke<ApprovalRequest | null>("pending_approval"),
  decideApproval: (id: number, approve: boolean) => invoke<boolean>("decide_approval", { id, approve }),
  /** Starts a run in the game at `path` (each run keeps its own game, so two games can run at once). */
  startSession: (task: string, kind: SessionKind = "cycle", path?: string) => invoke<{ id: string }>("start_session", { task, kind, path: path ?? null }),
  listSessions: () => invoke<{ sessions: SessionProgress[] }>("list_sessions"),
  sessionProgress: (id: string) => invoke<SessionProgress>("session_progress", { id }),
  stopSession: (id: string) => invoke<unknown>("stop_session", { id }),
  claudeStatus: () => invoke<ClaudeStatus>("claude_status"),
  openClaudeSetupPage: () => invoke<void>("open_claude_setup_page"),
  ownClaudeOn: () => invoke<boolean>("own_claude_on"),
  codexStatus: () => invoke<ClaudeStatus>("codex_status"),
  openCodexSetupPage: () => invoke<void>("open_codex_setup_page"),
  aiAccount: () => invoke<AiAccount>("ai_account"),
  setAiAccount: (account: AiAccount) => invoke<AiAccount>("set_ai_account", { account }),
  imageAccount: () => invoke<ImageAccount>("image_account"),
  setImageAccount: (account: ImageAccount) => invoke<ImageAccount>("set_image_account", { account }),
  setOwnClaude: (on: boolean) => invoke<boolean>("set_own_claude", { on }),
  newIdea: (theme: string, language: string, audience = "") => invoke<{ jobId: string }>("new_idea", { theme, language, audience }),
  reviewIdea: (id: string, focus: string, language: string, change = "", audience = "") => invoke<{ jobId: string }>("review_idea", { id, focus, language, change, audience }),
  ideaJob: (id: string) => invoke<IdeaJob>("idea_job", { id }),
  polishCard: (text: string, game: string, audience: string, language: string) => invoke<{ jobId: string }>("polish_card", { text, game, audience, language }),
  polishJob: (id: string) => invoke<PolishJob>("idea_job", { id }),
  setProjectAudience: (path: string, audience: string) => invoke<ProjectSettings>("set_project_audience", { path, audience }),
  /** Tests approved automatically: cloud tests without asking, Studio opened for a play test. */
  autoTests: () => invoke<boolean>("auto_tests"),
  setAutoTests: (on: boolean) => invoke<boolean>("set_auto_tests", { on }),
  subscribe: (plan: string) => invoke<string>("subscribe", { plan }),
  upgradePlan: (plan: string) => invoke<{ ok: boolean }>("upgrade_plan", { plan }),
  billingStatus: () => invoke<{ plan: string; status: string; graceUntil: string | null; periodEnd: string | null; cancelScheduled?: boolean }>("billing_status"),
  listIdeas: () => invoke<{ ideas: ScoredIdea[] }>("list_ideas"),
  usage: () => invoke<UsageSummary>("usage"),
  wallet: () => invoke<WalletSummary>("wallet"),
  licenseStatus: () => invoke<LicenseStatus>("license_status"),
  launchOverview: (path: string) => invoke<LaunchOverview>("launch_overview", { path }),
  launchImage: (path: string, file: string) => invoke<string>("launch_image", { path, file }),
  launchProductsPlan: (path: string) => invoke<ProductsPlan>("launch_products_plan", { path }),
  launchProductsApply: (path: string, token: string) => invoke<{ created: number; reused: number }>("launch_products_apply", { path, token }),
  robloxStudioApiAccess: (path: string) => invoke<void>("roblox_studio_api_access", { path }),
  robloxQuestionnaireFetch: (path: string) => invoke<{ questions: number }>("roblox_questionnaire_fetch", { path }),
  robloxQuestionnairePreview: (path: string) => invoke<{ labels: string[]; canSubmit: boolean; notes: string }>("roblox_questionnaire_preview", { path }),
  robloxQuestionnaireSubmit: (path: string, confirmedUniverse: number) => invoke<{ submissionId: string }>("roblox_questionnaire_submit", { path, confirmedUniverse }),
  launchPassesPlan: (path: string) => invoke<ProductsPlan>("launch_passes_plan", { path }),
  launchPassesApply: (path: string, token: string) => invoke<{ created: number; reused: number }>("launch_passes_apply", { path, token }),
  launchImages: (path: string, confirmedPlace: number) => invoke<{ icon: number | null; thumbnails: number[] }>("launch_images", { path, confirmedPlace }),
  openCreatorHub: (url: string) => invoke<void>("open_creator_hub", { url }),
  adsOverview: (path: string) => invoke<AdsOverview>("ads_overview", { path }),
  adsSetCeiling: (path: string, ceilingUsd: number) => invoke<number>("ads_set_ceiling", { path, ceilingUsd }),
  adsCreate: (path: string, draft: { name: string; dailyBudgetUsd: number; days: number; creativeAssetIds: number[]; startTime: string; paymentType: string }) => invoke<AdCampaign>("ads_create", { path, ...draft }),
  adsSetStatus: (path: string, campaignId: string, active: boolean) => invoke<AdCampaign>("ads_set_status", { path, campaignId, active }),
  checkUpdate: () => invoke<UpdateInfo | null>("check_update"),
  installUpdate: () => invoke<void>("install_update"),
  walletTopup: (amountUsd: number, acceptUsedCredit: boolean) => invoke<string>("wallet_topup", { amountUsd, acceptUsedCredit }),
  refundTopup: (topupId: string) => invoke<{ refundUsd: number; status: string }>("refund_topup", { topupId }),
  setAutoTopup: (settings: AutoTopUp) => invoke<AutoTopUp>("set_auto_topup", { settings }),
  setLimits: (limits: SpendLimits) => invoke<UsageSummary>("set_limits", { limits }),
  projectId: (path: string) => invoke<string>("project_id", { path }),
  schedules: () => invoke<{ schedules: ScheduleRow[] }>("schedules"),
  saveSchedule: (path: string, schedule: ScheduleInput) => invoke<{ id: string }>("save_schedule", { path, schedule }),
  deleteSchedule: (id: string) => invoke<unknown>("delete_schedule", { id }),
  setTrayLabels: (open: string, quit: string) => invoke<void>("set_tray_labels", { open, quit }),
  autonomyStart: (path: string, maxCycles: number) => invoke<{ id: string }>("autonomy_start", { path, maxCycles }),
  autonomyRuns: () => invoke<{ runs: AutonomyRun[] }>("autonomy_runs"),
  autonomyStop: (id: string) => invoke<unknown>("autonomy_stop", { id }),
  telemetryList: () => invoke<{ games: TelemetryGame[] }>("telemetry_list"),
  telemetryCreate: (path: string) => invoke<{ id: string; token: string }>("telemetry_create", { path }),
  telemetryRevoke: (id: string) => invoke<unknown>("telemetry_revoke", { id }),
  telemetryInstall: (id: string) => invoke<{ ok: true; files: string[]; commit: string | null }>("telemetry_install", { id }),
  telemetryDays: (id: string) => invoke<{ days: MetricDay[] }>("telemetry_days", { id }),
  telemetrySummary: (id: string) => invoke<MetricsSummary>("telemetry_summary", { id }),
  exportAccount: () => invoke<string>("export_account"),
  deleteAccount: (confirmEmail: string) => invoke<AccountStatus>("delete_account", { confirmEmail }),
  notifications: () => invoke<Notices>("notifications"),
  notificationsRead: () => invoke<Notices>("notifications_read"),
  setAgentProject: (path: string) => invoke<string>("set_agent_project", { path }),
  accountStatus: () => invoke<AccountStatus>("account_status"),
  signInStart: (email: string) => invoke<void>("sign_in_start", { email }),
  signInVerify: (email: string, code: string, deviceName: string, acceptTerms: boolean) => invoke<AccountStatus>("sign_in_verify", { email, code, deviceName, acceptTerms }),
  signOut: () => invoke<AccountStatus>("sign_out"),
  removeDevice: (deviceId: string) => invoke<AccountStatus>("remove_device", { deviceId }),
  keyStatus: () => invoke<KeyStatus>("key_status"),
  saveKey: (key: string) => invoke<KeyStatus>("save_key", { key }),
  forgetKey: () => invoke<KeyStatus>("forget_key"),
  robloxStatus: () => invoke<RobloxStatus>("roblox_status"),
  robloxSignIn: () => invoke<RobloxAccount>("roblox_sign_in"),
  robloxSignOut: () => invoke<RobloxStatus>("roblox_sign_out"),
  robloxCreateExperience: (path: string, name: string) => invoke<{ universeId: number; placeId: number }>("roblox_create_experience", { path, name }),
  robloxPageText: (path: string, confirmedUniverse: number) => invoke<{ name: string; languages: string[] }>("roblox_page_text", { path, confirmedUniverse }),
  robloxServerSize: (path: string, confirmedUniverse: number) => invoke<number>("roblox_server_size", { path, confirmedUniverse }),
  robloxMakePublic: (path: string, confirmedUniverse: number) => invoke<null>("roblox_make_public", { path, confirmedUniverse }),
  projectFiles: (path: string) => invoke<FileList>("project_files", { path }),
  readProjectFile: (path: string, file: string) => invoke<FileText>("read_project_file", { path, file }),
  writeProjectFile: (path: string, file: string, text: string, expected: string | null) => invoke<FileText>("write_project_file", { path, file, text, expected }),
  headFile: (path: string, file: string) => invoke<string | null>("head_file", { path, file }),
  workingDiff: (path: string) => invoke<FileChange[]>("working_diff", { path }),
  discardChange: (path: string, file: string) => invoke<void>("discard_change", { path, file }),
  repoRemote: (path: string) => invoke<RemoteStatus>("repo_remote", { path }),
  setRepoRemote: (path: string, url: string | null, autoSync: boolean) => invoke<RemoteStatus>("set_repo_remote", { path, url, autoSync }),
  syncRepo: (path: string, auto: boolean) => invoke<SyncReport | null>("sync_repo", { path, auto }),
  gitTokenStatus: () => invoke<KeyStatus>("git_token_status"),
  createGithubRepo: (path: string) => invoke<{ repo: { fullName: string; htmlUrl: string; cloneUrl: string }; pushed: boolean }>("create_github_repo", { path }),
  openGithubTokenPage: () => invoke<void>("open_github_token_page"),
  saveGitToken: (token: string) => invoke<KeyStatus>("save_git_token", { token }),
  forgetGitToken: () => invoke<KeyStatus>("forget_git_token"),
  newImage: (kind: "icon" | "thumbnail", title: string, about: string, scene: string) => invoke<MadeImage>("new_image", { kind, title, about, scene }),
  saveProjectImage: (path: string, file: string, png: string) => invoke<string>("save_project_image", { path, file, png }),
  projectImages: (path: string) => invoke<GalleryImage[]>("project_images", { path }),
  deleteProjectImage: (path: string, file: string) => invoke<null>("delete_project_image", { path, file }),
  resolveExperience: (link: string) => invoke<Experience>("resolve_experience", { link }),
  studioStatus: (path: string) => invoke<unknown>("studio_status", { path }),
  studioPlay: (path: string, start: boolean) => invoke<unknown>("studio_play", { path, start }),
  studioInstall: () => invoke<StudioInstall>("studio_install"),
  setStudioPath: (path: string | null) => invoke<StudioInstall>("set_studio_path", { path }),
  launchStudio: () => invoke<void>("launch_studio"),
  openInStudio: (path: string) => invoke<{ opened: boolean; placeId: number }>("open_in_studio", { path }),
  studioOutput: (path: string) => invoke<unknown>("studio_output", { path }),
  serverHost: () => invoke<string>("server_host"),
  checkKey: () => invoke<KeyReport>("check_key"),
};
