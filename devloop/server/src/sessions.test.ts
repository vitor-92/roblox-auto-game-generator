import type Anthropic from "@anthropic-ai/sdk";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { runSession, type CreateMessage } from "./agent.js";
import { AppUnavailable, type ToolName, type ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { PgSessions, type SessionStore } from "./sessions.js";
import { testDb } from "./testdb.js";

type Block = Record<string, unknown>;
const USAGE = { input_tokens: 100, output_tokens: 10, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 };
const reply = (stop_reason: string, content: Block[]) =>
  ({ id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason, content, usage: USAGE }) as unknown as Anthropic.Beta.BetaMessage;
const toolUse = (id: string, name: string, input: Block): Block => ({ type: "tool_use", id, name, input });

function script(replies: (Anthropic.Beta.BetaMessage | Error)[]): CreateMessage {
  return async () => {
    const next = replies.shift();
    if (!next) throw new Error("script ran out");
    if (next instanceof Error) throw next;
    return next;
  };
}

/** A fake app that counts how often each tool call id was executed. */
function fakeApp() {
  const executed = new Map<string, number>();
  let n = 0;
  return {
    executed,
    bridge: {
      call: async (tool: ToolName, input: Record<string, unknown>): Promise<ToolResult> => {
        const key = `${tool}:${JSON.stringify(input)}`;
        executed.set(key, (executed.get(key) ?? 0) + 1);
        n += 1;
        return { id: String(n), ok: true, output: { tool } };
      },
    },
  };
}

let db: Db;
let sessions: PgSessions;
let accountId: string;

beforeEach(async () => {
  db = await testDb();
  await migrate(db);
  [{ id: accountId }] = await db.query<{ id: string }>("INSERT INTO accounts (email) VALUES ('s@devloop.test') RETURNING id");
  sessions = new PgSessions(db);
});

afterEach(async () => {
  await db.close();
});

describe("persistent sessions", () => {
  it("a crash between model calls resumes without repeating tools", async () => {
    const id = await sessions.create(accountId, null, "rename addPoints");
    const app = fakeApp();
    const first = script([
      reply("tool_use", [toolUse("t1", "read_file", { path: "a.luau" }), toolUse("t2", "edit_file", { path: "a.luau", old_text: "a", new_text: "b", replace_all: false })]),
      new Error("process killed"),
    ]);
    await expect(runSession({ store: sessions.store(id), bridge: app.bridge, createMessage: first })).rejects.toThrow("process killed");
    expect(await sessions.status(id)).toBe("running");
    expect(await sessions.unfinished()).toEqual([{ id, accountId, deviceId: null }]);
    expect((await sessions.store(id).messages()).map((m) => m.role)).toEqual(["user", "assistant", "user"]);

    const resumed = await runSession({ store: sessions.store(id), bridge: app.bridge, createMessage: script([reply("end_turn", [{ type: "text", text: "Renamed." }])]) });
    expect(resumed).toMatchObject({ outcome: "done", iterations: 2, finalText: "Renamed." });
    expect(resumed.toolCalls).toHaveLength(2);
    expect(resumed.costUsd).toBeCloseTo((2 * 100 * 4 + 2 * 10 * 20) / 1_000_000);
    expect([...app.executed.values()]).toEqual([1, 1]);
    expect(await sessions.status(id)).toBe("done");
    expect(await sessions.unfinished()).toEqual([]);
  });

  it("a crash between two tool calls runs only the missing one on resume", async () => {
    const id = await sessions.create(accountId, null, "two tools");
    const app = fakeApp();
    const store = sessions.store(id);
    let saves = 0;
    // The process dies right after the first result is saved.
    const dying: SessionStore = {
      ...store,
      saveToolResult: async (...args) => {
        await store.saveToolResult(...args);
        if (++saves === 1) throw new Error("process killed");
      },
    };
    const turn = reply("tool_use", [toolUse("a", "list_dir", { path: "" }), toolUse("b", "git_status", {})]);
    await expect(runSession({ store: dying, bridge: app.bridge, createMessage: script([turn]) })).rejects.toThrow("process killed");
    expect(await sessions.status(id)).toBe("waiting_tool");

    const resumed = await runSession({ store: sessions.store(id), bridge: app.bridge, createMessage: script([reply("end_turn", [{ type: "text", text: "ok" }])]) });
    expect(resumed.outcome).toBe("done");
    expect(app.executed.get('list_dir:{"path":""}')).toBe(1);
    expect(app.executed.get("git_status:{}")).toBe(1);
    const results = (await sessions.store(id).messages())[2].content as unknown as Block[];
    expect(results.map((r) => r.tool_use_id)).toEqual(["a", "b"]);
  });

  it("a finished session stays finished", async () => {
    const id = await sessions.create(accountId, null, "done");
    const app = fakeApp();
    await runSession({ store: sessions.store(id), bridge: app.bridge, createMessage: script([reply("end_turn", [{ type: "text", text: "ok" }])]) });
    const again = await runSession({ store: sessions.store(id), bridge: app.bridge, createMessage: script([]) });
    expect(again).toMatchObject({ outcome: "done", iterations: 1 });
  });

  it("budget and iteration caps end as stopped", async () => {
    const id = await sessions.create(accountId, null, "loop");
    const app = fakeApp();
    const loop = () => reply("tool_use", [toolUse(`x${Math.random()}`, "git_status", {})]);
    const run = await runSession({ store: sessions.store(id), bridge: app.bridge, createMessage: script([loop(), loop(), loop()]), maxIterations: 2 });
    expect(run.outcome).toBe("max_iterations");
    expect(await sessions.status(id)).toBe("stopped");
  });
  it("pauses when the app goes away and resends the same call id later", async () => {
    const id = await sessions.create(accountId, null, "edit while offline");
    const sentIds: (string | undefined)[] = [];
    let online = false;
    const bridge = {
      call: async (_tool: ToolName, _input: Record<string, unknown>, _timeout?: number, callId?: string): Promise<ToolResult> => {
        sentIds.push(callId);
        if (!online) throw new AppUnavailable("app disconnected");
        return { id: callId ?? "", ok: true, output: {} };
      },
    };
    const turn = reply("tool_use", [toolUse("toolu_42", "write_file", { path: "a.luau", content: "x" })]);
    const paused = await runSession({ store: sessions.store(id), bridge, createMessage: script([turn]) });
    expect(paused.outcome).toBe("paused");
    expect(await sessions.status(id)).toBe("paused");
    expect(await sessions.store(id).toolResult("toolu_42")).toBeUndefined();

    online = true;
    const done = await runSession({ store: sessions.store(id), bridge, createMessage: script([reply("end_turn", [{ type: "text", text: "ok" }])]) });
    expect(done.outcome).toBe("done");
    expect(sentIds).toEqual(["toolu_42", "toolu_42"]);
  });
});