import type Anthropic from "@anthropic-ai/sdk";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import type { CreateMessage } from "./agent.js";
import { Auth } from "./auth.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { isRojoProject, REVIEW_AFTER, SessionManager } from "./manager.js";
import { testDb } from "./testdb.js";

type Block = Record<string, unknown>;
const reply = (stop_reason: string, content: Block[]) =>
  ({ id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason, content, usage: { input_tokens: 100, output_tokens: 10, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } }) as unknown as Anthropic.Beta.BetaMessage;
const file = (content: string): ToolResult => ({ id: "x", ok: true, output: { path: "default.project.json", content } });

describe("Roblox projects only (gap 2)", () => {
  it("recognizes a Rojo project by its default.project.json", () => {
    expect(isRojoProject(file('{"name":"Fish","tree":{"$className":"DataModel"}}'))).toBe(true);
    expect(isRojoProject(file('{"name":"site","scripts":{}}'))).toBe(false);
    expect(isRojoProject(file("not json"))).toBe(false);
    expect(isRojoProject({ id: "x", ok: false, error: { code: "not_found", message: "no file" } })).toBe(false);
  });
});

let db: Db;
let server: Server;
afterEach(async () => {
  if (server) await new Promise((r) => server.close(r));
  if (db) await db.close();
  server = undefined as unknown as Server;
  db = undefined as unknown as Db;
});

async function harness(model: CreateMessage) {
  db = await testDb();
  await migrate(db);
  const outbox: string[] = [];
  const auth = new Auth(db, "scope-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
  const project = { content: '{"name":"Fish","tree":{"$className":"DataModel"}}' };
  const calls: string[] = [];
  const bridge = {
    call: async (tool: ToolName, input: Record<string, unknown>): Promise<ToolResult> => {
      calls.push(tool);
      if (tool === "read_file" && input.path === "default.project.json") return file(project.content);
      return { id: "x", ok: true, output: {} };
    },
  };
  const manager = new SessionManager({ db, bridgeFor: () => bridge, createMessage: model, spendCapUsd: 10 });
  server = createServer(app({ version: "t", db, auth, manager }));
  await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  const post = async (path: string, body: unknown, token?: string) => {
    const res = await fetch(base + path, { method: "POST", headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: JSON.stringify(body) });
    return { status: res.status, body: (await res.json()) as Record<string, any> };
  };
  await post("/auth/start", { email: "scope@devloop.test" });
  const me = (await post("/auth/verify", { email: "scope@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true })).body;
  return { post, me, manager, calls, project };
}

describe("sessions stay on the Roblox game", () => {
  it("a folder that is not a Rojo project gets no session", async () => {
    const h = await harness(async () => reply("end_turn", [{ type: "text", text: "ok" }]));
    h.project.content = '{"name":"my-website","dependencies":{}}';
    expect(await h.post("/sessions", { task: "make it faster" }, h.me.accessToken)).toMatchObject({ status: 422, body: { error: "not_roblox_project" } });
    h.project.content = '{"name":"Fish","tree":{"$className":"DataModel"}}';
    expect((await h.post("/sessions", { task: "make it faster" }, h.me.accessToken)).status).toBe(201);
  });

  it("an off-topic request is declined on the server, counted, not committed, and does not suspend the account", async () => {
    const turns: Anthropic.Beta.BetaMessage[] = [];
    const h = await harness(async () => turns.shift()!);
    const decline = () => {
      turns.push(
        reply("tool_use", [{ type: "tool_use", id: `d${turns.length}`, name: "decline_request", input: { reason: "This asks for a school essay, not work on the Roblox game." } }]),
        reply("end_turn", [{ type: "text", text: "PilotBlox only works on this Roblox game." }]),
      );
    };
    for (let i = 0; i < REVIEW_AFTER + 1; i++) {
      decline();
      const started = await h.post("/sessions", { task: "Write my history essay about Rome." }, h.me.accessToken);
      expect(started.status).toBe(201);
      await h.manager.settled(started.body.id);
    }
    // Only the project check reached the app: no decline, no commit.
    expect(h.calls.filter((c) => c !== "read_file")).toEqual([]);
    const events = await db.query<{ kind: string; n: number }>("SELECT kind, count(*)::int AS n FROM guard_events GROUP BY kind");
    expect(events).toEqual([{ kind: "off_topic", n: REVIEW_AFTER + 1 }]);
    // Declines are counted, but they are not extraction attempts: the account keeps working.
    turns.push(reply("end_turn", [{ type: "text", text: "Done." }]));
    expect((await h.post("/sessions", { task: "add a bonus fish" }, h.me.accessToken)).status).toBe(201);
  });
});
