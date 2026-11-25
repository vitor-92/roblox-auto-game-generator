// Where an agent session keeps its state. The loop in agent.ts writes every
// message and tool result here as it happens; reading it back resumes the
// cycle where it stopped.
import type Anthropic from "@anthropic-ai/sdk";
import type { ToolResult } from "./bridge.js";
import type { Db } from "./db.js";
import type { SessionKind } from "./skills.js";

export type MessageParam = Anthropic.Beta.BetaMessageParam;
/** What the first message of a session may become: the task, or text blocks before it. */
export type OpeningContent = string | Anthropic.Beta.BetaTextBlockParam[];

export type SessionStatus = "queued" | "running" | "waiting_tool" | "waiting_approval" | "paused" | "done" | "failed" | "stopped";

/** Running totals of a session (the `AgentRun` of agent.ts). */
export type RunSnapshot = Record<string, unknown>;

export interface SessionStore {
  messages(): Promise<MessageParam[]>;
  append(message: MessageParam): Promise<void>;
  /** Replaces the first message while it is the only one (before the first model call). */
  setOpening(content: OpeningContent): Promise<void>;
  /** A tool result saved earlier for this call, if any. */
  toolResult(callId: string): Promise<ToolResult | undefined>;
  saveToolResult(callId: string, tool: string, result: ToolResult): Promise<void>;
  saveRun(run: RunSnapshot, status: SessionStatus): Promise<void>;
  run(): Promise<RunSnapshot | undefined>;
}

/** In memory: the local CLI and tests. */
export class MemoryStore implements SessionStore {
  readonly saved: MessageParam[] = [];
  readonly results = new Map<string, ToolResult>();
  status: SessionStatus = "running";
  snapshot: RunSnapshot | undefined;

  constructor(task: string) {
    this.saved.push({ role: "user", content: task });
  }
  async messages() {
    return structuredClone(this.saved);
  }
  async append(message: MessageParam) {
    this.saved.push(structuredClone(message));
  }
  async setOpening(content: OpeningContent) {
    if (this.saved.length === 1) this.saved[0] = { role: "user", content: structuredClone(content) };
  }
  async toolResult(callId: string) {
    return this.results.get(callId);
  }
  async saveToolResult(callId: string, _tool: string, result: ToolResult) {
    this.results.set(callId, result);
  }
  async saveRun(run: RunSnapshot, status: SessionStatus) {
    this.snapshot = structuredClone(run);
    this.status = status;
  }
  async run() {
    return this.snapshot;
  }
}

/** In Postgres: one row per session, message and tool result. */
export class PgSessions {
  constructor(private readonly db: Db) {}

  /** Starts a session with the task as its first message. */
  async create(accountId: string, deviceId: string | null, task: string, projectId: string | null = null, kind: SessionKind = "cycle", parallel = false): Promise<string> {
    return this.db.transaction(async (tx) => {
      const [row] = await tx.query<{ id: string }>(
        "INSERT INTO agent_sessions (account_id, device_id, task, status, project_id, kind, parallel) VALUES ($1, $2, $3, 'running', $4, $5, $6) RETURNING id",
        [accountId, deviceId, task, projectId, kind, parallel],
      );
      await tx.query("INSERT INTO agent_messages (session_id, seq, role, content) VALUES ($1, 0, 'user', $2)", [row.id, JSON.stringify(task)]);
      return row.id;
    });
  }

  store(sessionId: string): SessionStore {
    const db = this.db;
    return {
      async messages() {
        const rows = await db.query<{ role: "user" | "assistant"; content: unknown }>(
          "SELECT role, content FROM agent_messages WHERE session_id = $1 ORDER BY seq",
          [sessionId],
        );
        // jsonb comes back already parsed (a string stays a string).
        return rows.map((r) => ({ role: r.role, content: r.content }) as MessageParam);
      },
      async append(message) {
        await db.query(
          "INSERT INTO agent_messages (session_id, seq, role, content) SELECT $1, coalesce(max(seq) + 1, 0), $2, $3 FROM agent_messages WHERE session_id = $1",
          [sessionId, message.role, JSON.stringify(message.content)],
        );
      },
      async setOpening(content) {
        // Only while the task is the only message: later turns may already rest on it.
        await db.query(
          "UPDATE agent_messages SET content = $2 WHERE session_id = $1 AND seq = 0 AND (SELECT count(*) FROM agent_messages WHERE session_id = $1) = 1",
          [sessionId, JSON.stringify(content)],
        );
      },
      async toolResult(callId) {
        const rows = await db.query<{ result: unknown }>("SELECT result FROM agent_tool_results WHERE session_id = $1 AND call_id = $2", [sessionId, callId]);
        const raw = rows[0]?.result;
        return raw === undefined ? undefined : (raw as ToolResult);
      },
      async saveToolResult(callId, tool, result) {
        await db.query(
          "INSERT INTO agent_tool_results (session_id, call_id, tool, result) VALUES ($1, $2, $3, $4) ON CONFLICT (session_id, call_id) DO NOTHING",
          [sessionId, callId, tool, JSON.stringify(result)],
        );
      },
      async saveRun(run, status) {
        await db.query("UPDATE agent_sessions SET run = $2, status = $3, updated_at = now() WHERE id = $1", [sessionId, JSON.stringify(run), status]);
      },
      async run() {
        const rows = await db.query<{ run: unknown }>("SELECT run FROM agent_sessions WHERE id = $1", [sessionId]);
        const raw = rows[0]?.run;
        if (raw === undefined) return undefined;
        const value = raw as RunSnapshot;
        return Object.keys(value).length ? value : undefined;
      },
    };
  }

  async status(sessionId: string): Promise<SessionStatus | undefined> {
    const rows = await this.db.query<{ status: SessionStatus }>("SELECT status FROM agent_sessions WHERE id = $1", [sessionId]);
    return rows[0]?.status;
  }

  /** Sessions a restart must pick up again. */
  async unfinished(): Promise<{ id: string; accountId: string; deviceId: string | null }[]> {
    const rows = await this.db.query<{ id: string; account_id: string; device_id: string | null }>(
      "SELECT id, account_id, device_id FROM agent_sessions WHERE status IN ('queued', 'running', 'waiting_tool', 'waiting_approval') ORDER BY created_at",
    );
    return rows.map((r) => ({ id: r.id, accountId: r.account_id, deviceId: r.device_id }));
  }
}
