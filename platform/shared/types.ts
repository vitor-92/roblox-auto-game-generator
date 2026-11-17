// Types shared by the local server and the web app.

export type SlotStatus = "empty" | "planned" | "building" | "private-test" | "live" | "dead";

export interface Slot {
  slot: string;
  universeId: number;
  placeId: number;
  status: SlotStatus;
  game: string | null;
  gameKey: string | null;
  since: string | null;
  rounds?: number; // iteration rounds below the minimum (decision rules)
}

export interface Task {
  done: boolean;
  text: string;
}

export interface GameState {
  milestone: string | null; // "Marco atual: ..." line
  tasks: Task[];
  bugs: string[];
  experiments: string[];
  notVerified: string[];
}

export interface PortfolioState {
  focus: string | null;
  waitingOnHuman: string[];
  decisions: string[];
}

export interface DayMetrics {
  day: string;
  players: number;
  newPlayers: number;
  sessions: number;
  avgSessionMinutes: number | null;
  peakCcu: number;
  d1Retention: number | null;
  d7Retention: number | null;
  robux: number;
  robuxPerPlayer: number | null;
  purchasesPerPlayer: number | null;
  errors: number;
  topErrors: { message: string; count: number }[];
  events: Record<string, number>;
}

export interface MetricsSummary {
  days: number;
  players: number;
  sessions: number;
  avgSessionMinutes: number | null;
  d1Retention: number | null;
  d7Retention: number | null;
  peakCcu: number;
  robux: number;
  payerRate: number | null;
  errorsPerSession: number | null;
}

export type Verdict = "build" | "collect" | "iterate" | "scale" | "kill" | "fix";

export interface Recommendation {
  verdict: Verdict;
  title: string;
  reason: string;
  prompt: string;
  priority: number; // higher = more urgent for the portfolio focus
}

export interface GameOverview {
  slot: Slot;
  state: GameState | null;
  summary: MetricsSummary | null;
  metricsError: string | null;
  recommendation: Recommendation;
}

export interface PortfolioOverview {
  generatedAt: string;
  games: GameOverview[];
  focus: GameOverview | null;
  portfolio: PortfolioState;
  finance: {
    robux30d: number;
    earnedRobux30d: number;
    devExMinimum: number;
    monthlyGoalUsd: number;
    devExRate: number;
  };
}

export interface GameDetail extends GameOverview {
  days: DayMetrics[];
  plan: string | null;
}
