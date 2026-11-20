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
  prompt: string; // the first of steps
  steps: string[]; // prompts in order; the panel shows the first one not marked done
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

export interface Criteria {
  scale: Record<string, string>;
  requirements: { id: string; name: string; question: string }[];
  pillars: { id: string; name: string }[];
  gate: number; // share of a pillar's points needed to pass (0 since v3: gates are per criterion)
  maxScore?: number; // top of the scale (3 up to v2, 4 since v3)
  paperMax?: number; // most a concept can get without evidence
  // `min`: a criterion scored below it is a failed gate
  criteria: { id: string; pillar: string; name: string; weight: number; min?: number; question: string; anchors: string[] }[];
  viability: Record<string, string>;
  thresholds: { prototype: number; review: number };
}

export interface PillarScore {
  id: string;
  name: string;
  points: number;
  max: number;
  passed: boolean;
}

// "blocked": a hard requirement failed; otherwise by score thresholds.
export type IdeaVerdict = "prototype" | "review" | "discard" | "blocked";

// Where the idea's toy test stands, read from its "Teste de brinquedo" section.
export type ToyStatus = "none" | "built" | "passed" | "failed";

export interface Idea {
  file: string;
  id: string;
  name: string;
  status: string; // candidate | chosen | prototype | rejected
  slot: string | null;
  genre: string | null;
  date: string | null;
  hook: string | null;
  requirements: Record<string, boolean>;
  failedRequirements: string[];
  scores: Record<string, number>;
  missingScores: string[];
  score: number;
  pillars: PillarScore[];
  failedGates: string[]; // names of pillars below the gate and of criteria below their minimum
  viability: string | null; // A, B or C; ordering only, not part of the score
  prediction: Record<string, string>;
  verdict: IdeaVerdict;
  toy: ToyStatus;
  body: string;
}

export interface IdeasOverview {
  criteria: Criteria;
  ideas: Idea[];
  freeSlots: string[];
  newIdeaPrompt: string;
}

export interface Knowledge {
  market: string | null;
  criteriaDoc: string | null;
  criteria: Criteria;
}

export interface GameDetail extends GameOverview {
  days: DayMetrics[];
  plan: string | null;
}
