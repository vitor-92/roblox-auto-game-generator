// Mirrors devloop/app/src-tauri/src/showcase.rs: one StudioMCP.exe per tool call.
// Dev tool: node tools/showcase-session.mjs <driver.luau> <segments> <clips key> [count]. Needs a Studio open with the game and a clips worker on 4311.
import { spawn } from "node:child_process";
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";
import { createInterface } from "node:readline";

const [driverPath, segmentsArg, clipsKey, countArg] = process.argv.slice(2);
const versions = join(process.env.LOCALAPPDATA, "Roblox", "Versions");
const mcp = readdirSync(versions).map((v) => join(versions, v, "StudioMCP.exe"))
  .filter((p) => { try { return statSync(p).isFile(); } catch { return false; } })
  .sort((a, b) => statSync(b).mtimeMs - statSync(a).mtimeMs)[0];

function call(name, args) {
  return new Promise((resolve, reject) => {
    const child = spawn(mcp, [], { stdio: ["pipe", "pipe", "ignore"], windowsHide: true });
    const lines = createInterface({ input: child.stdout });
    const timer = setTimeout(() => { child.kill(); reject(new Error(`timeout ${name}`)); }, 60_000);
    lines.on("line", (line) => {
      let message; try { message = JSON.parse(line); } catch { return; }
      if (message.id === 1) {
        child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }) + "\n");
        child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id: 2, method: "tools/call", params: { name, arguments: args } }) + "\n");
      } else if (message.id === 2) {
        clearTimeout(timer); child.kill();
        if (message.error || message.result?.isError) reject(new Error(JSON.stringify(message.error ?? message.result)));
        else resolve((message.result?.content ?? []).map((c) => c.text ?? "").join("\n"));
      }
    });
    child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id: 1, method: "initialize", params: { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "pilotblox-test", version: "0" } } }) + "\n");
  });
}

const loadCode = (driver) => `local chunk = function()\n${driver}\nend\nlocal ok, d = pcall(chunk)\nif not ok then return "error: " .. tostring(d) end\nif type(d) ~= "table" or type(d.step) ~= "function" then return "error: the showcase driver must return a table with step()" end\n_G.PilotBloxShowcase = d\nif type(d.start) == "function" then local ok2, e = pcall(d.start) if not ok2 then return "error: " .. tostring(e) end end\nreturn "ready"`;
const STEP = `local d = _G.PilotBloxShowcase\nif not d then return "" end\nlocal ok, r = pcall(d.step)\nif not ok then warn("[PilotBlox showcase] " .. tostring(r)) return "" end\nreturn if type(r) == "string" then r else ""`;
const STOP = `local d = _G.PilotBloxShowcase\n_G.PilotBloxShowcase = nil\nif d and type(d.stop) == "function" then pcall(d.stop) end\nreturn "stopped"`;
const markers = (out) => out.split(/\r?\n/).flatMap((line) => {
  const i = line.indexOf("AUTOGAMING_CLIP "); if (i < 0) return [];
  const [ms, ...rest] = line.slice(i + 16).split(" "); const n = Number(ms);
  return Number.isFinite(n) && /^\d+$/.test(ms) ? [{ ms: n, label: rest.join(" ").trim().slice(0, 80) || "moment" }] : [];
});
const keyActions = (a) => {
  const [kind, key, ms] = a.trim().split(":");
  if (!key || !/^[A-Za-z0-9]{1,24}$/.test(key)) return null;
  if (kind === "key") return [{ action: "keyPress", key_code: key }];
  if (kind === "hold" && /^\d+$/.test(ms)) return [{ action: "keyDown", key_code: key }, { action: "wait", wait_time_ms: Math.min(10000, Math.max(50, Number(ms))) }, { action: "keyUp", key_code: key }];
  return null;
};

const list = JSON.parse(await call("list_roblox_studios", {}));
const id = list.studios[0].id;
const at = (name, args = {}) => call(name, { studio_id: id, ...args });
const log = (...x) => console.log(new Date().toISOString().slice(11, 19), ...x);
if ((await at("get_studio_state")).includes("Mode: Play")) { await at("start_stop_play", { is_start: false }); }
await at("start_stop_play", { is_start: true });
for (let i = 0; i < 40 && !(await at("get_studio_state")).includes("Client"); i++) await new Promise((r) => setTimeout(r, 1500));
await new Promise((r) => setTimeout(r, 6000));
log("load", await at("execute_luau", { datamodel_type: "Client", code: loadCode(readFileSync(driverPath, "utf8")) }));
const captures = []; const seen = new Map();
for (let segment = 1; segment <= Number(segmentsArg); segment++) {
  await at("video_capture", { datamodel_type: "Client", is_start: true });
  const started = Date.now(); let steps = 0; const actions = [];
  while (Date.now() - started < 26_000) {
    const action = await at("execute_luau", { datamodel_type: "Client", code: STEP }).catch((e) => { log("step error", e.message); return ""; });
    steps++;
    const keys = keyActions(action);
    if (keys) { actions.push(action); await at("user_keyboard_input", { datamodel_type: "Client", actions: keys }).catch((e) => log("key error", e.message)); }
  }
  const stopped = JSON.parse(await at("video_capture", { datamodel_type: "Client", is_start: false }));
  const manifest = JSON.parse(readFileSync(stopped.artifacts.manifest, "utf8"));
  captures.push({ path: stopped.artifacts.video, startedMs: manifest.creation_timestamp_ms });
  log(`segment ${segment}: ${steps} steps, actions ${actions.join(",")}, ${manifest.video.duration_seconds}s, drops ${manifest.capture_health.observed_capture_drops}`);
  for (const m of markers(await at("get_console_output"))) seen.set(`${m.ms} ${m.label}`, m);
}
await at("execute_luau", { datamodel_type: "Client", code: STOP });
for (const m of markers(await at("get_console_output"))) seen.set(`${m.ms} ${m.label}`, m);
await at("start_stop_play", { is_start: false });
log("markers", [...seen.values()].map((m) => m.label).join(", "));
const body = { gameName: "Bait Buddy", description: "One of you is the BAIT. The other holds the ROD. Swim in front of a fish and grab it.", count: Number(countArg || 2), prompt: "", segments: captures, markers: [...seen.values()] };
const response = await fetch("http://127.0.0.1:4311/api/clips/studio", { method: "POST", headers: { "content-type": "application/json", "x-pilotblox-clips": clipsKey }, body: JSON.stringify(body) });
log("import", response.status, (await response.text()).slice(0, 600));
