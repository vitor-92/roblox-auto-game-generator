import express from "express";
import { timingSafeEqual } from "node:crypto";
import { config as loadEnv } from "dotenv";
import { join } from "node:path";

const directory = process.env.CLIPS_DATA_DIR;
const key = process.env.PILOTBLOX_CLIPS_KEY;
if (!directory || !key || !/^[0-9a-f]{64}$/.test(key)) throw new Error("Launch the clips worker from PilotBlox.");
if (process.env.PILOTBLOX_WORKER_LIFETIME === "stdin") {
  const stop = () => process.exit(0);
  process.stdin.once("end", stop);
  process.stdin.once("error", stop);
  process.stdin.resume();
}
const settingsKey = process.env.TIKTOK_SETTINGS_KEY;
loadEnv({ path: join(directory, ".env") });
if (!settingsKey) delete process.env.TIKTOK_SETTINGS_KEY;
const { clipRoutes, startClipWorkers } = await import("./clip-routes.js");
const app = express();
app.disable("x-powered-by");
app.get("/api/health", (request, response) => {
  const provided = Buffer.from(request.get("x-pilotblox-clips") ?? "");
  const expected = Buffer.from(key);
  if (provided.length !== expected.length || !timingSafeEqual(provided, expected)) {
    response.sendStatus(403);
    return;
  }
  response.type("text").send("pilotblox-clips");
});
// The automatic Studio session sends its captures, up to 200 markers and each take's subject track.
app.use(express.json({ limit: "1mb" }));
app.use("/api", clipRoutes);
const server = app.listen(Number(process.env.PILOTBLOX_CLIPS_PORT) || 4311, "127.0.0.1", startClipWorkers);
server.on("error", (error: NodeJS.ErrnoException) => {
  console.error("Falha ao iniciar o serviço de clipes:", error.message);
  process.exit(error.code === "EADDRINUSE" ? 42 : 1);
});
server.requestTimeout = 30 * 60_000;
