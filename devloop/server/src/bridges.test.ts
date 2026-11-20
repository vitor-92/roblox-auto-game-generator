import { spawn } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { attachAuthenticatedBridges, BridgeRegistry } from "./bridges.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { BRIDGE_EXE } from "./testkit.js";
import { testDb } from "./testdb.js";

let db: Db;
let server: Server;
let registry: BridgeRegistry;
let base: string;
let project: string;
const outbox: string[] = [];

beforeEach(async () => {
  db = await testDb();
  await migrate(db);
  const auth = new Auth(db, "bridge-test-secret-0123456789-0123456789", async (_email, code) => void outbox.push(code));
  registry = new BridgeRegistry();
  server = createServer(app({ version: "test", db, auth, bridges: registry }));
  attachAuthenticatedBridges(server, auth, registry);
  await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
  base = `127.0.0.1:${(server.address() as AddressInfo).port}`;
  project = mkdtempSync(join(tmpdir(), "pilotblox-bridges-"));
  writeFileSync(join(project, "hello.txt"), "hi from the app");
});

afterEach(async () => {
  server.closeAllConnections();
  await new Promise((done) => server.close(done));
  await db.close();
  rmSync(project, { recursive: true, force: true });
});

async function post(path: string, body: unknown, token?: string) {
  const res = await fetch(`http://${base}${path}`, {
    method: "POST",
    headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify(body),
  });
  return (await res.json()) as Record<string, string>;
}

async function signIn(email: string) {
  await post("/auth/start", { email });
  return post("/auth/verify", { email, code: outbox.at(-1), deviceName: "PC", acceptTerms: true });
}

/** Runs the Rust bridge with the token in its environment; resolves with its exit code. */
function runBridge(token: string | undefined) {
  const child = spawn(BRIDGE_EXE, [`ws://${base}/bridge`, project], {
    stdio: ["ignore", "ignore", "pipe"],
    env: { ...process.env, DEVLOOP_BRIDGE_TOKEN: token ?? "" },
  });
  const exited = new Promise<number | null>((done) => child.once("exit", done));
  return { child, exited };
}

async function until(check: () => boolean, ms = 10_000) {
  const end = Date.now() + ms;
  while (!check()) {
    if (Date.now() > end) throw new Error("timed out");
    await new Promise((done) => setTimeout(done, 25));
  }
}

describe("authenticated bridge", () => {
  it("refuses an upgrade without a valid token", async () => {
    expect(await runBridge(undefined).exited).toBe(3);
    expect(await runBridge("not.a.token").exited).toBe(3);
    expect(registry.size).toBe(0);
  });

  it("serves tools for the signed-in device and closes on sign-out", async () => {
    const signed = await signIn("app@devloop.test");
    const { exited } = runBridge(signed.accessToken);
    await until(() => registry.size === 1);
    const connected = registry.device(signed.deviceId);
    expect(connected?.principal.deviceId).toBe(signed.deviceId);
    expect(registry.account(connected!.principal.accountId)).toHaveLength(1);

    const read = await connected!.bridge.call("read_file", { path: "hello.txt" });
    expect(read).toMatchObject({ ok: true, output: { content: "hi from the app" } });

    await post("/auth/logout", {}, signed.accessToken);
    expect(await exited).toBe(0);
    await until(() => registry.size === 0);
  });

  it("a reconnecting device replaces its old connection", async () => {
    const signed = await signIn("twice@devloop.test");
    const first = runBridge(signed.accessToken);
    await until(() => registry.size === 1);
    const old = registry.device(signed.deviceId);
    const second = runBridge(signed.accessToken);
    await until(() => registry.device(signed.deviceId) !== old);
    expect(await first.exited).toBe(0);
    expect(registry.size).toBe(1);
    second.child.kill();
    await second.exited;
  });
});
