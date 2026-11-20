// A real Postgres for tests, in process (PGlite), behind the same `Db`.
import { PGlite } from "@electric-sql/pglite";
import type { Db, Row } from "./db.js";

export async function testDb(): Promise<Db> {
  const pglite = await PGlite.create();
  const run = async <T extends Row>(sql: string, params: unknown[] = []) =>
    // Several statements without parameters (migrations) go through exec.
    params.length === 0 && sql.includes(";")
      ? ((await pglite.exec(sql)).at(-1)?.rows ?? []) as T[]
      : (await pglite.query<T>(sql, params)).rows;
  return {
    query: run,
    transaction: (body) => pglite.transaction((tx) => body({
      query: async <T extends Row>(sql: string, params: unknown[] = []) =>
        params.length === 0 && sql.includes(";") ? (((await tx.exec(sql)).at(-1)?.rows ?? []) as T[]) : (await tx.query<T>(sql, params)).rows,
    })),
    close: () => pglite.close(),
  };
}
