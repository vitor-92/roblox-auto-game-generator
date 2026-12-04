import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { randomUUID } from "node:crypto";
import { dirname, join, resolve } from "node:path";
import type { Recording } from "../shared/clips.js";
import { ROOT } from "./repo.js";

export const clipRoot = resolve(process.env.CLIPS_DATA_DIR || join(ROOT, "platform", ".clips"));
export const tokenPath = join(clipRoot, "tiktok.json");

export function saveJson(path: string, value: unknown) {
  mkdirSync(dirname(path), { recursive: true, mode: 0o700 });
  const temporary = `${path}.tmp`;
  writeFileSync(temporary, JSON.stringify(value, null, 2), { mode: 0o600 });
  renameSync(temporary, path);
}

const catalog = join(clipRoot, "recordings.json");
export const recordings: Recording[] = existsSync(catalog) ? JSON.parse(readFileSync(catalog, "utf8")) : [];
export const saveRecordings = () => saveJson(catalog, recordings);
export const recordingPath = (recording: Recording) => join(clipRoot, recording.id, "source");
export const clipDirectory = (recording: Recording, id: string) => join(clipRoot, recording.id, id);
export const clipFile = (recording: Recording, id: string) => join(clipDirectory(recording, id), "clip.mp4");
export const newId = () => randomUUID();
