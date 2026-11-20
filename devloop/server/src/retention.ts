// What the server keeps of the creator's code, and for how long (DESKTOP.md,
// gap 5). A session's messages and tool results carry file contents, so they
// are deleted a few days after the session ends; the session row stays (task,
// status, cost, steps, the agent's summary and the commit id) for the
// history, the usage ledger and the daily summary. Open sessions are never
// touched: they still need their messages to resume.
import type { Db } from "./db.js";

export const DEFAULT_RETENTION_DAYS = 14;
const FINISHED = ["done", "failed", "stopped"];

/** Deletes messages and tool results of sessions that ended more than `days` ago. */
export async function purgeOldSessions(db: Db, days = DEFAULT_RETENTION_DAYS): Promise<{ messages: number; toolResults: number }> {
  const old = `SELECT id FROM agent_sessions WHERE status = ANY($1) AND updated_at < now() - make_interval(days => $2)`;
  const messages = await db.query(`DELETE FROM agent_messages WHERE session_id IN (${old}) RETURNING 1`, [FINISHED, days]);
  const toolResults = await db.query(`DELETE FROM agent_tool_results WHERE session_id IN (${old}) RETURNING 1`, [FINISHED, days]);
  return { messages: messages.length, toolResults: toolResults.length };
}

/** One line, at most 200 characters: error text for logs, never a file's contents. */
export function brief(error: unknown): string {
  const text = error instanceof Error ? error.message : String(error);
  const line = text.replace(/\s+/g, " ").trim();
  return line.length > 200 ? `${line.slice(0, 200)}…` : line;
}
