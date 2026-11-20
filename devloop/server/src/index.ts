// DevLoop server entry point. Prompts, skills and our secrets live only on
// this side; secrets come from environment variables, never from files.
import { createServer } from "node:http";
import { attachBridge } from "./bridge.js";
import { health, resolvePort } from "./health.js";

const VERSION = "0.1.0";
const port = resolvePort(process.env.PORT);

const server = createServer((req, res) => {
  if (req.method === "GET" && req.url === "/health") {
    res.writeHead(200, { "content-type": "application/json" });
    res.end(JSON.stringify(health(VERSION)));
    return;
  }
  res.writeHead(404, { "content-type": "application/json" });
  res.end(JSON.stringify({ error: "not found" }));
});

attachBridge(server, (bridge) => {
  console.log("app connected to /bridge");
  void bridge;
});

server.listen(port, () => {
  console.log(`devloop-server listening on :${port}`);
});
