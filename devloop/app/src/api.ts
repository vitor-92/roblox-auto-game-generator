// Read-only preview data for the phase-0 prototype (F0.1). Everything here is
// invented: no real game, idea, prompt, criterion or market text may ship in
// the app (DESKTOP.md, principle 1). Real data will come from the core and
// the server.
import type { DayMetrics, GameDetail, GameOverview, IdeasOverview, PortfolioOverview } from "./types";

export const READ_ONLY = "Preview: read-only sample data.";

const today = new Date("2026-11-19T12:00:00Z");

/** Deterministic sample metrics: a game that launched `days` ago and is growing slowly. */
export function sampleDays(days: number, seed = 1): DayMetrics[] {
  const out: DayMetrics[] = [];
  for (let i = days - 1; i >= 0; i--) {
    const day = new Date(today.getTime() - i * 86_400_000).toISOString().slice(0, 10);
    const t = days - i;
    const wave = Math.sin((t + seed) * 1.3) * 0.15 + 1;
    const players = Math.round((40 + t * 12 * seed) * wave);
    const sessions = Math.round(players * 1.6);
    const robux = Math.round(players * 0.9 * wave);
    out.push({
      day,
      players,
      newPlayers: Math.round(players * 0.55),
      sessions,
      avgSessionMinutes: 6 + (t % 5) * 0.8,
      peakCcu: Math.max(1, Math.round(players / 9)),
      d1Retention: 0.18 + (t % 4) * 0.01,
      d7Retention: t > 7 ? 0.05 + (t % 3) * 0.005 : null,
      robux,
      robuxPerPlayer: players ? robux / players : null,
      purchasesPerPlayer: players ? 0.03 : null,
      errors: t % 6 === 0 ? 3 : 0,
      topErrors: t % 6 === 0 ? [{ message: "Sample: attempt to index nil", count: 3 }] : [],
      events: { session_start: sessions, catch: players * 14, shop_open: Math.round(players * 0.4) },
    });
  }
  return out;
}

function summarize(days: DayMetrics[]): GameOverview["summary"] {
  const players = days.reduce((sum, d) => sum + d.players, 0);
  const sessions = days.reduce((sum, d) => sum + d.sessions, 0);
  const robux = days.reduce((sum, d) => sum + d.robux, 0);
  const errors = days.reduce((sum, d) => sum + d.errors, 0);
  const avg = (pick: (d: DayMetrics) => number | null) => {
    const values = days.map(pick).filter((v): v is number => v !== null);
    return values.length ? values.reduce((a, b) => a + b, 0) / values.length : null;
  };
  return {
    days: days.length,
    players,
    sessions,
    avgSessionMinutes: avg((d) => d.avgSessionMinutes),
    d1Retention: avg((d) => d.d1Retention),
    d7Retention: avg((d) => d.d7Retention),
    peakCcu: Math.max(0, ...days.map((d) => d.peakCcu)),
    robux,
    payerRate: 0.021,
    errorsPerSession: sessions ? errors / sessions : null,
  };
}

const GAMES: GameOverview[] = [
  {
    slot: { slot: "01-sample-fishing", universeId: 1, placeId: 1, status: "live", game: "Sample Fishing", gameKey: "samplefishing", since: "2026-10-30" },
    state: {
      milestone: "Marco atual: **M3 (loja e eventos)**. M2 validado.",
      tasks: [
        { done: true, text: "Sample task: daily quest board" },
        { done: false, text: "Sample task: weekend event" },
      ],
      bugs: [],
      experiments: ["Sample experiment: cheaper first bait (evaluate 2026-11-25)"],
      notVerified: [],
    },
    summary: summarize(sampleDays(21, 1)),
    metricsError: null,
    recommendation: {
      verdict: "iterate",
      title: "Sample: improve day-1 retention",
      reason: "Sample reason shown in the preview.",
      prompt: "(sample)",
      steps: ["(sample)"],
      priority: 2,
    },
  },
  {
    slot: { slot: "02-sample-tower", universeId: 2, placeId: 2, status: "private-test", game: "Sample Tower", gameKey: "sampletower", since: "2026-11-12" },
    state: { milestone: "Marco atual: **M1 (núcleo jogável)**.", tasks: [{ done: false, text: "Sample task: first ten floors" }], bugs: ["Sample bug: camera clips through walls"], experiments: [], notVerified: [] },
    summary: summarize(sampleDays(7, 0.3)),
    metricsError: null,
    recommendation: { verdict: "fix", title: "Sample: fix the open bug", reason: "Sample reason.", prompt: "(sample)", steps: ["(sample)"], priority: 3 },
  },
  {
    slot: { slot: "03-empty", universeId: 3, placeId: 3, status: "empty", game: null, gameKey: null, since: null },
    state: null,
    summary: null,
    metricsError: null,
    recommendation: { verdict: "build", title: "Sample: pick an idea for this slot", reason: "Sample reason.", prompt: "(sample)", steps: ["(sample)"], priority: 1 },
  },
];

const PORTFOLIO: PortfolioOverview = {
  generatedAt: today.toISOString(),
  games: GAMES,
  focus: GAMES[0],
  portfolio: { focus: "Sample focus: Sample Fishing M3", waitingOnHuman: ["Sample: review the store icons"], decisions: [] },
  finance: { robux30d: 1840, earnedRobux30d: 1290, devExMinimum: 30000, monthlyGoalUsd: 500, devExRate: 0.0038 },
};

const IDEAS: IdeasOverview & { prompts: Record<string, string[]> } = {
  criteria: {
    scale: { "0": "none", "1": "weak", "2": "ok", "3": "strong" },
    requirements: [{ id: "original", name: "Original", question: "Sample requirement." }],
    pillars: [
      { id: "fun", name: "Fun" },
      { id: "growth", name: "Growth" },
    ],
    gate: 0,
    maxScore: 4,
    paperMax: 3,
    criteria: [
      { id: "a", pillar: "fun", name: "Sample A", weight: 50, question: "Sample.", anchors: [] },
      { id: "b", pillar: "growth", name: "Sample B", weight: 50, question: "Sample.", anchors: [] },
    ],
    viability: { A: "easy", B: "medium", C: "hard" },
    thresholds: { prototype: 50, review: 35 },
  },
  ideas: [
    {
      file: "sample.md",
      id: "sample-idea",
      name: "Sample Idea",
      status: "candidate",
      slot: null,
      genre: "Sample genre",
      date: "2026-11-19",
      hook: "A sample hook shown in the preview.",
      requirements: { original: true },
      failedRequirements: [],
      scores: { a: 3, b: 2 },
      missingScores: [],
      score: 62,
      pillars: [
        { id: "fun", name: "Fun", points: 37, max: 50, passed: true },
        { id: "growth", name: "Growth", points: 25, max: 50, passed: true },
      ],
      failedGates: [],
      viability: "A",
      prediction: {},
      verdict: "prototype",
      toy: "none",
      body: "Sample idea body.",
    },
  ],
  freeSlots: ["03-empty"],
  newIdeaPrompt: "(sample)",
  prompts: {},
};

export const api = {
  portfolio: async (): Promise<PortfolioOverview> => PORTFOLIO,
  game: async (slot: string, days: number): Promise<GameDetail> => {
    const game = GAMES.find((g) => g.slot.slot === slot);
    if (!game) throw new Error(`Unknown game ${slot}`);
    return { ...game, days: game.summary ? sampleDays(Math.min(days, game.summary.days)) : [], plan: "# Sample plan\n\nRead-only preview." };
  },
  ideas: async () => IDEAS,
  setIdeaStatus: async (_id: string, _status: "rejected" | "candidate", _reason: string): Promise<void> => {
    throw new Error(READ_ONLY);
  },
  refresh: async () => undefined,
};
