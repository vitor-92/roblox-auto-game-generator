import { afterEach, describe, expect, it } from "vitest";
import { readConfig } from "./config.js";
import { databaseUp, loadMigrations, migrate, type Db } from "./db.js";
import { health, healthStatus } from "./health.js";
import { testDb } from "./testdb.js";

let db: Db | undefined;
afterEach(async () => {
  await db?.close();
  db = undefined;
});

describe("migrations", () => {
  it("apply once, in order, and the tables exist", async () => {
    db = await testDb();
    const files = loadMigrations();
    expect(files.map((m) => m.version)).toEqual([...files.map((m) => m.version)].sort());
    expect(await migrate(db)).toEqual(files.map((m) => m.version));
    expect(await migrate(db)).toEqual([]);
    await db.query("INSERT INTO server_events (kind, detail) VALUES ($1, $2)", ["deploy", { version: "0.1.0" }]);
    const rows = await db.query<{ kind: string }>("SELECT kind FROM server_events");
    expect(rows).toEqual([{ kind: "deploy" }]);
  });

  it("a failing migration leaves nothing half applied", async () => {
    db = await testDb();
    const bad = [
      { version: "001_ok", sql: "CREATE TABLE a (x int);" },
      { version: "002_bad", sql: "CREATE TABLE b (x int); SELECT nope_not_a_function();" },
    ];
    await expect(migrate(db, bad)).rejects.toThrow();
    const tables = await db.query<{ n: number }>("SELECT count(*)::int AS n FROM pg_tables WHERE tablename IN ('a', 'b', 'schema_migrations')");
    expect(tables[0].n).toBe(0);
  });

  it("database health", async () => {
    db = await testDb();
    expect(await databaseUp(db)).toBe(true);
    await db.close();
    expect(await databaseUp(db)).toBe(false);
    db = undefined;
  });
});

describe("health and config", () => {
  it("degrades with the database down", () => {
    expect(healthStatus(health("1", "ok"))).toBe(200);
    expect(healthStatus(health("1", "not_configured"))).toBe(200);
    expect(health("1", "down")).toMatchObject({ status: "degraded", database: "down" });
    expect(healthStatus(health("1", "down"))).toBe(503);
  });

  it("production needs a database and refuses the dev bridge", () => {
    expect(() => readConfig({ NODE_ENV: "production" })).toThrow(/DATABASE_URL/);
    const secret = "s".repeat(32);
    expect(() => readConfig({ NODE_ENV: "production", DATABASE_URL: "postgres://x" })).toThrow(/AUTH_SECRET/);
    expect(() => readConfig({ AUTH_SECRET: "short" })).toThrow(/32/);
    expect(() => readConfig({ NODE_ENV: "production", DATABASE_URL: "postgres://x", AUTH_SECRET: secret, DEVLOOP_DEV_BRIDGE: "1" })).toThrow(/bridge/);
    expect(readConfig({ NODE_ENV: "production", DATABASE_URL: "postgres://x", AUTH_SECRET: secret, PORT: "8080" })).toEqual({
      port: 8080,
      production: true,
      databaseUrl: "postgres://x",
      authSecret: secret,
      logLoginCodes: false,
      devBridge: false,
    });
    expect(readConfig({ DEVLOOP_DEV_BRIDGE: "1" }).devBridge).toBe(true);
  });
});
