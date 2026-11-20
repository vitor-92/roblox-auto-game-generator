// `npm run spend`: prints how much the agent and the idea generator have
// spent so far (dollars), from DATABASE_URL. Used to watch the testing cap.
import { readConfig } from "./config.js";
import { postgres } from "./db.js";

const config = readConfig(process.env);
if (!config.databaseUrl) {
  console.error("DATABASE_URL is not set");
  process.exit(1);
}
const db = postgres(config.databaseUrl);
try {
  const [row] = await db.query<{ sessions: number; ideas: number; session_count: number; idea_count: number }>(
    "SELECT coalesce((SELECT sum((run->>'costUsd')::float8) FROM agent_sessions), 0) AS sessions, coalesce((SELECT sum(cost_usd) FROM ideas), 0) AS ideas, (SELECT count(*)::int FROM agent_sessions) AS session_count, (SELECT count(*)::int FROM ideas) AS idea_count",
  );
  console.log(JSON.stringify({ ...row, total: Number(row.sessions) + Number(row.ideas) }));
} finally {
  await db.close();
}
