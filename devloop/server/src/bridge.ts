// Server side of the remote tools. The agent runs here; each tool call goes
// to the creator's app over a WebSocket and the Rust core runs it inside the
// project folder. Everything that comes back is untrusted data.
import type { Server } from "node:http";
import { WebSocket, WebSocketServer } from "ws";

export type ToolName =
  | "read_file"
  | "edit_file"
  | "list_dir"
  | "search_text"
  | "write_file"
  | "delete_file"
  | "run_checks"
  | "git_status"
  | "git_commit"
  | "select_project"
  | "rollback_live"
  | "publish_place"
  | "create_products"
  | "studio_state"
  | "studio_play"
  | "studio_output"
  | "showcase_take"
  | "cloud_test";

export type ToolResult =
  | { id: string; ok: true; output: Record<string, unknown> }
  | { id: string | null; ok: false; error: { code: string; message: string } };

/** Largest reply accepted from an app (a 1 MB file plus JSON escaping). */
export const MAX_REPLY_BYTES = 4 * 1024 * 1024;

/** Validates a reply from the app. Throws on anything off-protocol. */
export function parseToolResult(raw: string): ToolResult {
  if (raw.length > MAX_REPLY_BYTES) throw new Error("reply too large");
  const value: unknown = JSON.parse(raw);
  if (typeof value !== "object" || value === null || Array.isArray(value)) throw new Error("reply is not an object");
  const reply = value as Record<string, unknown>;
  const id = reply.id;
  if (reply.ok === true) {
    if (typeof id !== "string") throw new Error("reply without id");
    const output = reply.output;
    if (typeof output !== "object" || output === null || Array.isArray(output)) throw new Error("reply without output");
    return { id, ok: true, output: output as Record<string, unknown> };
  }
  if (reply.ok === false) {
    if (typeof id !== "string" && id !== null) throw new Error("reply with a bad id");
    const error = reply.error as Record<string, unknown> | undefined;
    if (!error || typeof error.code !== "string" || typeof error.message !== "string") throw new Error("reply without error");
    return { id, ok: false, error: { code: error.code, message: error.message } };
  }
  throw new Error("reply without ok");
}

type Pending = { resolve: (result: ToolResult) => void; reject: (error: Error) => void; timer: NodeJS.Timeout };

/** The app went away (or never answered): the call may be sent again later with the same id. */
export class AppUnavailable extends Error {}

/** One app connection. `call` sends a tool request and waits for its reply. */
export class ToolBridge {
  private nextId = 1;
  private readonly pending = new Map<string, Pending>();

  constructor(private readonly socket: WebSocket) {
    socket.on("message", (data, isBinary) => {
      if (isBinary) return;
      let result: ToolResult;
      try {
        result = parseToolResult(data.toString());
      } catch {
        return; // off-protocol replies are dropped; the call times out
      }
      if (result.id === null) return;
      const waiting = this.pending.get(result.id);
      if (!waiting) return;
      this.pending.delete(result.id);
      clearTimeout(waiting.timer);
      waiting.resolve(result);
    });
    socket.on("close", () => this.failAll(new AppUnavailable("app disconnected")));
  }

  /**
   * Sends a tool request and waits for its reply. `callId` lets a resumed
   * session send the same call again: the app answers a repeated id from
   * its memory instead of running the tool twice.
   */
  call(tool: ToolName, input: Record<string, unknown>, timeoutMs = 30_000, callId?: string, project?: string): Promise<ToolResult> {
    if (this.socket.readyState !== WebSocket.OPEN) return Promise.reject(new AppUnavailable("app not connected"));
    const id = callId ?? String(this.nextId++);
    if (this.pending.has(id)) return Promise.reject(new Error(`call ${id} is already waiting`));
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new AppUnavailable(`tool ${tool} timed out`));
      }, timeoutMs);
      this.pending.set(id, { resolve, reject, timer });
      // project: the game the call acts on, for apps that run two games at once (only those get it).
      this.socket.send(JSON.stringify(project ? { id, tool, input, project } : { id, tool, input }));
    });
  }

  close(): void {
    this.socket.close();
  }

  private failAll(error: Error): void {
    for (const [id, waiting] of this.pending) {
      clearTimeout(waiting.timer);
      waiting.reject(error);
      this.pending.delete(id);
    }
  }
}

/** The same bridge with every call naming one game (a session of an app that runs games in parallel). */
export function inGame(bridge: Pick<ToolBridge, "call">, project: string): Pick<ToolBridge, "call"> {
  return { call: (tool, input, timeoutMs, callId) => bridge.call(tool, input, timeoutMs, callId, project) };
}

/**
 * Accepts app connections on `/bridge`. Prototype only: no authentication
 * yet (phase 2 adds the session token check before upgrading).
 */
export function attachBridge(server: Server, onBridge: (bridge: ToolBridge) => void): WebSocketServer {
  const wss = new WebSocketServer({ server, path: "/bridge", maxPayload: MAX_REPLY_BYTES });
  wss.on("connection", (socket) => onBridge(new ToolBridge(socket)));
  return wss;
}
