// Test helpers: a real bridge (this server + the Rust `pilotblox-bridge`
// binary) over a project folder. Used by tests and the F0.4 prototype CLI.
import { spawn, type ChildProcess } from "node:child_process";
import { existsSync } from "node:fs";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { resolve } from "node:path";
import { WebSocketServer } from "ws";
import { MAX_REPLY_BYTES, ToolBridge } from "./bridge.js";
import { keepAlive, PING_INTERVAL_MS } from "./bridges.js";

export const BRIDGE_EXE = resolve(
  import.meta.dirname,
  "../../target/debug",
  process.platform === "win32" ? "pilotblox-bridge.exe" : "pilotblox-bridge",
);

export type LiveBridge = { bridge: ToolBridge; stop: () => Promise<void> };

/** Starts a bridge server on a free port and connects the Rust core to `project`. */
export async function startBridge(project: string): Promise<LiveBridge> {
  if (!existsSync(BRIDGE_EXE)) throw new Error(`missing ${BRIDGE_EXE}: run \`cargo build --workspace\` in devloop/ first`);
  const server: Server = createServer();
  let wss: WebSocketServer | undefined;
  const connected = new Promise<ToolBridge>((done) => {
    // Pings like the real server, or the core drops the link while the model thinks for a long turn.
    wss = new WebSocketServer({ server, path: "/bridge", maxPayload: MAX_REPLY_BYTES });
    wss.on("connection", (socket) => {
      keepAlive(socket, PING_INTERVAL_MS);
      done(new ToolBridge(socket));
    });
  });
  await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
  const { port } = server.address() as AddressInfo;
  const child: ChildProcess = spawn(BRIDGE_EXE, [`ws://127.0.0.1:${port}/bridge`, project], { stdio: ["ignore", "ignore", "pipe"] });
  const bridge = await connected;
  return {
    bridge,
    stop: async () => {
      // A child that already exited never fires "exit" again.
      const exited = child.exitCode !== null || child.signalCode !== null ? Promise.resolve() : new Promise((done) => child.once("exit", done));
      bridge.close();
      await exited;
      wss?.close();
      await new Promise((done) => server.close(done));
    },
  };
}
