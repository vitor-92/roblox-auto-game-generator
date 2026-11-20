// DevLoop server entry point. Prompts, skills and our secrets live only on
// this side; secrets come from environment variables, never from files.
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { Auth, type Mailer } from "./auth.js";
import { attachBridge } from "./bridge.js";
import { attachAuthenticatedBridges, BridgeRegistry } from "./bridges.js";
import { readConfig } from "./config.js";
import { migrate, postgres, type Db } from "./db.js";
import { app } from "./http.js";

const VERSION: string = JSON.parse(readFileSync(new URL("../package.json", import.meta.url), "utf8")).version;
const config = readConfig(process.env);
const db: Db | null = config.databaseUrl ? postgres(config.databaseUrl) : null;

// No e-mail provider yet: codes go to the log only when allowed
// (operators read it); otherwise sign-in answers that e-mail is not set up.
const mailer: Mailer = async (email, code) => {
  if (!config.logLoginCodes) throw new Error("e-mail delivery is not configured");
  console.log(`login code for ${email}: ${code}`);
};
const auth = db && config.authSecret ? new Auth(db, config.authSecret, mailer) : null;

// Migrations run before the port opens: a failure exits, the health check
// never passes, and Railway keeps the previous deployment serving.
if (db) {
  const applied = await migrate(db);
  console.log(applied.length ? `migrations applied: ${applied.join(", ")}` : "database up to date");
}

const bridges = new BridgeRegistry();
const server = createServer(app({ version: VERSION, db, auth, bridges }));

// Apps connect to /bridge with their access token. Without accounts (no
// database or AUTH_SECRET), the unauthenticated prototype bridge exists only
// when asked for explicitly, and never in production.
if (auth) {
  attachAuthenticatedBridges(server, auth, bridges);
} else if (config.devBridge) {
  attachBridge(server, () => console.log("app connected to /bridge"));
}

server.listen(config.port, () => {
  console.log(`devloop-server ${VERSION} listening on :${config.port} (${config.production ? "production" : "development"})`);
});

for (const signal of ["SIGTERM", "SIGINT"] as const) {
  process.once(signal, () => {
    server.close();
    if (db) void db.close().finally(() => process.exit(0));
    else process.exit(0);
  });
}
