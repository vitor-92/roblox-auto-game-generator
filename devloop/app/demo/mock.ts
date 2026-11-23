// Demo data for looking at the interface in a browser, without the Rust core
// or the server: `npm run dev`, then http://localhost:1420/?demo (or
// ?demo=fresh for a first run; &lang=pt, &theme=dark). Loaded only by the dev
// server (see main.tsx); it is not part of the app that ships.
import type { CommitSummary, DaySummary, MetricsSummary, ScoredIdea, SessionProgress } from "../src/core";
import { codeAnswers } from "./code";

const query = new URLSearchParams(window.location.search);
const fresh = query.get("demo") === "fresh";
const lang = query.get("lang");
const theme = query.get("theme");
if (lang) localStorage.setItem("pilotblox.language", lang);
if (theme) {
  localStorage.setItem("pilotblox.theme", theme);
  document.documentElement.classList.toggle("dark", theme === "dark");
}

const GAME = "C:\\Games\\pet-bakery-rush";
const OTHER = "C:\\Games\\cloud-kingdom";
const now = Math.floor(Date.now() / 1000);

const commit = (n: number, summary: string, hoursAgo: number, author = "PilotBlox"): CommitSummary => ({
  id: `${n}`.padStart(40, "a"),
  short_id: `a${n}f3c2e`.slice(0, 7),
  summary,
  message: summary,
  author,
  time: now - hoursAgo * 3600,
  parents: 1,
});

const HISTORY: CommitSummary[] = [
  commit(9, "Daily order streak with a growing reward", 2),
  commit(8, "Customers queue outside when the bakery is full", 9),
  commit(7, "Fix: oven timer kept running after leaving the game", 26),
  commit(6, "Pet helpers carry trays to the counter", 31),
  commit(5, "Shop: three starter products and the receipt check", 50),
  commit(4, "Telemetry kit installed", 52),
  commit(3, "First playable: bake, serve, earn coins", 74),
  commit(2, "Game plan and first-minute script", 80, "Ana"),
  commit(1, "New game", 81, "Ana"),
];

const days: DaySummary[] = Array.from({ length: 30 }, (_, i) => {
  const date = new Date(Date.now() - (29 - i) * 86_400_000).toISOString().slice(0, 10);
  const wave = Math.sin(i / 3.2) * 0.12 + (i % 7 >= 5 ? 0.25 : 0);
  const players = Math.round((180 + i * 34) * (1 + wave));
  return {
    day: date,
    players,
    newPlayers: Math.round(players * 0.46),
    sessions: Math.round(players * 1.7),
    sessionMinutes: Math.round((9.5 + i * 0.12 + wave * 4) * 10) / 10,
    playersMax: Math.round(players / 9),
    robux: Math.round(players * (1.1 + i * 0.03)),
    errors: i === 21 ? 64 : Math.round(players * 0.012),
    d1: i === 29 ? null : Math.round((0.21 + i * 0.003 + wave * 0.05) * 1000) / 1000,
    d7: i > 22 ? null : Math.round((0.07 + i * 0.001) * 1000) / 1000,
  };
});
const sum = (pick: (d: DaySummary) => number) => days.reduce((total, d) => total + pick(d), 0);

const SUMMARY: MetricsSummary = {
  from: days[0].day,
  to: days[29].day,
  days,
  totals: { players: sum((d) => d.players), newPlayers: sum((d) => d.newPlayers), sessions: sum((d) => d.sessions), sessionMinutes: 11.8, robux: sum((d) => d.robux), errors: sum((d) => d.errors) },
  retention: { d1: 0.274, d7: 0.091 },
  funnels: [
    {
      name: "first_minute",
      steps: [
        { index: 1, step: "joined", count: 9120, ofFirst: 1 },
        { index: 2, step: "baked_first_bread", count: 7480, ofFirst: 0.82 },
        { index: 3, step: "served_first_customer", count: 6110, ofFirst: 0.67 },
        { index: 4, step: "bought_first_upgrade", count: 3740, ofFirst: 0.41 },
      ],
    },
  ],
  robuxByProduct: [
    { productId: "golden_oven", robux: 21840 },
    { productId: "pet_helper_pack", robux: 14210 },
    { productId: "coin_boost_2x", robux: 9630 },
  ],
  errorsByVersion: [
    { version: "24", errors: 112 },
    { version: "23", errors: 418 },
  ],
  topErrors: [
    { message: "OvenService: attempt to index nil with 'timer'", count: 64 },
    { message: "PetHelper: path blocked at counter", count: 31 },
  ],
  events: [],
};

const SESSIONS: SessionProgress[] = [
  {
    id: "s3",
    task: "Add a daily order streak: serving 5 orders in a day grows a reward that resets if a day is missed.",
    status: "done",
    iterations: 14,
    priceUsd: 0.41,
    chargedUsd: 0.41,
    projectId: "p1",
    createdAt: new Date(Date.now() - 2 * 3600_000).toISOString(),
    finalText: "Done. The streak is saved per player, shows on the order board and pays 50 coins more each day, up to 7 days. Checks pass: build, format, lint and 23 tests. One change saved: \"Daily order streak with a growing reward\".",
    steps: [
      { tool: "read_file", path: "src/server/Orders.luau", ok: true },
      { tool: "write_file", path: "src/shared/Streak.luau", ok: true },
      { tool: "write_file", path: "src/server/Orders.luau", ok: true },
      { tool: "write_file", path: "tests/Streak.spec.luau", ok: true },
      { tool: "run_checks", ok: true },
      { tool: "commit", ok: true },
    ],
  },
  { id: "s2", task: "Customers should queue outside when all tables are taken.", status: "done", iterations: 9, priceUsd: 0.29, chargedUsd: 0.29, projectId: "p1", createdAt: new Date(Date.now() - 9 * 3600_000).toISOString(), finalText: "", steps: [] },
  { id: "s1", task: "The oven timer keeps running after a player leaves. Find and fix it.", status: "done", iterations: 6, priceUsd: 0.16, chargedUsd: 0.16, projectId: "p1", createdAt: new Date(Date.now() - 26 * 3600_000).toISOString(), finalText: "", steps: [] },
];

const criterion = (id: string, label: string, score: number, reason: string) => ({ id, label, score, reason });
const IDEAS: ScoredIdea[] = [
  {
    id: "00000000-0000-4000-8000-000000000001",
    total: 74,
    verdict: "toy_test",
    failedRequirements: [],
    idea: {
      title: "Lighthouse Rescue Crew",
      pitch: "Run a lighthouse with friends: spot ships in the storm, guide them in and upgrade the lamp.",
      coreAction: "Aim the lighthouse beam at a ship and hold it steady while the ship follows the light to the harbor.",
      firstMinute: "A ship is already in trouble when you spawn. Grab the lamp, sweep the sea, bring the first ship in and get paid.",
      loop: "Rescue ships, earn coins, upgrade the lamp and the harbor, unlock harder storms with bigger ships.",
      comeBack: "A daily storm with a shared server goal, and a lighthouse that keeps earning while you are away.",
      social: "Two players on one lamp steady the beam faster; a full server can save a cruise ship together.",
      monetization: "Lamp skins, a second beam, storm passes. Nothing that sells the rescue itself.",
      risks: "Aiming must feel good on phones; the storm has to stay readable at night.",
    },
    criteria: [
      criterion("genre", "Genre and audience", 3, "Co-op simulators with a clear job keep growing with young players."),
      criterion("action", "Fun core action", 3, "Aiming a beam is simple, visible and satisfying when the ship turns."),
      criterion("icon", "Clear icon and hook", 3, "The first rescue happens before any menu."),
      criterion("emptyServer", "Works with few players", 2, "Playable alone, but the big ships need friends."),
      criterion("execution", "Execution risk", 2, "Water and night lighting need care on low-end phones."),
    ],
  },
  {
    id: "00000000-0000-4000-8000-000000000002",
    total: 61,
    verdict: "revise",
    failedRequirements: [],
    idea: { title: "Mini Golf Builders", pitch: "Build a mini golf hole in two minutes, then everyone plays it.", coreAction: "", firstMinute: "", loop: "", comeBack: "", social: "", monetization: "", risks: "" },
    criteria: [],
  },
  {
    id: "00000000-0000-4000-8000-000000000004",
    total: 46,
    verdict: "review",
    failedRequirements: [],
    revisionOf: "00000000-0000-4000-8000-000000000003",
    changes: "The quiz is now a race: each right answer moves your elevator up, and you can see the others climbing. Wrong answers drop you one floor, so every question is a small bet.",
    idea: {
      title: "Elevator Race Trivia",
      pitch: "Answer fast to ride your elevator past everyone.",
      coreAction: "Tap one of three answers before the doors close; a right answer lifts you a floor.",
      firstMinute: "You join an elevator shaft, answer one easy question and watch your cabin rise.",
      loop: "Rounds of ten floors; the first to the roof wins the round.",
      comeBack: "A new themed pack of questions every day.",
      social: "Up to eight elevators side by side; friends can share a cabin.",
      monetization: "Cabin skins and extra question packs.",
      risks: "Needs many questions to stay fresh.",
    },
    criteria: [criterion("action", "Fun core action", 2, "Choosing an answer under time is clear, but there is little skill beyond knowing it."), criterion("emptyServer", "Works with few players", 2, "Playable alone against the clock.")],
  },
  {
    id: "00000000-0000-4000-8000-000000000003",
    total: 43,
    verdict: "discard",
    failedRequirements: [],
    idea: { title: "Elevator Trivia", pitch: "Answer before the doors close.", coreAction: "", firstMinute: "", loop: "", comeBack: "", social: "", monetization: "", risks: "" },
    criteria: [],
  },
];

const iso = (hoursAgo: number) => new Date(Date.now() - hoursAgo * 3600_000).toISOString();

// The demo game's improvement board, kept in memory so the screen's moves show.
let demoBoard = JSON.stringify({
  version: 1,
  cards: [
    { id: "ai-oven-hint", title: "Show the perfect-bake window sooner", detail: "Light the green part of the oven bar 0.3 s earlier for the first three bakes.", why: "Half of new players miss their first perfect bake and leave before the first sale.", size: "S", source: "ai_numbers", column: "backlog", human: false, createdAt: "2026-11-23T09:00:00.000Z" },
    { id: "ai-daily-order", title: "Add a daily special order", detail: "One order a day pays triple and shows on the door board.", why: "Gives 9-12 players a reason to come back tomorrow.", size: "M", source: "ai_player", column: "backlog", human: false, createdAt: "2026-11-23T09:00:00.000Z" },
    { id: "ai-passes", title: "Create the Big Oven pass", detail: "In the Creator Hub, Monetization > Passes: create Big Oven for 149 Robux, then paste its id here.", why: "The shop button is ready but hidden until the pass exists.", size: "S", source: "ai_code", column: "todo", human: true, createdAt: "2026-11-23T09:00:00.000Z" },
    { id: "you-music", title: "Calm music in the bakery", detail: "", why: "", size: "S", source: "you", column: "todo", human: false, next: true, createdAt: "2026-11-23T09:30:00.000Z" },
    { id: "ai-phone-buttons", title: "Bigger serve button on phones", detail: "", why: "", size: "S", source: "ai_code", column: "doing", human: false, running: { since: "2026-11-23T10:00:00.000Z" }, createdAt: "2026-11-23T09:00:00.000Z" },
    { id: "ai-save-tips", title: "Save tips between sessions", detail: "", why: "", size: "M", source: "ai_code", column: "blocked", human: false, blocked: { code: "checks_failed", reason: "test", at: "2026-11-23T10:00:00.000Z" }, createdAt: "2026-11-23T09:00:00.000Z" },
    { id: "ai-cat-skins", title: "Two cat customer skins", detail: "", why: "", size: "M", source: "ai_player", column: "done", human: false, done: { at: "2026-11-23T08:00:00.000Z", commit: "9f2c1aa0", shortId: "9f2c1aa", summary: "Added a tabby and a tuxedo cat; both pass the checks." }, createdAt: "2026-11-22T09:00:00.000Z" },
  ],
  dismissed: [],
  schedule: { enabled: true, hour: 2, minute: 0, days: [1, 3, 5], max: 3, scope: "picked" },
  lastLivePublish: "2026-11-22T12:00:00.000Z",
});

const answers: Record<string, (args: Record<string, unknown>) => unknown> = {
  ...codeAnswers(GAME, fresh),
  // board.json: read and written in memory; every other file as the code screen fakes it.
  write_project_file: (a) => {
    if (a.path === GAME && a.file === "board.json") demoBoard = String(a.text);
    return { path: a.file, text: a.text, size: String(a.text).length, binary: false, tooLarge: false, hash: `h-${Date.now()}` };
  },
  core_info: () => ({ name: "pilotblox", version: "0.1.0" }),
  // The demo game's roadmap, as the agent keeps it.
  read_project_file: (a) =>
    a.path === GAME && a.file === "board.json"
      ? { path: "board.json", size: demoBoard.length, binary: false, tooLarge: false, hash: `b-${demoBoard.length}`, text: demoBoard }
      : a.path === GAME && a.file === "roadmap.json"
      ? {
          path: "roadmap.json",
          size: 1,
          binary: false,
          tooLarge: false,
          hash: "demo",
          text: JSON.stringify({
            items: [
              { id: "bake_flip", phase: "first_test", title: "Bake and serve loop", detail: "Tap the oven at the right moment and hand the tray to a pet customer.", done: true },
              { id: "first_minute", phase: "first_test", title: "First minute guide", detail: "An arrow and a glowing oven show the first bake; the first sale pays loudly.", done: true },
              { id: "rush_round", phase: "first_test", title: "Lunch rush round", detail: "Three-minute rounds where orders speed up; the round score is shown at the end.", done: false },
              { id: "play_test", phase: "first_test", title: "First play test", detail: "Play 20 minutes in Studio and note what is fun.", done: false },
              { id: "upgrades", phase: "grow", title: "Bakery upgrades", detail: "Spend coins on a faster oven and a bigger counter, saved between sessions.", done: false },
              { id: "coop", phase: "grow", title: "Two-baker mode", detail: "A friend runs the counter while you bake; tips grow with teamwork.", done: false },
              { id: "shop", phase: "grow", title: "Recipe packs", detail: "Developer products for new recipes, never random.", done: false },
              { id: "launch", phase: "grow", title: "Page and launch", detail: "Name, description, icon and thumbnails ready to send.", done: false },
            ],
            features: [
              { title: "Oven timing", detail: "Tap when the bar is green for a perfect bake worth double." },
              { title: "Pet customers", detail: "Cats and dogs line up with orders; serve them before they leave." },
              { title: "Leaderboard", detail: "The best bakery of the server shows on a board by the door (asked outside the roadmap)." },
            ],
          }),
        }
      : { path: a.file, size: 0, binary: false, tooLarge: false, hash: "x", text: "" },
  list_projects: () =>
    fresh
      ? []
      : [
          { name: "Pet Bakery Rush", path: GAME, exists: true, last_commit: HISTORY[0], uncommitted: 2 },
          { name: "Cloud Kingdom", path: OTHER, exists: true, last_commit: commit(1, "New game", 30, "Ana"), uncommitted: 0 },
        ],
  project_history: (a) => (a.path === GAME ? HISTORY : [commit(1, "New game", 30, "Ana")]),
  working_changes: (a) =>
    a.path === GAME
      ? [
          { path: "src/client/OrderBoard.luau", kind: "modified" },
          { path: "assets/thumbnail-2.png", kind: "added" },
        ]
      : [],
  commit_diff: (a) => ({
    commit: HISTORY.find((c) => c.id === a.id) ?? HISTORY[0],
    files: [
      {
        path: "src/shared/Streak.luau",
        old_path: null,
        kind: "added",
        additions: 12,
        deletions: 0,
        binary: false,
        truncated: false,
        patch: "@@ -0,0 +1,12 @@\n+local Streak = {}\n+\n+local MAX_DAYS = 7\n+local STEP = 50\n+\n+function Streak.reward(days: number): number\n+\treturn math.min(days, MAX_DAYS) * STEP\n+end\n+\n+function Streak.next(last: number, today: number, days: number): number\n+\treturn if today - last == 1 then days + 1 else 1\n+end",
      },
    ],
  }),
  run_checks: () => [
    { kind: "build", outcome: "passed", millis: 840, summary: "place built", code: "build_ok", params: {}, diagnostics: [], output: "" },
    { kind: "format", outcome: "passed", millis: 310, summary: "formatted", code: "format_ok", params: {}, diagnostics: [], output: "" },
    { kind: "lint", outcome: "passed", millis: 520, summary: "no problems", code: "lint_clean", params: {}, diagnostics: [], output: "" },
    { kind: "test", outcome: "passed", millis: 1930, summary: "23 passed, 0 failed", code: "tests_counts", params: { passed: "23", failed: "0" }, diagnostics: [], output: "" },
  ],
  project_settings: (a) => (a.path === GAME ? { universeId: 6841230951, placeId: 18764423107, audience: "9-12 years old · likes pets" } : { universeId: null, placeId: null }),
  bridge_status: () => (fresh ? { state: "signed_out" } : { state: "connected", since: now - 4000 }),
  pending_approval: () => null,
  // "?demo&run=on" shows the latest run still going.
  claude_status: () => ({ found: true, signedIn: query.get("claude") !== "out", method: "claude.ai", plan: "max_5x", version: "2.1.330" }),
  open_claude_setup_page: () => null,
  own_claude_on: () => (localStorage.getItem("pilotblox.demo.aiAccount") ?? "credits") !== "credits",
  codex_status: () => ({ found: query.get("codex") !== "none", signedIn: query.get("codex") !== "out", method: "chatgpt", plan: null, version: "0.169.0" }),
  open_codex_setup_page: () => null,
  default_games_folder: () => "C:/Users/you/Documents/PilotBlox",
  ai_account: () => localStorage.getItem("pilotblox.demo.aiAccount") ?? "credits",
  set_ai_account: (args) => (localStorage.setItem("pilotblox.demo.aiAccount", String(args.account)), args.account),
  image_account: () => localStorage.getItem("pilotblox.demo.imageAccount") ?? "credits",
  set_image_account: (args) => (localStorage.setItem("pilotblox.demo.imageAccount", String(args.account)), args.account),
  set_own_claude: (args) => (localStorage.setItem("pilotblox.demo.ownClaude", args.on ? "1" : "0"), args.on === true),
  list_sessions: () => ({ sessions: fresh ? [] : query.get("run") === "on" || query.get("run") === "done" ? [{ ...SESSIONS[0], status: "running", finalText: null }, ...SESSIONS.slice(1)] : SESSIONS }),
  // "?demo&studio=missing" shows Studio not found in its default folder.
  studio_install: () => (query.get("studio") === "missing" ? { path: null, custom: false } : { path: "C:\\Users\\ana\\AppData\\Local\\Roblox\\Versions\\version-5e1c\\RobloxStudioBeta.exe", custom: false }),
  set_studio_path: (a) => ({ path: a.path, custom: true }),
  open_in_studio: () => ({ opened: true, placeId: 18764423107 }),
  launch_studio: () => null,
  link_idea: (a) => ({ universeId: null, placeId: null, ideaId: a.ideaId }),
  studio_status: () => ({ studios: [], chosen: null }),
  session_progress: (a) => ({ ...(SESSIONS.find((s) => s.id === a.id) ?? SESSIONS[0]), ...(query.get("run") === "on" && a.id === SESSIONS[0].id ? { status: "running", finalText: null } : {}) }),
  list_ideas: () => ({ ideas: fresh ? [] : IDEAS }),
  review_idea: () => ({ jobId: "00000000-0000-4000-8000-000000000002" }),
  new_idea: () => ({ jobId: "00000000-0000-4000-8000-000000000001" }),
  // "?demo&plan=free" shows the free plan; the live idea stays half written so it can be seen.
  idea_job: () => ({
    stage: "concept",
    seconds: 23,
    partial: { title: "Lantern Dash", pitch: "Catch falling lanterns before they hit the water.", coreAction: "Slide your boat left and right; each lantern falls at its own speed, and three misses end the run", firstMinute: "You spawn on the boat and the first lan" },
  }),
  subscribe: () => "https://pilotblox.com/?_ptxn=txn_demo",
  usage: () => ({ limits: { sessionUsd: 2, dailyUsd: 10, monthlyUsd: 60 }, todayUsd: 0.86, monthUsd: 14.2, ranges: { sessionUsd: [0.5, 20], dailyUsd: [1, 100], monthlyUsd: [5, 1000] } }),
  refund_topup: () => ({ refundUsd: 13.4, status: "requested" }),
  wallet: () => ({
    enforced: true,
    balanceUsd: 18.4,
    estimateUsd: 0.45,
    lots: [{ source: "topup", amountUsd: 20, remainingUsd: 13.4, expiresAt: iso(-24 * 300) }, { source: "bonus", amountUsd: 5, remainingUsd: 5, expiresAt: iso(-24 * 340) }],
    entries: [
      { kind: "charge", amountUsd: -0.21, balanceAfterUsd: 18.4, unpaidUsd: 0, sessionId: "s3", usage: "agent_turn", sessionKind: "cycle", projectId: "p1", createdAt: iso(2) },
      { kind: "charge", amountUsd: -0.2, balanceAfterUsd: 18.61, unpaidUsd: 0, sessionId: "s3", usage: "agent_turn", sessionKind: "cycle", projectId: "p1", createdAt: iso(2.1) },
      { kind: "charge", amountUsd: -0.06, balanceAfterUsd: 18.81, unpaidUsd: 0, usage: "image", sessionId: null, createdAt: iso(5) },
      { kind: "charge", amountUsd: -0.29, balanceAfterUsd: 18.87, unpaidUsd: 0, sessionId: "s2", usage: "agent_turn", sessionKind: "fix", projectId: "p1", createdAt: iso(9) },
      { kind: "charge", amountUsd: -0.5, balanceAfterUsd: 19.16, unpaidUsd: 0, sessionId: null, usage: "idea", createdAt: iso(30) },
      { kind: "topup", amountUsd: 20, balanceAfterUsd: 25, unpaidUsd: 0, sessionId: null, usage: null, createdAt: iso(90) },
    ],
    topUps: { configured: true, amountsUsd: [10, 25, 50, 100], cap: { perTopUpUsd: 25, windowUsd: 50, usedUsd: 20, established: false }, auto: { enabled: false, thresholdUsd: 5, amountUsd: 25 }, blocked: false, frozen: false, refundDays: 14, recent: [{ id: "8f0c2a1e-0000-4000-8000-000000000001", kind: "manual", amountUsd: 20, status: "paid", createdAt: iso(90), refundableUsd: 13.4, refundUntil: iso(-24 * 10), refund: null }] },
  }),
  license_status: () => (fresh ? { mode: "reader", plan: null, features: [], expiresAt: null, reason: "signed_out", offline: false } : { mode: query.get("plan") === "free" ? "reader" : "full", plan: query.get("plan") ?? "creator", features: query.get("plan") === "free" ? [] : ["agent"], expiresAt: now + 6 * 86400, reason: query.get("plan") === "free" ? "no_plan" : null, offline: false }),
  launch_overview: (a) =>
    a.path === GAME
      ? {
          universeId: 6841230951,
          placeId: 18764423107,
          products: [
            { key: "golden_oven", name: "Golden Oven", price: 149, description: "Bakes twice as fast." },
            { key: "pet_helper_pack", name: "Pet Helper Pack", price: 99, description: "Two extra pet helpers." },
            { key: "coin_boost_2x", name: "2x Coins (30 min)", price: 49, description: "Double coins for half an hour." },
          ],
          productsProblem: null,
          page: { name: "Pet Bakery Rush", description: "Bake, serve and grow the busiest pet bakery in town.", languages: ["pt", "es", "zh-cn"], icon: "assets/icon.png", thumbnails: [{ file: "assets/thumbnail-1.png", altText: "A busy bakery full of pets" }] },
          pageProblem: null,
          questionnaireAnswers: 0,
          kit: [
            { id: "name", title: "Name", copy: "Pet Bakery Rush", link: "https://create.roblox.com/dashboard/creations/experiences/6841230951/overview", steps: [], warnings: [] },
            { id: "description", title: "Description", copy: "Bake, serve and grow the busiest pet bakery in town.", link: "https://create.roblox.com/dashboard/creations/experiences/6841230951/overview", steps: [], warnings: [] },
            { id: "translation:pt", title: "pt", copy: "Pet Bakery Rush\nAsse, sirva e faça crescer a padaria de bichos mais movimentada da cidade.", link: "https://create.roblox.com/dashboard/creations/experiences/6841230951/localization", steps: [], warnings: [] },
            { id: "go_public", title: "Public", copy: null, link: "https://create.roblox.com/dashboard/creations/experiences/6841230951/overview", steps: [], warnings: [] },
          ],
        }
      : { universeId: null, placeId: null, products: null, productsProblem: "missing", page: null, pageProblem: "missing", questionnaireAnswers: 0, kit: [] },
  launch_image: (a) => {
    // A flat colored square or banner stands in for the picture.
    const wide = String(a?.file).includes("thumbnail");
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${wide ? 160 : 90}" height="90"><rect width="100%" height="100%" fill="${wide ? "#7c3aed" : "#f59e0b"}"/></svg>`;
    return `data:image/svg+xml;base64,${btoa(svg)}`;
  },
  project_images: () => [
    { file: "assets/thumbnail-20261123-091500.png", width: 1536, height: 864, kind: "thumbnail", modified: 3 },
    { file: "assets/icon-20261123-091200.png", width: 512, height: 512, kind: "icon", modified: 2 },
    { file: "assets/icon.png", width: 512, height: 512, kind: "icon", modified: 1 },
    { file: "assets/thumbnail-1.png", width: 1536, height: 864, kind: "thumbnail", modified: 0 },
  ],
  ads_overview: () => ({ ceilingUsd: 10, campaigns: [{ id: "c1", name: "Launch week", status: "PAUSED", delivery_status: "NOT_SERVING", daily_budget_usd: 5 }], problem: null }),
  // "?demo&update=optional" or "=mandatory" shows the update dialog.
  check_update: () =>
    query.get("update") ? { version: "0.2.0", current: "0.1.12", mandatory: query.get("update") === "mandatory", notes: ["Open in Studio from the Test step", "Credit history by journey step", "Ideas keep their game when it is renamed"].join("\n") } : null,
  project_id: (a) => (a.path === GAME ? "p1" : "p2"),
  schedules: () => ({ schedules: [] }),
  autonomy_runs: () => ({ runs: [] }),
  telemetry_list: () => ({ games: fresh ? [] : [{ id: "g1", projectId: "p1", name: "Pet Bakery Rush", tokenHint: "pbx_…4f2a", createdAt: iso(52), revoked: false, lastDay: days[29].day }] }),
  telemetry_summary: () => SUMMARY,
  telemetry_days: () => ({ days: [] }),
  notifications: () => ({
    unread: fresh ? 0 : 2,
    notifications: fresh
      ? []
      : [
          { id: "n1", kind: "published", title: "", body: "", params: { version: "24", live: false }, read: false, createdAt: iso(3) },
          { id: "n2", kind: "errors_rising", title: "", body: "", params: { game: "Pet Bakery Rush", errors: 64, sessions: 1310, day: days[21].day, rate: "0.05", usual: "0.01" }, read: false, createdAt: iso(190) },
        ],
  }),
  notifications_read: () => ({ unread: 0, notifications: [] }),
  account_status: () => (fresh ? { signedIn: false, email: null, deviceId: null, devices: [] } : { signedIn: true, email: "ana@example.com", deviceId: "d1", devices: [{ id: "d1", name: "Windows PC", createdAt: iso(400), lastSeenAt: iso(0) }] }),
  key_status: () => (fresh ? { saved: false, hint: null } : { saved: true, hint: "…k3Qz" }),
  roblox_status: () => (fresh ? { signedIn: false, account: null, ended: false } : { signedIn: true, account: { id: 1, name: "ana_makes", displayName: "Ana" }, ended: false }),
  set_tray_labels: () => undefined,
  set_agent_project: () => "p1",
};

localStorage.setItem("pilotblox.published", JSON.stringify({ [GAME]: 24 }));
const CONCEPT = {
  title: "Pet Bakery Rush",
  pitch: "Run a bakery where pets do the baking: serve orders against the clock with friends.",
  sections: {
    coreAction: "Pick up an order, send a pet to the right oven and deliver the cake before the timer ends.",
    firstMinute: "A customer is already waiting when you spawn. One pet, one oven, first coins in 30 seconds.",
    loop: "Serve orders, earn coins, unlock pets and ovens, open bigger rooms with harder orders.",
    comeBack: "A daily order streak and pets that keep baking a little while you are away.",
    social: "Friends share one kitchen: orders are split and a full table pays a bonus.",
    monetization: "Pet skins, an extra oven slot and a rush pass. Nothing that sells the order itself.",
    risks: "Orders must stay readable on phones; the timer cannot feel unfair for new players.",
  },
};
localStorage.setItem("pilotblox.concept", JSON.stringify({ [GAME]: { idea: CONCEPT, note: "" } }));
localStorage.setItem("pilotblox.playtest", JSON.stringify({ [GAME]: query.get("test") === "open" ? { checks: "passed", played: ["opens", "core"] } : { checks: "passed", played: ["opens", "core", "shop", "saves", "phone"] } }));

(window as unknown as { __TAURI_INTERNALS__: unknown }).__TAURI_INTERNALS__ = {
  invoke: async (command: string, args: Record<string, unknown> = {}) => {
    const answer = answers[command];
    if (!answer) throw { code: "unknown", message: `demo: no answer for ${command}` };
    return answer(args);
  },
  transformCallback: () => 0,
};
