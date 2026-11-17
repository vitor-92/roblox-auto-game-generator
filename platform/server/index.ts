// Local API for the platform web app. Binds to 127.0.0.1 only: it reads the
// repository and calls Open Cloud with the key from .env, which never
// leaves this process.

import express from "express";
import { clearCache, gameDetail, ideasOverview, knowledge, portfolio } from "./service.js";

const PORT = 4310;
const app = express();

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
  console.log(`Platform API on http://127.0.0.1:${PORT}`);
});
