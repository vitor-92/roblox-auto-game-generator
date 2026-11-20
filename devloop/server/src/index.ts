// DevLoop server entry point. Prompts, skills and our secrets live only on
// this side; secrets come from environment variables, never from files.
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { attachBridge } from "./bridge.js";
import { readConfig } from "./config.js";
import { databaseUp, migrate, postgres, type Db } from "./db.js";
import { health, healthStatus } from "./health.js";

const VERSION: string = JSON.parse(readFileSync(new URL("../package.json", import.meta.url), "utf8")).version;
const config = readConfig(process.env);
const db: Db | null = config.databaseUrl ? postgres(config.databaseUrl) : null;

const server = createServer((req, res) => {
  if (req.method === "GET" && req.url === "/health") {
    void (async () => {
      const body = health(VERSION, db ? ((await databaseUp(db)) ? "ok" : "down") : "not_configured");
      res.writeHead(healthStatus(body), { "content-type": "application/json", "cache-control": "no-store" });
      res.end(JSON.stringify(body));
    })();
    return;
  }
  res.writeHead(404, { "content-type": "application/json" });
  res.end(JSON.stringify({ error: "not found" }));
});

// The prototype bridge has no authentication (that is F2.3), so it only
// exists when asked for explicitly, and never in production.
if (config.devBridge) {
  attachBridge(server, () => console.log("app connected to /bridge"));
}

// Migrations run before the port opens: a failure exits, the health check
// never passes, and Railway keeps the previous deployment serving.
if (db) {
  const applied = await migrate(db);
  console.log(applied.length ? `migrations applied: ${applied.join(", ")}` : "database up to date");
}

server.listen(config.port, () => {
  console.log(`devloop-server ${VERSION} listening on :${config.port} (${config.production ? "production" : "development"})`);
});

for (const signal of ["SIGTERM", "SIGINT"] as const) {
  process.once(signal, () => {
    server.close();
    void db?.close().finally(() => process.exit(0));
    if (!db) process.exit(0);
  });
}
