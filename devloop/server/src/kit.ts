// The game-side kits PilotBlox installs into a creator's game (F3.2). They are
// the creator's code once installed, so unlike skills they are not secret.
// Installing writes each file through the app's bridge into the open game and
// commits them as one change the creator can undo.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import type { ToolBridge } from "./bridge.js";

const KIT = resolve(import.meta.dirname, "../kit/telemetry");

/** Where the files go in a Rojo project (`src/server` maps to ServerScriptService). */
export const TELEMETRY_FOLDER = "src/server/PilotBlox";
const FILES = ["Core.luau", "Telemetry.luau", "Start.server.luau"];

/** The telemetry kit's files, with the server's ingest address filled in. */
export function telemetryKit(ingestUrl: string): { path: string; content: string }[] {
  if (!/^https?:\/\/[^\s"]+\/ingest$/.test(ingestUrl)) throw new Error("bad ingest url");
  return FILES.map((name) => ({
    path: `${TELEMETRY_FOLDER}/${name}`,
    content: readFileSync(resolve(KIT, name), "utf8").replaceAll("{{INGEST_URL}}", ingestUrl),
  }));
}

export type InstallResult = { ok: true; files: string[]; commit: string | null } | { ok: false; code: string; message: string };

/** Opens the game in the app, writes the kit file by file and commits it. */
export async function installTelemetry(bridge: Pick<ToolBridge, "call">, projectId: string, ingestUrl: string): Promise<InstallResult> {
  const tag = `kit-${Date.now()}`;
  const opened = await bridge.call("select_project", { projectId }, 30_000, `${tag}-open`);
  if (!opened.ok) return { ok: false, code: opened.error.code, message: opened.error.message };
  const files = telemetryKit(ingestUrl);
  for (const [i, file] of files.entries()) {
    const written = await bridge.call("write_file", file, 30_000, `${tag}-w${i}`);
    if (!written.ok) return { ok: false, code: written.error.code, message: written.error.message };
  }
  const committed = await bridge.call("git_commit", { message: "PilotBlox: add telemetry (src/server/PilotBlox)" }, 60_000, `${tag}-commit`);
  const commit = committed.ok ? ((committed.output as { commit?: { short_id?: string } | null }).commit?.short_id ?? null) : null;
  return { ok: true, files: files.map((f) => f.path), commit };
}
