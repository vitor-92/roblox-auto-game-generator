import { spawn, type ChildProcess } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import type { WebSocketServer } from "ws";
import { attachBridge, parseToolResult, type ToolBridge } from "./bridge.js";

describe("parseToolResult", () => {
  it("accepts well-formed replies", () => {
    expect(parseToolResult('{"id":"1","ok":true,"output":{"content":"x"}}')).toEqual({ id: "1", ok: true, output: { content: "x" } });
    expect(parseToolResult('{"id":null,"ok":false,"error":{"code":"bad_request","message":"m"}}').ok).toBe(false);
  });

  it("rejects anything off-protocol", () => {
    for (const raw of ["[]", "null", '{"id":"1"}', '{"id":1,"ok":true,"output":{}}', '{"id":"1","ok":true}', '{"id":"1","ok":false,"error":{"code":1}}', "nope"]) {
      expect(() => parseToolResult(raw), raw).toThrow();
    }
  });
});

// End to end: this server, the Rust bridge binary, a real project folder.
const exe = resolve(import.meta.dirname, "../../target/debug", process.platform === "win32" ? "devloop-bridge.exe" : "devloop-bridge");

describe("remote tools through the Rust core", () => {
  let server: Server;
  let wss: WebSocketServer;
  let child: ChildProcess;
  let bridge: ToolBridge;
  let project: string;
  let outside: string;

  beforeAll(async () => {
    if (!existsSync(exe)) throw new Error(`missing ${exe}: run \`cargo build --workspace\` in devloop/ first`);
    project = mkdtempSync(join(tmpdir(), "devloop-project-"));
    outside = mkdtempSync(join(tmpdir(), "devloop-outside-"));
    mkdirSync(join(project, "src"));
    writeFileSync(join(project, "src", "Greeter.luau"), "local function greet(name)\n\treturn 'hi ' .. name\nend\nreturn greet\n");
    writeFileSync(join(outside, "secret.txt"), "do not read");

    server = createServer();
    const connected = new Promise<ToolBridge>((done) => {
      wss = attachBridge(server, done);
    });
    await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
    const { port } = server.address() as AddressInfo;
    child = spawn(exe, [`ws://127.0.0.1:${port}/bridge`, project], { stdio: ["ignore", "ignore", "pipe"] });
    bridge = await connected;
  });

  afterAll(async () => {
    const exited = child ? new Promise((done) => child.once("exit", done)) : Promise.resolve();
    bridge?.close();
    await exited;
    wss?.close();
    await new Promise((done) => server?.close(done));
    rmSync(project, { recursive: true, force: true });
    rmSync(outside, { recursive: true, force: true });
  });

  it("reads a file", async () => {
    const result = await bridge.call("read_file", { path: "src/Greeter.luau" });
    expect(result.ok).toBe(true);
    if (result.ok) expect(result.output.content).toContain("return 'hi ' .. name");
  });

  it("edits a file on disk", async () => {
    const result = await bridge.call("edit_file", { path: "src/Greeter.luau", old_text: "greet", new_text: "welcome", replace_all: true });
    expect(result).toMatchObject({ ok: true, output: { replacements: 2 } });
    expect(readFileSync(join(project, "src", "Greeter.luau"), "utf8")).toContain("local function welcome(name)");
  });

  it("refuses paths outside the project", async () => {
    const attempts = [
      { path: "../" + outside.split(/[\\/]/).pop() + "/secret.txt" },
      { path: join(outside, "secret.txt") },
      { path: ".git/config" },
    ];
    for (const input of attempts) {
      const result = await bridge.call("read_file", input);
      expect(result.ok, JSON.stringify(input)).toBe(false);
      if (!result.ok) expect(result.error.code).toBe("invalid_path");
    }
  });

  it("refuses tools outside the fixed list", async () => {
    const result = await bridge.call("delete_file" as never, { path: "src/Greeter.luau" });
    expect(result).toMatchObject({ ok: false, error: { code: "unknown_tool" } });
    expect(existsSync(join(project, "src", "Greeter.luau"))).toBe(true);
  });
});
