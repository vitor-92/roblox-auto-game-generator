import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import type { ToolName, ToolResult } from "./bridge.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { SessionManager } from "./manager.js";
import { ownEnding, ownProvider, ownSystem, ownTools, parseOwnOutcome, parseOwnReport, OWN_SILENT_MS, OWN_STOP_SILENT_MS } from "./ownclaude.js";
import { testDb } from "./testdb.js";

let db: Db;
let server: Server;
let base: string;
let connected: Set<string>;
const outbox: string[] = [];
const toolLog: string[] = [];

const fakeBridge = {
  call: async (tool: ToolName, input: Record<string, unknown>): Promise<ToolResult> => {
    toolLog.push(`${tool} ${JSON.stringify(input)}`);
    return { id: "x", ok: true, output: tool === "git_commit" ? { commit: { id: "abcdef1234", short_id: "abcdef1", summary: "s" } } : {} };
  },
};

async function setup() {
  db = await testDb();
  await migrate(db);
  const auth = new Auth(db, "own-claude-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
  connected = new Set();
  // No model on this server: runs on the creator's account never call it.
  const manager = new SessionManager({ db, bridgeFor: (d) => (connected.has(d) ? fakeBridge : undefined), createMessage: null, requireRojo: false, spendCapUsd: 0 });
  server = createServer(app({ version: "t", db, auth, manager }));
  await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
}

function closeAfterEach() {
  afterEach(async () => {
    toolLog.length = 0;
    await new Promise((done) => server.close(done));
    await db.close();
  });
}

async function http(method: string, path: string, token?: string, body?: unknown) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, body: (await res.json()) as Record<string, any> };
}

async function signIn(email: string, device = "PC") {
  await http("POST", "/auth/start", undefined, { email });
  return (await http("POST", "/auth/verify", undefined, { email, code: outbox.at(-1), deviceName: device, acceptTerms: true })).body;
}

describe("runs on the creator's own Claude account", () => {
  closeAfterEach();

  it("hands out the instructions and tools, records the app's progress and commits at the end", async () => {
    await setup();
    const me = await signIn("own@devloop.test");
    expect((await http("POST", "/sessions/own", me.accessToken, { task: "add a bonus" })).body.error).toBe("app_not_connected");
    connected.add(me.deviceId);

    const started = await http("POST", "/sessions/own", me.accessToken, { task: "add a bonus", projectId: "a".repeat(16), kind: "cycle" });
    expect(started.status).toBe(201);
    const { id, system, tools, maxTurns } = started.body;
    expect(system).toContain("# Rules for every run");
    expect(system).toContain("mcp__pilotblox__");
    expect(tools.map((t: { name: string }) => t.name)).toEqual(expect.arrayContaining(["read_file", "run_checks", "game_metrics", "publish_place"]));
    expect(maxTurns).toBeGreaterThan(0);
    // One run per computer, as with server runs.
    expect((await http("POST", "/sessions/own", me.accessToken, { task: "again" })).body.error).toBe("busy");

    const report = { iterations: 3, toolCalls: [{ name: "mcp__pilotblox__read_file", ok: true, path: "src/a.luau" }, { name: "run_checks", ok: false, code: "checks_failed" }, { name: "Bash", ok: true }], finalText: "" };
    expect((await http("POST", `/sessions/${id}/own/report`, me.accessToken, report)).body).toEqual({ stop: false });
    const progress = (await http("GET", `/sessions/${id}`, me.accessToken)).body;
    expect(progress).toMatchObject({ status: "running", own: true, iterations: 3, priceUsd: 0 });
    // Unknown tools (Claude Code's own) are dropped; the prefix is taken off.
    expect(progress.steps).toEqual([{ tool: "read_file", path: "src/a.luau", ok: true }, { tool: "run_checks", ok: false, code: "checks_failed" }]);

    const metrics = await http("POST", `/sessions/${id}/own/tool`, me.accessToken, { name: "game_metrics", input: {} });
    expect(metrics.body.ok).toBe(true);
    expect((await http("POST", `/sessions/${id}/own/tool`, me.accessToken, { name: "read_file", input: {} })).body.ok).toBe(false);

    // Stop from the app's button: the next report says so.
    await http("POST", `/sessions/${id}/stop`, me.accessToken);
    expect((await http("POST", `/sessions/${id}/own/report`, me.accessToken, report)).body).toEqual({ stop: true });

    await http("POST", `/sessions/${id}/own/finish`, me.accessToken, { ...report, outcome: "done", finalText: "Added a bonus." });
    const done = (await http("GET", `/sessions/${id}`, me.accessToken)).body;
    expect(done).toMatchObject({ status: "done", finalText: "Added a bonus.", own: true });
    expect(toolLog.some((line) => line.startsWith("git_commit"))).toBe(true);
    // Finished: no more reports, and a new run can start.
    expect((await http("POST", `/sessions/${id}/own/report`, me.accessToken, report)).status).toBe(404);
    expect((await http("POST", "/sessions/own", me.accessToken, { task: "next" })).status).toBe(201);
  });

  it("only the device that started a run reports on it; a declined or limited run is not committed", async () => {
    await setup();
    const me = await signIn("own2@devloop.test");
    const other = await signIn("own2@devloop.test", "Laptop");
    connected.add(me.deviceId);
    const { id } = (await http("POST", "/sessions/own", me.accessToken, { task: "write my essay" })).body;
    expect((await http("POST", `/sessions/${id}/own/report`, other.accessToken, {})).status).toBe(404);

    await http("POST", `/sessions/${id}/own/tool`, me.accessToken, { name: "decline_request", input: { reason: "not the game" } });
    await http("POST", `/sessions/${id}/own/finish`, me.accessToken, { outcome: "done", finalText: "PilotBlox only works on this game." });
    expect(toolLog.some((line) => line.startsWith("git_commit"))).toBe(false);

    const second = (await http("POST", "/sessions/own", me.accessToken, { task: "add a shop" })).body.id;
    await http("POST", `/sessions/${second}/own/finish`, me.accessToken, { outcome: "claude_limit", finalText: "" });
    expect((await http("GET", `/sessions/${second}`, me.accessToken)).body).toMatchObject({ status: "stopped", stopCode: "claude_limit" });
    expect(toolLog.some((line) => line.startsWith("git_commit"))).toBe(false);

    const codex = (await http("POST", "/sessions/own", me.accessToken, { task: "add a pet", provider: "codex" })).body;
    expect(codex.system).toContain("own ChatGPT account");
    expect(codex.system).not.toContain("own Claude account");
    await http("POST", `/sessions/${codex.id}/own/finish`, me.accessToken, { outcome: "codex_limit", finalText: "" });
    expect((await http("GET", `/sessions/${codex.id}`, me.accessToken)).body).toMatchObject({ status: "stopped", stopCode: "codex_limit", own: true, provider: "codex" });
  });

  it("a run whose app went silent ends as failed instead of blocking the computer, and is never resumed by the server", async () => {
    await setup();
    const me = await signIn("own3@devloop.test");
    connected.add(me.deviceId);
    const { id } = (await http("POST", "/sessions/own", me.accessToken, { task: "add a bonus" })).body;
    await db.query("UPDATE agent_sessions SET run = run || jsonb_build_object('reportedAt', $2::float8) WHERE id = $1", [id, Date.now() - OWN_SILENT_MS - 1000]);
    expect((await http("POST", "/sessions/own", me.accessToken, { task: "next" })).status).toBe(201);
    expect((await http("GET", `/sessions/${id}`, me.accessToken)).body.status).toBe("failed");
  });

  it("a run whose app went away (closed or updated mid-run) shows as failed when it is looked at, so a queue waiting on it moves on", async () => {
    await setup();
    const me = await signIn("own-gone@devloop.test");
    connected.add(me.deviceId);
    const { id } = (await http("POST", "/sessions/own", me.accessToken, { task: "add a bonus", projectId: "e".repeat(16), parallel: true })).body;
    expect((await http("GET", `/sessions/${id}`, me.accessToken)).body.status).toBe("running");
    await db.query("UPDATE agent_sessions SET run = run || jsonb_build_object('reportedAt', $2::float8) WHERE id = $1", [id, Date.now() - OWN_SILENT_MS - 1000]);
    expect((await http("GET", `/sessions/${id}`, me.accessToken)).body.status).toBe("failed");
  });

  it("Stop ends at once a run whose app went away, and waits for a live one's next report", async () => {
    await setup();
    const me = await signIn("own4@devloop.test");
    connected.add(me.deviceId);
    const live = (await http("POST", "/sessions/own", me.accessToken, { task: "add a bonus" })).body.id;
    await http("POST", `/sessions/${live}/stop`, me.accessToken);
    // A live run is still reporting: it hears the stop and ends itself.
    expect((await http("GET", `/sessions/${live}`, me.accessToken)).body.status).toBe("running");
    expect((await http("POST", `/sessions/${live}/own/report`, me.accessToken, { iterations: 1, toolCalls: [] })).body).toEqual({ stop: true });
    await http("POST", `/sessions/${live}/own/finish`, me.accessToken, { outcome: "stopped", finalText: "" });

    const gone = (await http("POST", "/sessions/own", me.accessToken, { task: "add a shop" })).body.id;
    await db.query("UPDATE agent_sessions SET run = run || jsonb_build_object('reportedAt', $2::float8) WHERE id = $1", [gone, Date.now() - OWN_STOP_SILENT_MS - 1000]);
    await http("POST", `/sessions/${gone}/stop`, me.accessToken);
    expect((await http("GET", `/sessions/${gone}`, me.accessToken)).body.status).toBe("stopped");
    // The computer is free for the next run.
    expect((await http("POST", "/sessions/own", me.accessToken, { task: "next" })).status).toBe(201);
  });
});

describe("own-account rules", () => {
  it("runs up to three games at once on the creator's own account when the app routes calls by game", async () => {
    await setup();
    const me = await signIn("own-three@devloop.test");
    connected.add(me.deviceId);
    const start = (game: string, parallel = true) => http("POST", "/sessions/own", me.accessToken, { task: `work on ${game}`, projectId: game.repeat(16), parallel });
    expect((await start("a")).status).toBe(201);
    expect((await start("a")).body.error).toBe("busy");
    expect((await start("b", false)).body.error).toBe("busy");
    expect((await start("b")).status).toBe(201);
    expect((await start("c")).status).toBe(201);
    expect((await start("d")).body.error).toBe("too_many_sessions");
    const [row] = await db.query<{ parallel: boolean }>("SELECT parallel FROM agent_sessions WHERE task = 'work on a'");
    expect(row.parallel).toBe(true);
  });

  it("reports are checked and capped", () => {
    const r = parseOwnReport({ iterations: -1, toolCalls: [{ name: "edit_file", ok: true, path: "x".repeat(500) }, { name: "edit_file", ok: false, code: "Bad Code!" }, "junk"], finalText: 5 });
    expect(r.iterations).toBe(0);
    expect(r.toolCalls[0].path).toHaveLength(200);
    expect(r.toolCalls[1]).toEqual({ name: "edit_file", ok: false });
    expect(r.finalText).toBe("");
    expect(parseOwnReport({ toolCalls: Array.from({ length: 900 }, () => ({ name: "list_dir", ok: true })) }).toolCalls).toHaveLength(500);
    expect(parseOwnReport(null)).toEqual({ iterations: 0, toolCalls: [], finalText: "" });
  });

  it("endings map to a status and an outcome", () => {
    expect(parseOwnOutcome("nonsense")).toBe("failed");
    expect(ownEnding("done").status).toBe("done");
    expect(ownEnding("claude_limit")).toEqual({ status: "stopped", run: { outcome: "limit", limit: "claude_limit" } });
    expect(ownEnding("max_turns").run.outcome).toBe("max_iterations");
    expect(ownEnding("codex_limit")).toEqual({ status: "stopped", run: { outcome: "limit", limit: "codex_limit" } });
    expect(ownProvider("codex")).toBe("codex");
    expect(ownProvider("gpt")).toBe("claude");
  });

  it("every kind gets the rules, the mode note and its skill; tools carry a schema", () => {
    for (const kind of ["cycle", "first_build", "fix", "launch_prepare", "analysis"] as const) expect(ownSystem(kind)).toContain("own Claude account");
    for (const tool of ownTools()) expect(tool.inputSchema).toMatchObject({ type: "object" });
  });
});
