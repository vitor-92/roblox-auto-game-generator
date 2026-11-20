import { afterEach, describe, expect, it } from "vitest";
import { migrate, type Db } from "./db.js";
import { brief, purgeOldSessions } from "./retention.js";
import { PgSessions } from "./sessions.js";
import { testDb } from "./testdb.js";

let db: Db | undefined;
afterEach(async () => {
  await db?.close();
  db = undefined;
});

describe("retention of the creator's code (gap 5)", () => {
  it("deletes messages and tool results of sessions that ended long ago, and nothing else", async () => {
    db = await testDb();
    await migrate(db);
    const [account] = await db.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('keep@devloop.test') RETURNING id");
    const sessions = new PgSessions(db);
    const make = async (status: string, daysAgo: number) => {
      const id = await sessions.create(account.id, null, "task");
      await sessions.store(id).append({ role: "assistant", content: [{ type: "text", text: "local secret = 1" }] });
      await sessions.store(id).saveToolResult("t1", "read_file", { id: "t1", ok: true, output: { content: "local secret = 1" } });
      await db!.query("UPDATE agent_sessions SET status = $2, run = '{\"finalText\":\"summary\",\"costUsd\":0.1}', updated_at = now() - make_interval(days => $3) WHERE id = $1", [id, status, daysAgo]);
      return id;
    };
    const oldDone = await make("done", 20);
    const oldPaused = await make("paused", 20);
    const recentDone = await make("done", 2);

    expect(await purgeOldSessions(db, 14)).toEqual({ messages: 2, toolResults: 1 });
    const left = await db.query<{ session_id: string }>("SELECT DISTINCT session_id FROM agent_messages ORDER BY session_id");
    expect(left.map((r) => r.session_id).sort()).toEqual([oldPaused, recentDone].sort());
    expect(await db.query("SELECT 1 FROM agent_tool_results WHERE session_id = $1", [oldDone])).toEqual([]);
    // The row stays: history, cost and summary.
    const [row] = await db.query<{ run: { finalText: string; costUsd: number } }>("SELECT run FROM agent_sessions WHERE id = $1", [oldDone]);
    expect(row.run).toMatchObject({ finalText: "summary", costUsd: 0.1 });
    expect(await purgeOldSessions(db, 14)).toEqual({ messages: 0, toolResults: 0 });
  });

  it("logs errors as one short line", () => {
    const long = new Error(`line one\n${"x".repeat(500)}\nline three`);
    const line = brief(long);
    expect(line).not.toContain("\n");
    expect(line.length).toBeLessThanOrEqual(201);
    expect(brief("plain")).toBe("plain");
  });
});
