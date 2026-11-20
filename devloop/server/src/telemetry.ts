// Telemetry ingest (F3.1). A game's server (the shared Metrics module) sends
// what it counted for a day: sums (added across servers), maxes and script
// error counts. Only aggregates, never a player id (gap 7). Each game has its
// own token, kept in the game's server code only (gap 4); we keep its hash.
//
//   POST /ingest   Authorization: Bearer dlt_...
//   { "day": "2026-11-20", "batch": { "sums": {...}, "maxes": {...}, "errors": {...} } }
import { createHash, randomBytes } from "node:crypto";
import type { Principal } from "./auth.js";
import type { Db } from "./db.js";
import { summarize } from "./metrics.js";

export type Batch = { sums: Record<string, number>; maxes: Record<string, number>; errors: Record<string, number> };

// Same caps as shared/src/Metrics/Core.luau.
export const MAX_KEYS = 300;
export const MAX_ERRORS = 50;
export const ERROR_LENGTH = 120;
export const MAX_VALUE = 1e12;
const NAME = /^[a-z0-9_]{1,64}$/;

export class TelemetryError extends Error {
  constructor(
    readonly status: number,
    readonly code: "invalid_token" | "invalid_batch" | "rate_limited" | "not_found" | "invalid_project",
    message: string,
  ) {
    super(message);
  }
}

export const hashToken = (token: string) => createHash("sha256").update(token).digest("hex");

export function newToken(): string {
  return `dlt_${randomBytes(24).toString("base64url")}`;
}

/** The day (UTC) a batch may be for: today, or up to two days back (late flushes). */
export function validDay(day: unknown, now = new Date()): day is string {
  if (typeof day !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(day)) return false;
  const at = Date.parse(`${day}T00:00:00Z`);
  if (!Number.isFinite(at)) return false;
  const today = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
  return at <= today + 86_400_000 && at >= today - 2 * 86_400_000;
}

function numbers(raw: unknown, keyOk: (key: string) => boolean, max: number, label: string): Record<string, number> | string {
  if (raw === undefined) return {};
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return `${label} must be an object`;
  const entries = Object.entries(raw as Record<string, unknown>);
  if (entries.length > max) return `${label} has more than ${max} keys`;
  const out: Record<string, number> = {};
  for (const [key, value] of entries) {
    if (!keyOk(key)) return `${label} has an invalid name`;
    if (typeof value !== "number" || !Number.isFinite(value) || Math.abs(value) > MAX_VALUE) return `${label}.${key} must be a number`;
    out[key] = value;
  }
  return out;
}

/** Checks a batch from a game; only counts, with plain names. */
export function validateBatch(raw: unknown): Batch | string {
  if (!raw || typeof raw !== "object") return "send a batch";
  const b = raw as Record<string, unknown>;
  const sums = numbers(b.sums, (k) => NAME.test(k), MAX_KEYS, "sums");
  if (typeof sums === "string") return sums;
  const maxes = numbers(b.maxes, (k) => NAME.test(k), MAX_KEYS, "maxes");
  if (typeof maxes === "string") return maxes;
  const errors = numbers(b.errors, (k) => k.length > 0 && k.length <= ERROR_LENGTH, MAX_ERRORS, "errors");
  if (typeof errors === "string") return errors;
  if (Object.values(errors).some((n) => n < 0)) return "error counts cannot be negative";
  return { sums, maxes, errors };
}

/** Adds a batch into a day: sums add, maxes keep the highest, errors add (capped). Pure. */
export function mergeBatch(day: Batch, batch: Batch): Batch {
  const sums = { ...day.sums };
  for (const [k, v] of Object.entries(batch.sums)) if (k in sums || Object.keys(sums).length < MAX_KEYS) sums[k] = (sums[k] ?? 0) + v;
  const maxes = { ...day.maxes };
  for (const [k, v] of Object.entries(batch.maxes)) if (k in maxes || Object.keys(maxes).length < MAX_KEYS) maxes[k] = Math.max(maxes[k] ?? -Infinity, v);
  const errors = { ...day.errors };
  for (const [k, v] of Object.entries(batch.errors)) if (k in errors || Object.keys(errors).length < MAX_ERRORS) errors[k] = (errors[k] ?? 0) + v;
  return { sums, maxes, errors };
}

/** Requests per minute per token. A game server flushes about once a minute; this leaves room for many servers. */
export const RATE_PER_MINUTE = 120;

/** A fixed one-minute window per token, in memory (one server process). */
export class RateLimiter {
  private readonly windows = new Map<string, { start: number; count: number }>();
  constructor(
    private readonly perMinute = RATE_PER_MINUTE,
    private readonly now: () => number = Date.now,
  ) {}
  allow(key: string): boolean {
    const t = this.now();
    const w = this.windows.get(key);
    if (!w || t - w.start >= 60_000) {
      this.windows.set(key, { start: t, count: 1 });
      if (this.windows.size > 10_000) for (const [k, v] of this.windows) if (t - v.start >= 60_000) this.windows.delete(k);
      return true;
    }
    w.count += 1;
    return w.count <= this.perMinute;
  }
}

export class Telemetry {
  constructor(
    private readonly db: Db,
    private readonly limiter = new RateLimiter(),
    private readonly now: () => Date = () => new Date(),
  ) {}

  /** Creates (or replaces) a game's token; the plain token is returned once. */
  async createToken(principal: Principal, raw: { projectId?: unknown; name?: unknown }): Promise<{ id: string; token: string }> {
    const projectId = raw.projectId;
    const name = typeof raw.name === "string" ? raw.name.trim() : "";
    if (typeof projectId !== "string" || !/^[0-9a-f]{16,64}$/.test(projectId) || !name || name.length > 100) {
      throw new TelemetryError(400, "invalid_project", "send the app's projectId and the game's name");
    }
    const token = newToken();
    const [row] = await this.db.query<{ id: string }>(
      `INSERT INTO telemetry_projects (account_id, project_id, name, token_hash, token_hint) VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (account_id, project_id) DO UPDATE SET name = $3, token_hash = $4, token_hint = $5, revoked_at = NULL
       RETURNING id`,
      [principal.accountId, projectId, name, hashToken(token), token.slice(-4)],
    );
    return { id: row.id, token };
  }

  async revoke(principal: Principal, id: string): Promise<void> {
    const rows = await this.db.query("UPDATE telemetry_projects SET revoked_at = now() WHERE id = $1 AND account_id = $2 AND revoked_at IS NULL RETURNING 1", [id, principal.accountId]);
    if (rows.length === 0) throw new TelemetryError(404, "not_found", "no such telemetry token");
  }

  async list(principal: Principal) {
    const rows = await this.db.query<{ id: string; project_id: string; name: string; token_hint: string; created_at: Date; revoked_at: Date | null; last_day: string | null }>(
      `SELECT t.id, t.project_id, t.name, t.token_hint, t.created_at, t.revoked_at, (SELECT max(day)::text FROM metric_days WHERE telemetry_id = t.id) AS last_day
       FROM telemetry_projects t WHERE t.account_id = $1 ORDER BY t.created_at`,
      [principal.accountId],
    );
    return rows.map((r) => ({
      id: r.id,
      projectId: r.project_id,
      name: r.name,
      tokenHint: `…${r.token_hint}`,
      createdAt: new Date(r.created_at).toISOString(),
      revoked: r.revoked_at !== null,
      lastDay: r.last_day,
    }));
  }

  /** One batch from a game server. */
  async ingest(authorization: string | undefined, body: unknown): Promise<{ day: string; batches: number }> {
    const token = authorization?.startsWith("Bearer ") ? authorization.slice(7).trim() : "";
    if (!/^dlt_[A-Za-z0-9_-]{20,64}$/.test(token)) throw new TelemetryError(401, "invalid_token", "missing or malformed telemetry token");
    const hash = hashToken(token);
    // The limit counts every attempt with a well-formed token, valid or not.
    if (!this.limiter.allow(hash)) throw new TelemetryError(429, "rate_limited", "too many batches for this token; wait a minute");
    const [project] = await this.db.query<{ id: string }>("SELECT id FROM telemetry_projects WHERE token_hash = $1 AND revoked_at IS NULL", [hash]);
    if (!project) throw new TelemetryError(401, "invalid_token", "unknown or revoked telemetry token");
    const b = (body ?? {}) as Record<string, unknown>;
    if (!validDay(b.day, this.now())) throw new TelemetryError(400, "invalid_batch", "day must be YYYY-MM-DD, today or up to two days back (UTC)");
    const batch = validateBatch(b.batch);
    if (typeof batch === "string") throw new TelemetryError(400, "invalid_batch", batch);

    return this.db.transaction(async (tx) => {
      await tx.query("INSERT INTO metric_days (telemetry_id, day) VALUES ($1, $2) ON CONFLICT DO NOTHING", [project.id, b.day]);
      const [row] = await tx.query<{ sums: Batch["sums"]; maxes: Batch["maxes"]; errors: Batch["errors"]; batches: number }>(
        "SELECT sums, maxes, errors, batches FROM metric_days WHERE telemetry_id = $1 AND day = $2 FOR UPDATE",
        [project.id, b.day],
      );
      const merged = mergeBatch({ sums: row.sums, maxes: row.maxes, errors: row.errors }, batch);
      await tx.query("UPDATE metric_days SET sums = $3, maxes = $4, errors = $5, batches = batches + 1, updated_at = now() WHERE telemetry_id = $1 AND day = $2", [
        project.id,
        b.day,
        JSON.stringify(merged.sums),
        JSON.stringify(merged.maxes),
        JSON.stringify(merged.errors),
      ]);
      return { day: b.day as string, batches: row.batches + 1 };
    });
  }

  /** Players, sessions, retention, funnels, Robux and errors over a range (F3.3). */
  async summary(principal: Principal, id: string, from: string, to: string) {
    // Seven days before `from` too: D1 and D7 at the start of the range need them.
    const earlier = new Date(Date.parse(`${from}T00:00:00Z`) - 7 * 86_400_000).toISOString().slice(0, 10);
    return summarize(await this.days(principal, id, earlier, to), from, to);
  }

  /** A game's days (for the aggregations and panels of F3.3 and F3.4). */
  async days(principal: Principal, id: string, from: string, to: string) {
    const rows = await this.db.query<{ day: string; sums: Batch["sums"]; maxes: Batch["maxes"]; errors: Batch["errors"] }>(
      `SELECT d.day::text AS day, d.sums, d.maxes, d.errors FROM metric_days d JOIN telemetry_projects t ON t.id = d.telemetry_id
       WHERE t.id = $1 AND t.account_id = $2 AND d.day BETWEEN $3 AND $4 ORDER BY d.day`,
      [id, principal.accountId, from, to],
    );
    return rows;
  }
}
