// Authenticated tool bridges: one WebSocket per signed-in computer.
//
// The upgrade to WebSocket only happens with a valid access token in the
// `Authorization: Bearer` header; the connection then belongs to that
// account and device. Signing the device out or removing it closes its
// bridge at once. Pings every 30 s keep proxies (Railway) from dropping an
// idle connection and detect dead ones.
import type { IncomingMessage, Server } from "node:http";
import type { Duplex } from "node:stream";
import { WebSocketServer, type WebSocket } from "ws";
import type { Auth, Principal } from "./auth.js";
import { MAX_REPLY_BYTES, ToolBridge } from "./bridge.js";

export const PING_INTERVAL_MS = 30_000;

export type Connected = { principal: Principal; bridge: ToolBridge; socket: WebSocket; since: Date };

export class BridgeRegistry {
  private readonly byDevice = new Map<string, Connected>();

  add(entry: Connected) {
    // A device reconnecting replaces its old connection.
    this.byDevice.get(entry.principal.deviceId)?.socket.close(4000, "replaced by a newer connection");
    this.byDevice.set(entry.principal.deviceId, entry);
    entry.socket.once("close", () => {
      if (this.byDevice.get(entry.principal.deviceId) === entry) this.byDevice.delete(entry.principal.deviceId);
    });
  }

  device(deviceId: string): Connected | undefined {
    return this.byDevice.get(deviceId);
  }

  account(accountId: string): Connected[] {
    return [...this.byDevice.values()].filter((c) => c.principal.accountId === accountId);
  }

  /** Closes a device's bridge (signed out or removed). */
  disconnect(deviceId: string, reason: string) {
    this.byDevice.get(deviceId)?.socket.close(4001, reason);
  }

  get size() {
    return this.byDevice.size;
  }
}

function refuse(socket: Duplex, status: number, text: string) {
  socket.write(`HTTP/1.1 ${status} ${text}\r\nConnection: close\r\nContent-Length: 0\r\n\r\n`);
  socket.destroy();
}

export function attachAuthenticatedBridges(
  server: Server,
  auth: Auth,
  registry: BridgeRegistry,
  pingMs = PING_INTERVAL_MS,
  onConnected?: (principal: Principal) => void,
): WebSocketServer {
  const wss = new WebSocketServer({ noServer: true, maxPayload: MAX_REPLY_BYTES });

  server.on("upgrade", (req: IncomingMessage, socket: Duplex, head: Buffer) => {
    const path = new URL(req.url ?? "/", "http://localhost").pathname;
    if (path !== "/bridge") return refuse(socket, 404, "Not Found");
    auth.authenticate(req.headers.authorization).then(
      (principal) => {
        // A browser signed in to the website is not a computer: no bridge (F5.11).
        if (principal.kind === "web") return refuse(socket, 403, "Forbidden");
        wss.handleUpgrade(req, socket, head, (ws) => {
          const entry: Connected = { principal, bridge: new ToolBridge(ws), socket: ws, since: new Date() };
          registry.add(entry);
          keepAlive(ws, pingMs);
          onConnected?.(principal);
        });
      },
      () => refuse(socket, 401, "Unauthorized"),
    );
  });
  return wss;
}

export function keepAlive(ws: WebSocket, pingMs: number) {
  let alive = true;
  ws.on("pong", () => (alive = true));
  const timer = setInterval(() => {
    if (!alive) return ws.terminate();
    alive = false;
    ws.ping();
  }, pingMs);
  timer.unref();
  ws.once("close", () => clearInterval(timer));
}
