import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { AlertWatcher, evaluateAlerts, Notifier } from "./alerts.js";
import { Auth } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { summarize, type MetricDay } from "./metrics.js";
import { testDb } from "./testdb.js";

const day = (d: string, sums: Record<string, number>): MetricDay => ({ day: d, sums, maxes: {}, errors: {} });
const NOW = new Date("2026-11-20T15:00:00Z");

describe("alert rules", () => {
  const steady = [
    day("2026-11-16", { dau: 50, new_players: 20, sessions: 60, errors: 1 }),
    day("2026-11-17", { dau: 50, new_players: 20, d1_return: 8, sessions: 60, errors: 1 }),
    day("2026-11-18", { dau: 50, new_players: 20, d1_return: 8, sessions: 60, errors: 2 }),
    day("2026-11-19", { dau: 50, new_players: 20, d1_return: 8, sessions: 60, errors: 1 }),
  ];

  it("is quiet when nothing changed", () => {
    const s = summarize([...steady, day("2026-11-20", { dau: 50, new_players: 20, d1_return: 8, sessions: 60, errors: 1 })], "2026-11-14", "2026-11-20");
    expect(evaluateAlerts(s, new Date("2026-11-20T14:00:00Z"), NOW)).toEqual([]);
  });

  it("errors going up, retention dropping, and silence", () => {
    const s = summarize([...steady, day("2026-11-20", { dau: 50, new_players: 20, d1_return: 2, sessions: 40, errors: 12 })], "2026-11-14", "2026-11-20");
    const alerts = evaluateAlerts(s, new Date("2026-11-20T07:00:00Z"), NOW);
    expect(alerts.map((a) => a.kind)).toEqual(["errors_rising", "retention_falling", "no_data"]);
    expect(alerts[0].detail).toContain("12 script errors in 40 sessions");
    expect(alerts[1].detail).toContain("10%");
    expect(alerts[2].detail).toContain("8 hours");
  });

  it("few sessions or no history raise nothing", () => {
    const s = summarize([day("2026-11-20", { sessions: 5, errors: 5 })], "2026-11-14", "2026-11-20");
    expect(evaluateAlerts(s, null, NOW)).toEqual([]);
  });

});

let db: Db;
let server: Server | undefined;
afterEach(async () => {
  if (server) await new Promise((r) => server!.close(r));
  server = undefined;
  if (db) await db.close();
  db = undefined as unknown as Db;
});

describe("notices", () => {
  it("live in PilotBlox: listed newest first, unread counted, an alert stored once a day", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "alerts-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const notifier = new Notifier(db);
    server = createServer(app({ version: "t", db, auth, notifier }));
    await new Promise<void>((r) => server!.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${(server!.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, token?: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    await call("POST", "/auth/start", undefined, { email: "alerts@devloop.test" });
    const me = (await call("POST", "/auth/verify", undefined, { email: "alerts@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true })).body;
    expect((await call("GET", "/notifications", me.accessToken)).body).toEqual({ unread: 0, notifications: [] });

    const [account] = await db.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'alerts@devloop.test'");
    await notifier.notify(account.id, { kind: "published", title: "Saved version published", body: "Version 24 was published as a saved version (not live)." });

    // A game whose errors jumped today: one notice, not a second one the same day.
    const [game] = await db.query<{ id: string }>("INSERT INTO telemetry_projects (account_id, project_id, name, token_hash, token_hint) VALUES ($1, $2, 'Fish', 'h', 'abcd') RETURNING id", [account.id, "a".repeat(32)]);
    for (const [d, errors] of [["2026-11-17", 1], ["2026-11-18", 1], ["2026-11-19", 1], ["2026-11-20", 20]] as const) {
      await db.query("INSERT INTO metric_days (telemetry_id, day, sums, updated_at) VALUES ($1, $2, $3, $4)", [game.id, d, JSON.stringify({ sessions: 50, errors }), "2026-11-20T14:30:00Z"]);
    }
    const watcher = new AlertWatcher(db, notifier, summarize, () => NOW);
    expect(await watcher.tick()).toEqual([{ game: "Fish", kind: "errors_rising", sent: true }]);
    expect(await watcher.tick()).toEqual([{ game: "Fish", kind: "errors_rising", sent: false }]);

    const listed = (await call("GET", "/notifications", me.accessToken)).body;
    expect(listed.unread).toBe(2);
    expect(listed.notifications.map((n: { title: string }) => n.title)).toEqual(["Fish: script errors are going up", "Saved version published"]);
    expect(listed.notifications[0].body).toContain("20 script errors in 50 sessions");
    // The values go along, so the app writes the text in the creator's language.
    expect(listed.notifications[0].params).toMatchObject({ game: "Fish", errors: 20, sessions: 50, day: "2026-11-20" });

    const read = (await call("POST", "/notifications/read", me.accessToken)).body;
    expect(read.unread).toBe(0);
    expect(read.notifications.every((n: { read: boolean }) => n.read)).toBe(true);

    // Another account sees none of them.
    await call("POST", "/auth/start", undefined, { email: "other@devloop.test" });
    const other = (await call("POST", "/auth/verify", undefined, { email: "other@devloop.test", code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body;
    expect((await call("GET", "/notifications", other.accessToken)).body.notifications).toEqual([]);
  });
});
