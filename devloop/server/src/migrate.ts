// `npm run migrate`: applies pending migrations to DATABASE_URL. Railway runs
// it before each deploy (preDeployCommand), so a failed migration stops the
// deploy and the old version keeps serving.
import { readConfig } from "./config.js";
import { migrate, postgres } from "./db.js";

const config = readConfig(process.env);
if (!config.databaseUrl) {
  console.error("DATABASE_URL is not set");
  process.exit(1);
}
const db = postgres(config.databaseUrl);
try {
  const applied = await migrate(db);
  console.log(applied.length ? `applied: ${applied.join(", ")}` : "database up to date");
} finally {
  await db.close();
}
