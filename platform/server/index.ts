// Local API for the platform web app. Binds to 127.0.0.1 only: it reads the
// repository and calls Open Cloud with the key from .env, which never
// leaves this process.

import express from "express";
import { clipRoutes, startClipWorkers } from "./clip-routes.js";
import { setIdeaStatus } from "./ideas.js";
import { clearCache, gameDetail, ideasOverview, knowledge, portfolio } from "./service.js";

const PORT = 4310;
const app = express();
app.use(express.json({ limit: "10kb" }));
app.use("/api", clipRoutes);

app.get("/api/portfolio", async (_request, response) => {
  try {
    response.json(await portfolio());
  } catch (error) {
    response.status(500).json({ error: error instanceof Error ? error.message : String(error) });
  }
});

app.get("/api/games/:slot", async (request, response) => {
  const days = Math.min(Math.max(Number(request.query.days) || 14, 1), 60);
  try {
    const detail = await gameDetail(request.params.slot, days);
    if (!detail) {
      response.status(404).json({ error: "Unknown slot" });
      return;
    }
    response.json(detail);
  } catch (error) {
    response.status(500).json({ error: error instanceof Error ? error.message : String(error) });
  }
});

app.get("/api/ideas", (_request, response) => {
  try {
    response.json(ideasOverview());
  } catch (error) {
    response.status(500).json({ error: error instanceof Error ? error.message : String(error) });
  }
});

// Record the status and reason in the idea file.
app.post("/api/ideas/:id/status", (request, response) => {
  const status = request.body?.status;
  const reason = typeof request.body?.reason === "string" ? request.body.reason : "";
  if (status !== "rejected" && status !== "candidate") {
    response.status(400).json({ error: "status must be rejected or candidate" });
    return;
  }
  try {
    response.json(setIdeaStatus(request.params.id, status, reason));
  } catch (error) {
    response.status(400).json({ error: error instanceof Error ? error.message : String(error) });
  }
});

app.get("/api/knowledge", (_request, response) => {
  try {
    response.json(knowledge());
  } catch (error) {
    response.status(500).json({ error: error instanceof Error ? error.message : String(error) });
  }
});

app.post("/api/refresh", (_request, response) => {
  clearCache();
  response.json({ ok: true });
});

app.listen(PORT, "127.0.0.1", () => {
  startClipWorkers();
  console.log(`Platform API on http://127.0.0.1:${PORT}`);
});
