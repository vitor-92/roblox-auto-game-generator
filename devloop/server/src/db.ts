// Database access. The server keeps sessions and accounts in Postgres, never
// only in memory, so a redeploy or a dropped connection loses nothing.
// `Db` is the small surface the rest of the code uses: node-postgres in
// production, PGlite (Postgres compiled to WebAssembly) in tests.
import { readdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import pg from "pg";

export type Row = Record<string, unknown>;

export interface Db {
  query<T extends Row = Row>(sql: string, params?: unknown[]): Promise<T[]>;
  /** Runs `body` in one transaction on one connection. */
  transaction<T>(body: (tx: Pick<Db, "query">) => Promise<T>): Promise<T>;
  close(): Promise<void>;
}

/** node-postgres pool. Railway's internal URL needs no TLS; a public one does. */
export function postgres(url: string): Db {
  const internal = /\.railway\.internal(:\d+)?\//.test(url) || /@(localhost|127\.0\.0\.1)[:/]/.test(url);
  const pool = new pg.Pool({ connectionString: url, max: 10, ssl: internal ? undefined : { rejectUnauthorized: false } });
  return {
    async query<T extends Row>(sql: string, params: unknown[] = []) {
      return (await pool.query(sql, params)).rows as T[];
    },
    async transaction<T>(body: (tx: Pick<Db, "query">) => Promise<T>) {
      const client = await pool.connect();
      try {
        await client.query("BEGIN");
        const result = await body({
          query: async <R extends Row>(sql: string, params: unknown[] = []) => (await client.query(sql, params)).rows as R[],
        });
        await client.query("COMMIT");
        return result;
      } catch (error) {
        await client.query("ROLLBACK").catch(() => undefined);
        throw error;
      } finally {
        client.release();
      }
    },
    close: () => pool.end(),
  };
}

export const MIGRATIONS_DIR = resolve(import.meta.dirname, "../migrations");

export type Migration = { version: string; sql: string };

/** `NNN_name.sql` files, in order. */
export function loadMigrations(dir = MIGRATIONS_DIR): Migration[] {
  return readdirSync(dir)
    .filter((name) => /^\d{3}_[a-z0-9_]+\.sql$/.test(name))
    .sort()
    .map((name) => ({ version: name.replace(/\.sql$/, ""), sql: readFileSync(join(dir, name), "utf8") }));
}

/**
 * Applies the migrations not applied yet, each in its own transaction. An
 * advisory lock keeps two instances starting together from racing.
 * Returns the versions applied now.
 */
export async function migrate(db: Db, migrations = loadMigrations()): Promise<string[]> {
  return db.transaction(async (tx) => {
    await tx.query("SELECT pg_advisory_xact_lock(4410)");
    await tx.query(
      "CREATE TABLE IF NOT EXISTS schema_migrations (version text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())",
    );
    const done = new Set((await tx.query<{ version: string }>("SELECT version FROM schema_migrations")).map((r) => r.version));
    const applied: string[] = [];
    for (const migration of migrations) {
      if (done.has(migration.version)) continue;
      await tx.query(migration.sql);
      await tx.query("INSERT INTO schema_migrations (version) VALUES ($1)", [migration.version]);
      applied.push(migration.version);
    }
    return applied;
  });
}

/** True when the database answers within `timeoutMs`. */
export async function databaseUp(db: Db, timeoutMs = 2000): Promise<boolean> {
  const timeout = new Promise<boolean>((done) => setTimeout(() => done(false), timeoutMs).unref());
  const ping = db.query("SELECT 1 AS ok").then(
    (rows) => rows[0]?.ok === 1,
    () => false,
  );
  return Promise.race([ping, timeout]);
}
