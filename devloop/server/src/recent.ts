// `npm run recent`: the latest sessions and schedule runs (status, outcome,
// steps, cost), without task text or file contents. For checking a live run
// from the operator's terminal: railway ssh --service server -- npm run recent
import { readConfig } from "./config.js";
import { postgres } from "./db.js";

const config = readConfig(process.env);
if (!config.databaseUrl) {
  console.error("DATABASE_URL is not set");
  process.exit(1);
}
const db = postgres(config.databaseUrl);
try {
  const sessions = await db.query<{ id: string; status: string; run: Record<string, any>; created_at: Date; updated_at: Date }>(
    "SELECT id, status, run, created_at, updated_at FROM agent_sessions ORDER BY created_at DESC LIMIT 5",
  );
  for (const s of sessions) {
    const run = s.run ?? {};
    const steps = (run.toolCalls ?? []).map((c: { name: string; ok: boolean; code?: string }) => `${c.name}${c.ok ? "" : `:${c.code}`}`).join(" ");
    console.log(JSON.stringify({ id: s.id.slice(0, 8), status: s.status, outcome: run.outcome, iterations: run.iterations, costUsd: run.costUsd, created: s.created_at, updated: s.updated_at, steps }));
  }
  const runs = await db.query("SELECT r.status, r.code, r.created_at, s.kind FROM schedule_runs r JOIN schedules s ON s.id = r.schedule_id ORDER BY r.created_at DESC LIMIT 5");
  for (const r of runs) console.log(JSON.stringify(r));
} finally {
  await db.close();
}
