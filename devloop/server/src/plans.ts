// What each plan unlocks (F4.2; prices and features in DESKTOP.md section 12).
// Checked on the server in every route and session start; the app only shows
// what the server says.
import type { Billing, Plan } from "./billing.js";
import type { Db } from "./db.js";

export type Feature = "agent" | "telemetry" | "schedules" | "autonomy";

export const PLAN_TABLE: Record<Plan, { features: Feature[]; games: number }> = {
  free: { features: [], games: 0 },
  creator: { features: ["agent", "telemetry"], games: 3 },
  pro: { features: ["agent", "telemetry", "schedules", "autonomy"], games: 10 },
  studio: { features: ["agent", "telemetry", "schedules", "autonomy"], games: 30 },
};

const ORDER: Plan[] = ["free", "creator", "pro", "studio"];

/** The cheapest plan with a feature. */
export function neededPlan(feature: Feature): Plan {
  return ORDER.find((p) => PLAN_TABLE[p].features.includes(feature)) ?? "studio";
}

/** Ideas with a score on the free plan: per account, in total (decision 13.1), and per computer. */
export const FREE_IDEAS = 2;

export class PlanError extends Error {
  constructor(
    readonly code: "plan_required" | "game_limit" | "idea_limit",
    readonly feature: Feature | "games" | "ideas",
    readonly needed: Plan,
    message: string,
  ) {
    super(message);
  }
}

/**
 * The account's plan and the checks on it. Without billing configured (no
 * Paddle yet), every account counts as Studio: the beta runs open and nothing
 * is blocked by a payment system that does not exist yet.
 */
export class Entitlements {
  constructor(
    private readonly db: Db,
    private readonly billing: Billing | null,
  ) {}

  get enforced(): boolean {
    return this.billing !== null;
  }

  async plan(accountId: string): Promise<Plan> {
    if (!this.billing) return "studio";
    return (await this.billing.access(accountId)).plan;
  }

  async features(accountId: string) {
    const plan = await this.plan(accountId);
    return { plan, ...PLAN_TABLE[plan], enforced: this.enforced };
  }

  /** Throws PlanError when the account's plan does not have the feature. */
  async require(accountId: string, feature: Feature): Promise<void> {
    const plan = await this.plan(accountId);
    if (!PLAN_TABLE[plan].features.includes(feature)) {
      throw new PlanError("plan_required", feature, neededPlan(feature), `this needs the ${neededPlan(feature)} plan or above`);
    }
  }

  /**
   * Before a new idea: on the free plan, at most FREE_IDEAS per account and per
   * computer (a second free account on the same computer gets none). Returns
   * whether the idea counts as free, and the computer's hash, to store with it.
   */
  async ideaAllowance(accountId: string, deviceId: string): Promise<{ free: boolean; machine: string | null }> {
    const plan = await this.plan(accountId);
    const [device] = await this.db.query<{ machine_hash: string | null }>("SELECT machine_hash FROM devices WHERE id = $1", [deviceId]);
    const machine = device?.machine_hash ?? null;
    if (plan !== "free") return { free: false, machine };
    // Free ideas are counted per computer; a session without one (the website) gets none.
    if (!machine) throw new PlanError("idea_limit", "ideas", "creator", "free ideas come with the PilotBlox app on your computer");
    const [mine] = await this.db.query<{ n: number }>("SELECT count(*)::int AS n FROM ideas WHERE account_id = $1", [accountId]);
    if ((mine?.n ?? 0) >= FREE_IDEAS) throw new PlanError("idea_limit", "ideas", "creator", `the free plan has ${FREE_IDEAS} ideas; subscribe for more`);
    if (machine) {
      const [here] = await this.db.query<{ n: number }>("SELECT count(*)::int AS n FROM ideas WHERE machine_hash = $1 AND free", [machine]);
      if ((here?.n ?? 0) >= FREE_IDEAS) throw new PlanError("idea_limit", "ideas", "creator", "this computer already used its free ideas; subscribe for more");
    }
    return { free: true, machine };
  }

  /** Throws when turning telemetry on for one more game would pass the plan's number of games. */
  async requireGameSlot(accountId: string, projectId: string): Promise<void> {
    await this.require(accountId, "telemetry");
    const plan = await this.plan(accountId);
    const [row] = await this.db.query<{ n: number }>(
      "SELECT count(*)::int AS n FROM telemetry_projects WHERE account_id = $1 AND revoked_at IS NULL AND project_id <> $2",
      [accountId, projectId],
    );
    const limit = PLAN_TABLE[plan].games;
    if ((row?.n ?? 0) >= limit) {
      const next = ORDER.find((p) => PLAN_TABLE[p].games > limit) ?? "studio";
      throw new PlanError("game_limit", "games", next, `the ${plan} plan has up to ${limit} games with telemetry; turn one off or move to ${next}`);
    }
  }
}
