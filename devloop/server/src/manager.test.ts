import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import type { CreateMessage } from "./agent.js";
import { Auth } from "./auth.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { testDb } from "./testdb.js";

type Block = Record<string, unknown>;
const USAGE = { input_tokens: 1000, output_tokens: 100, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 };
const reply = (stop_reason: string, content: Block[]) =>
  ({ id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason, content, usage: USAGE }) as unknown as Anthropic.Beta.BetaMessage;

let db: Db;
let server: Server;
let base: string;
let manager: SessionManager;
let connected: Set<string>;
let model: CreateMessage;
const outbox: string[] = [];
const toolLog: string[] = [];

const fakeBridge = {
  call: async (tool: ToolName, input: Record<string, unknown>): Promise<ToolResult> => {
    toolLog.push(`${tool} ${JSON.stringify(input)}`);
    return { id: "x", ok: true, output: {} };
  },
};

async function setup(spendCapUsd = 10) {
  db = await testDb();
  await migrate(db);
  const auth = new Auth(db, "manager-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
  connected = new Set();
  manager = new SessionManager({
    db,
    bridgeFor: (deviceId) => (connected.has(deviceId) ? fakeBridge : undefined),
    createMessage: (params) => model(params),
    requireRojo: false, spendCapUsd,
  });
  server = createServer(app({ version: "t", db, auth, manager }));
  await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
}

beforeEach(async () => {
  toolLog.length = 0;
});

afterEach(async () => {
  await new Promise((done) => server.close(done));
  await db.close();
});

async function http(method: string, path: string, token?: string, body?: unknown) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, body: (await res.json()) as Record<string, any> };
}

async function signIn(email: string) {
  await http("POST", "/auth/start", undefined, { email });
  return (await http("POST", "/auth/verify", undefined, { email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body;
}

describe("agent sessions over HTTP", () => {
  it("runs a session on the connected device and reports progress without the prompt", async () => {
    await setup();
    const me = await signIn("run@devloop.test");
    expect((await http("POST", "/sessions", me.accessToken, { task: "add a bonus" })).body.error).toBe("app_not_connected");

    connected.add(me.deviceId);
    const replies = [
      reply("tool_use", [{ type: "thinking", thinking: "secret plan", signature: "s" }, { type: "tool_use", id: "t1", name: "write_file", input: { path: "src/Bonus.luau", content: "return 10" } }]),
      reply("end_turn", [{ type: "text", text: "Added a bonus module." }]),
    ];
    let system = "";
    model = async (params) => {
      system = JSON.stringify(params.system);
      return replies.shift()!;
    };
    const started = await http("POST", "/sessions", me.accessToken, { task: "add a bonus" });
    expect(started.status).toBe(201);
    await manager.settled(started.body.id);

    const progress = await http("GET", `/sessions/${started.body.id}`, me.accessToken);
    expect(progress.body).toMatchObject({
      task: "add a bonus",
      status: "done",
      iterations: 2,
      finalText: "Added a bonus module.",
      steps: [{ tool: "write_file", path: "src/Bonus.luau", ok: true }],
    });
    // The app gets the price (real cost x1.3), never the real cost.
    expect(progress.body.priceUsd).toBeCloseTo(((2 * 1000 * 4 + 2 * 100 * 20) / 1_000_000) * 1.3, 4);
    expect(progress.body).not.toHaveProperty("costUsd");
    const text = JSON.stringify(progress.body);
    expect(text).not.toContain("secret plan");
    expect(text).not.toContain("PilotBlox's agent");
    expect(toolLog[0]).toBe('write_file {"path":"src/Bonus.luau","content":"return 10"}');
    // The finished cycle is committed with the task and the agent's summary.
    expect(toolLog[1]).toBe('git_commit {"message":"PilotBlox: add a bonus\\n\\nAdded a bonus module."}');
    expect(toolLog).toHaveLength(2);
    // The skill went into the model's system prompt, and only there.
    expect(system).toContain("# Work cycle");
    expect(text).not.toContain("Work cycle");

    const list = await http("GET", "/sessions", me.accessToken);
    expect(list.body.sessions.map((s: { id: string }) => s.id)).toEqual([started.body.id]);

    // The kind picks the instructions; the app sends no instructions of its own.
    const systemOf = async (kind: unknown) => {
      model = async (params) => {
        system = JSON.stringify(params.system);
        return reply("end_turn", [{ type: "text", text: "Done." }]);
      };
      const next = await http("POST", "/sessions", me.accessToken, { task: "Prepare the page", kind });
      await manager.settled(next.body.id);
      return system;
    };
    const launch = await systemOf("launch_prepare");
    expect(launch).toContain("# Prepare the launch");
    expect(launch).toContain("# Rules for every run");
    expect(launch).not.toContain("# Work cycle");
    expect(launch).not.toContain("# Roblox craft notes");
    expect(await systemOf("first_build")).toContain("# Roblox craft notes");
    expect(await systemOf("analysis")).toContain("# Weekly analysis");
    expect(await systemOf("fix")).toContain("# Fix what is broken");
    // An unknown kind is a plain work cycle, like an app that sends none.
    expect(await systemOf("write my homework")).toContain("# Work cycle");

    const other = await signIn("other@devloop.test");
    expect((await http("GET", `/sessions/${started.body.id}`, other.accessToken)).status).toBe(404);
    expect((await http("POST", `/sessions/${started.body.id}/stop`, other.accessToken)).status).toBe(404);
    expect((await http("GET", "/sessions", other.accessToken)).body.sessions).toEqual([]);
  });

  it("stop ends the session before its next step", async () => {
    await setup();
    const me = await signIn("stop@devloop.test");
    connected.add(me.deviceId);
    let release!: () => void;
    const gate = new Promise<void>((done) => (release = done));
    model = async () => {
      await gate;
      return reply("tool_use", [{ type: "tool_use", id: "t1", name: "git_status", input: {} }]);
    };
    const started = await http("POST", "/sessions", me.accessToken, { task: "loop forever" });
    expect((await http("POST", "/sessions", me.accessToken, { task: "second" })).body.error).toBe("busy");
    expect((await http("POST", `/sessions/${started.body.id}/stop`, me.accessToken)).status).toBe(202);
    release();
    await manager.settled(started.body.id);
    const progress = await http("GET", `/sessions/${started.body.id}`, me.accessToken);
    expect(progress.body.status).toBe("stopped");
    // No tool ran after stop.
    expect(toolLog).toEqual([]);
  });

  it("refuses new sessions past the spend cap and bad tasks", async () => {
    await setup(0);
    const me = await signIn("cap@devloop.test");
    connected.add(me.deviceId);
    expect((await http("POST", "/sessions", me.accessToken, { task: "x" })).body.error).toBe("spend_cap");
    expect((await http("POST", "/sessions", me.accessToken, { task: "   " })).body.error).toBe("invalid_task");
    // A typed request stays short; the first version carries the whole concept and may be longer.
    expect((await http("POST", "/sessions", me.accessToken, { task: "x".repeat(5000) })).body.error).toBe("invalid_task");
    expect((await http("POST", "/sessions", me.accessToken, { task: "x".repeat(5000), kind: "first_build" })).body.error).toBe("spend_cap");
    expect((await http("GET", "/sessions/not-a-uuid", me.accessToken)).status).toBe(404);
  });
});
