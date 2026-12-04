import { randomBytes, timingSafeEqual } from "node:crypto";
import { createReadStream, createWriteStream } from "node:fs";
import { mkdir, rename, rm, stat, unlink } from "node:fs/promises";
import { basename, dirname, extname, isAbsolute, relative, resolve, sep } from "node:path";
import type { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";
import { Transform } from "node:stream";
import express, { type Request, type Response } from "express";
import { autoClipPrompt, generating, MAX_AUTO_CLIPS, PASS_SCORE, type CaptureStatus, type Clip, type ClipEdit, type Recording, type SceneReport, type StudioMarker, type StudioSegment, type TikTokPost } from "../shared/clips.js";
import { connectObs, ObsRequestError, type ObsConnection } from "./clip-capture.js";
import { abortable, critiqueTake, inspectVideo, joinSegments, sceneClips, segmentAround, selectClips, validateEdit, type PlacedTake } from "./clip-media.js";
import { produceClip } from "./clip-pro.js";
import { clipDirectory, clipFile, newId, recordingPath, recordings, saveRecordings, tokenPath } from "./clip-store.js";
import { readSlots } from "./repo.js";
import * as tiktok from "./tiktok.js";

const router = express.Router();
const desktopKey = process.env.PILOTBLOX_CLIPS_KEY;
// PILOTBLOX_CLIPS_PORT: a second worker for development, beside the app's own on 4311.
const desktopHost = `127.0.0.1:${Number(process.env.PILOTBLOX_CLIPS_PORT) || 4311}`;
const maxUpload = 2 * 1024 ** 3;
const calendar = new Intl.DateTimeFormat("en-CA", { timeZone: "America/Sao_Paulo", dateStyle: "short" });
const errorMessage = (error: unknown) => error instanceof Error ? error.message : String(error);
const origins = new Set(["http://127.0.0.1:5310", "http://localhost:5310", "http://127.0.0.1:4310"]);

router.use(["/clips", "/tiktok"], (request, response, next) => {
  if (desktopKey) {
    const origin = request.get("origin");
    const appOrigin = ["http://tauri.localhost", "https://tauri.localhost", "tauri://localhost", "http://localhost:1420"].includes(origin ?? "");
    response.set("Cache-Control", "no-store");
    response.set("Referrer-Policy", "no-referrer");
    if (origin && appOrigin) {
      response.set("Access-Control-Allow-Origin", origin);
      response.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
      response.set("Access-Control-Allow-Headers", "Content-Type, X-Autogaming, X-PilotBlox-Clips, Range");
      response.set("Access-Control-Allow-Private-Network", "true");
      response.vary("Origin");
    }
    if (request.get("host") === desktopHost) {
      if (request.method === "OPTIONS" && appOrigin) { response.sendStatus(204); return; }
      const oauthReturn = request.method === "GET" && request.originalUrl.split("?")[0] === "/api/tiktok/callback";
      const media = request.method === "GET" && /^\/api\/clips\/[a-f0-9-]+\/(?:source|cuts\/[a-f0-9-]+\/video)$/.test(request.originalUrl.split("?")[0]);
      const header = request.get("x-pilotblox-clips");
      const provided = header ?? (media && typeof request.query.access === "string" ? request.query.access : "");
      const validKey = Buffer.byteLength(provided) === Buffer.byteLength(desktopKey)
        && timingSafeEqual(Buffer.from(provided), Buffer.from(desktopKey));
      if (oauthReturn || (validKey && (appOrigin || !origin))) { next(); return; }
    }
    response.status(403).json({ error: "Abra os clipes pela janela do PilotBlox." });
    return;
  }
  if (!/^(localhost|127\.0\.0\.1):(4310|5310)$/.test(request.get("host") ?? "")
    || (request.method !== "GET" && (!origins.has(request.get("origin") ?? "") || request.get("x-autogaming") !== "clips"))) {
    response.status(403).json({ error: "Use o painel local para acessar os clipes." });
    return;
  }
  response.set("Cache-Control", "no-store");
  next();
});

function route(handler: (request: Request, response: Response) => void | Promise<void>) {
  return (request: Request, response: Response) => {
    Promise.resolve().then(() => handler(request, response)).catch((error: unknown) => {
      if (response.headersSent) { response.end(); return; }
      response.status(400).json({ error: errorMessage(error) });
    });
  };
}

function findRecording(id: string) {
  const recording = recordings.find((item) => item.id === id);
  if (!recording) throw new Error("Gravação não encontrada.");
  return recording;
}

function findClip(request: Request) {
  const recording = findRecording(request.params.id);
  const clip = recording.clips.find((item) => item.id === request.params.clip);
  if (!clip) throw new Error("Clipe não encontrado.");
  return { recording, clip };
}

function queueClip(edit: ClipEdit): Clip {
  return { id: newId(), edit, state: "queued" };
}

router.get("/clips", (_request, response) => {
  response.json({ recordings, configured: tiktok.configured(), connected: !!tiktok.storedToken(tokenPath) });
});

function readPrompt(value: unknown) {
  if (value === undefined) return undefined;
  if (typeof value !== "string" || value.length > 1800) throw new Error("Use até 1800 caracteres no prompt.");
  return value.trim() || undefined;
}

async function importRecording(source: Readable | (() => Readable), game: string, gameName: string | undefined, name: string, prompt?: string) {
  const recording: Recording = {
    id: newId(), game, gameName, name: name.slice(0, 180), prompt,
    duration: 0, state: "queued", markers: [], clips: [],
  };
  const path = recordingPath(recording);
  await mkdir(dirname(path), { recursive: true });
  try {
    let bytes = 0;
    const limit = new Transform({
      transform(chunk, _encoding, done) {
        bytes += chunk.length;
        if (bytes > maxUpload) done(new Error("O arquivo ultrapassa 2 GiB."));
        else done(null, chunk);
      },
    });
    await pipeline(typeof source === "function" ? source() : source, limit, createWriteStream(path, { flags: "wx" }));
    recording.duration = (await inspectVideo(path)).duration;
    recordings.unshift(recording);
    saveRecordings();
  } catch (error) {
    const index = recordings.indexOf(recording);
    if (index !== -1) recordings.splice(index, 1);
    await rm(dirname(path), { recursive: true, force: true });
    throw error;
  }
  return recording;
}

router.post("/clips", route(async (request, response) => {
  const game = desktopKey ? undefined : readSlots().find((slot) => slot.slot === request.query.game && slot.game);
  const customName = request.query.game === "custom" && typeof request.query.gameName === "string"
    ? request.query.gameName.trim() : "";
  const size = Number(request.get("content-length"));
  if ((!game && (!customName || customName.length > 100)) || request.get("content-type") !== "application/octet-stream"
    || (Number.isFinite(size) && (size <= 0 || size > maxUpload))) {
    throw new Error("Selecione um jogo e um arquivo de até 2 GiB.");
  }
  response.status(201).json(await importRecording(request, game?.slot ?? "custom", customName || undefined,
    String(request.query.name ?? "Gameplay"), readPrompt(typeof request.query.editBrief === "string"
      ? Buffer.from(request.query.editBrief, "base64").toString("utf8") : undefined)));
}));

type Capture = { game: string; prompt?: string; password: string; connection: ObsConnection; startedAt: number; path?: string };
let capture: Capture | undefined;
let captureState: CaptureStatus["state"] = "idle";

function captureStatus(): CaptureStatus {
  return { configured: Boolean(desktopKey), state: captureState, game: capture?.game, startedAt: capture?.startedAt };
}

router.get("/clips/capture", (_request, response) => response.json(captureStatus()));

router.post("/clips/capture/start", route(async (request, response) => {
  if (!desktopKey) throw new Error("Abra a área de gravação no PilotBlox.");
  if (captureState !== "idle") throw new Error("Já existe uma gravação do PilotBlox em andamento.");
  const game = typeof request.body?.game === "string" ? request.body.game.trim() : "";
  if (!game || game.length > 100) throw new Error("Informe o nome do jogo.");
  const prompt = readPrompt(request.body?.prompt);
  const password = request.body?.password || process.env.OBS_WEBSOCKET_PASSWORD || "";
  if (typeof password !== "string" || password.length > 256) throw new Error("A senha do OBS é inválida.");
  captureState = "starting";
  let connection: ObsConnection | undefined;
  try {
    connection = await connectObs(password);
    await connection.request("StartRecord");
    capture = { game, prompt, password, connection, startedAt: Date.now() };
    captureState = "recording";
    response.status(201).json(captureStatus());
  } catch (error) {
    connection?.close();
    captureState = "idle";
    throw error;
  }
}));

router.post("/clips/capture/stop", route(async (request, response) => {
  if (!desktopKey || !capture || (captureState !== "recording" && captureState !== "saved")) {
    throw new Error("Nenhuma gravação do PilotBlox está em andamento.");
  }
  const session = capture;
  const password = request.body?.password;
  if (password !== undefined && (typeof password !== "string" || password.length > 256)) throw new Error("A senha do OBS é inválida.");
  captureState = "stopping";
  try {
    if (!session.path) {
      if (!session.connection.connected) {
        session.connection = await connectObs(password || session.password);
        session.password = password || session.password;
      }
      const result = await session.connection.request("StopRecord");
      session.connection.close();
      const path = result.outputPath;
      if (typeof path !== "string" || !isAbsolute(path) || path.startsWith("\\\\") || ![".mkv", ".mp4", ".mov", ".webm"].includes(extname(path).toLowerCase())) {
        capture = undefined;
        throw new Error("O OBS não informou um arquivo de vídeo local. Importe a gravação pela aba de arquivo.");
      }
      session.path = path;
    }
    const recordedPath = session.path;
    const file = await stat(recordedPath);
    if (!file.isFile() || file.size > maxUpload) {
      capture = undefined;
      throw new Error("Grave uma sessão de até 2 GiB. O arquivo original continua na pasta do OBS.");
    }
    const recording = await importRecording(() => createReadStream(recordedPath), "custom", session.game, basename(recordedPath), session.prompt);
    capture = undefined;
    captureState = "idle";
    response.status(201).json(recording);
  } catch (error) {
    if (error instanceof ObsRequestError && error.code === 501) {
      session.connection.close();
      capture = undefined;
      captureState = "idle";
      throw new Error("O OBS já encerrou a gravação. Importe o arquivo salvo para gerar os clipes.");
    }
    captureState = !capture ? "idle" : session.path ? "saved" : "recording";
    throw error;
  }
}));

router.post("/clips/capture/reset", route((_request, response) => {
  if (!desktopKey || captureState !== "saved") throw new Error("A gravação precisa estar encerrada.");
  capture = undefined;
  captureState = "idle";
  response.json(captureStatus());
}));

/** Roblox Studio keeps its captures here; only these files may be imported by path. */
function studioCaptureRoot() {
  const local = process.env.LOCALAPPDATA;
  return local ? resolve(local, "Roblox", "tmp-capture-storage") : undefined;
}

/** A take's scene, as the Studio session sends it (the driver's own words, from the creator's computer). */
export function readScene(value: unknown) {
  const scene = (value ?? {}) as Record<string, unknown>;
  const text = (field: unknown, max: number) => typeof field === "string" ? field.replace(/\s+/gu, " ").trim().slice(0, max) : "";
  const id = text(scene.id, 40);
  if (!/^[\w-]+$/.test(id)) throw new Error("Cena inválida.");
  const seconds = Number(scene.seconds);
  const subject = text(scene.subject, 120);
  const promise = text(scene.promise, 160);
  return {
    id, title: text(scene.title, 80), hook: text(scene.hook, 64), seconds: Number.isFinite(seconds) ? Math.min(24, Math.max(6, seconds)) : 18,
    ...(subject ? { subject } : {}), ...(promise ? { promise } : {}),
  };
}

/** Points [a, b, c] or boxes [a, b, c, d] of finite numbers, at most `max` of them. */
function readTuples<T extends number[]>(value: unknown, size: number, max: number): T[] | undefined {
  if (!Array.isArray(value)) return undefined;
  const list = value.filter((item) => Array.isArray(item) && item.length === size && item.every((n) => typeof n === "number" && Number.isFinite(n))).slice(0, max) as T[];
  return list.length ? list : undefined;
}

/** What the session says about each scene it tried (shown on the recording, with the scene buttons). */
export function readReports(value: unknown): SceneReport[] | undefined {
  if (!Array.isArray(value)) return undefined;
  const text = (field: unknown, max: number) => typeof field === "string" ? field.replace(/s+/gu, " ").trim().slice(0, max) : "";
  const reports = value.slice(0, 40).flatMap((item): SceneReport[] => {
    const report = (item ?? {}) as Record<string, unknown>;
    const id = text(report.id, 40);
    const state = report.state as SceneReport["state"];
    if (!/^[w-]+$/.test(id) || !["approved", "fixed", "failed"].includes(state)) return [];
    const count = (field: unknown) => Number.isInteger(field) && (field as number) >= 0 && (field as number) <= 99 ? field as number : 0;
    const score = Number(report.score);
    return [{
      id, title: text(report.title, 80) || id, state, takes: count(report.takes), fixes: count(report.fixes),
      ...(Number.isFinite(score) && score >= 1 && score <= 5 ? { score } : {}), reason: text(report.reason, 300),
    }];
  });
  return reports.length ? reports : undefined;
}

export function readStudioImport(body: unknown, captureRoot = studioCaptureRoot()) {
  const value = (body ?? {}) as Record<string, unknown>;
  const gameName = typeof value.gameName === "string" ? value.gameName.trim() : "";
  if (!gameName || gameName.length > 100) throw new Error("Informe o nome do jogo.");
  const count = Number(value.count);
  if (!Number.isInteger(count) || count < 1 || count > MAX_AUTO_CLIPS) throw new Error(`Peça de 1 a ${MAX_AUTO_CLIPS} clipes.`);
  if (!captureRoot) throw new Error("A pasta de gravações do Roblox Studio não foi encontrada.");
  const segments = Array.isArray(value.segments) ? value.segments as StudioSegment[] : [];
  if (!segments.length || segments.length > 40) throw new Error("Nenhuma gravação do Studio foi recebida.");
  for (const segment of segments) {
    const path = typeof segment?.path === "string" ? resolve(segment.path) : "";
    // <root>/<kind>/<capture id>/<file>.mp4: the capture folder is removed after the import.
    const parts = relative(captureRoot, path).split(/[\\/]/);
    const inside = path.toLowerCase().startsWith(`${captureRoot.toLowerCase()}${sep}`) && parts.length === 3 && !parts.includes("..");
    if (!inside || extname(path).toLowerCase() !== ".mp4" || !Number.isFinite(segment.startedMs)) {
      throw new Error("Só é possível importar gravações feitas pelo Roblox Studio.");
    }
    segment.path = path;
    const scene = (segment as { scene?: unknown }).scene;
    if (scene !== undefined) segment.scene = readScene(scene);
    if (segment.take !== undefined && !(Number.isInteger(segment.take) && segment.take >= 1 && segment.take <= 9)) delete segment.take;
    if (segment.score !== undefined && segment.score !== null && !(Number.isFinite(segment.score) && segment.score >= 1 && segment.score <= 5)) delete segment.score;
    if (segment.score === null) delete segment.score;
    segment.notes = typeof segment.notes === "string" ? segment.notes.slice(0, 300) : undefined;
    if (!["fit", "zoom", "full"].includes(segment.framing as string)) delete segment.framing;
    segment.hook = typeof segment.hook === "string" && segment.hook.trim() ? segment.hook.replace(/s+/gu, " ").trim().slice(0, 64) : undefined;
    segment.track = readTuples<[number, number, number]>(segment.track, 3, 600);
    segment.gameUi = readTuples<[number, number, number, number]>(segment.gameUi, 4, 60);
  }
  const markers = (Array.isArray(value.markers) ? value.markers as StudioMarker[] : [])
    .filter((marker) => Number.isFinite(marker?.ms) && typeof marker.label === "string")
    .slice(0, 200)
    .map((marker) => ({ ms: marker.ms, label: marker.label.replace(/\s+/gu, " ").trim().slice(0, 160) }));
  const description = typeof value.description === "string" ? value.description.slice(0, 1200) : "";
  const projectPath = typeof value.path === "string" && isAbsolute(value.path) && value.path.length < 600 ? value.path : undefined;
  const replace = (value.replace ?? undefined) as { recording?: unknown; clip?: unknown } | undefined;
  const target = replace && typeof replace.recording === "string" && /^[a-f0-9-]{36}$/.test(replace.recording)
    ? { recording: replace.recording, ...(typeof replace.clip === "string" && /^[a-f0-9-]{36}$/.test(replace.clip) ? { clip: replace.clip } : {}) }
    : undefined;
  return { gameName, count, segments, markers, description, prompt: readPrompt(value.prompt), projectPath, scenes: readReports(value.scenes), replace: target };
}

/** Places each marker on the joined video: the capture it fell in, plus that capture's offset. */
export function placeMarkers(segments: { startedMs: number; duration: number }[], markers: StudioMarker[]) {
  const times: number[] = [];
  const labels: string[] = [];
  let offset = 0;
  const breaks: number[] = [];
  for (const [index, segment] of segments.entries()) {
    if (index > 0) breaks.push(Number(offset.toFixed(2)));
    for (const marker of markers) {
      const at = (marker.ms - segment.startedMs) / 1000;
      if (at >= 0 && at < segment.duration) {
        times.push(Number((offset + at).toFixed(2)));
        labels.push(marker.label);
      }
    }
    offset += segment.duration;
  }
  const order = times.map((_, index) => index).sort((a, b) => times[a] - times[b]);
  return { markers: order.map((index) => times[index]), labels: order.map((index) => labels[index]), breaks, duration: offset };
}

/** Directed takes as placed on a recording that starts `base` seconds before them: one clip each, cut by its own markers. */
function takeClips(input: ReturnType<typeof readStudioImport>, timed: { path: string; startedMs: number; duration: number }[], placed: ReturnType<typeof placeMarkers>, base: number) {
  const takes: (PlacedTake & { segment: StudioSegment })[] = [];
  let offset = base;
  for (const segment of timed) {
    const source = input.segments.find((item) => item.path === segment.path);
    if (source?.scene) {
      const at = (ms: number) => offset + (ms - segment.startedMs) / 1000;
      takes.push({
        start: offset, end: offset + segment.duration, scene: source.scene, score: source.score, framing: source.framing, segment: source,
        markers: placed.markers.map((time, index) => ({ at: base + time, label: placed.labels[index] })),
        ...(source.hook ? { hook: source.hook } : {}),
        ...(source.track ? { track: source.track.map(([ms, x, y]) => [at(ms), x, y] as [number, number, number]).filter(([time]) => time >= offset && time <= offset + segment.duration) } : {}),
        ...(source.gameUi ? { gameUi: source.gameUi } : {}),
      });
    }
    offset += segment.duration;
  }
  const clips: Clip[] = [];
  for (const [index, edit] of sceneClips(takes, input.gameName).entries()) {
    const take = takes.find((item) => edit.start >= item.start && edit.end <= item.end) ?? takes[index];
    clips.push({
      ...queueClip(edit), scene: take.scene.title || take.scene.id, sceneId: take.scene.id,
      ...(take.score === undefined ? {} : { score: take.score }), ...(take.segment.notes ? { critique: take.segment.notes } : {}),
    });
  }
  return clips;
}

/** A session's reports merged into what the recording already had (a retake updates its scene's line). */
export function mergeReports(old: SceneReport[] | undefined, fresh: SceneReport[] | undefined) {
  if (!fresh) return old;
  const merged = [...(old ?? [])];
  for (const report of fresh) {
    const at = merged.findIndex((item) => item.id === report.id);
    if (at >= 0) merged[at] = { ...report, takes: merged[at].takes + report.takes, fixes: merged[at].fixes + report.fixes };
    else merged.push(report);
  }
  return merged;
}

/**
 * The automatic Studio session hands over its captures: joined into one
 * recording, queued for clips. With `replace` (a retake of one scene from the
 * recording's card) the captures are appended to that recording instead, and
 * the new clip replaces the old one if it ends up better.
 */
router.post("/clips/studio", route(async (request, response) => {
  if (!desktopKey) throw new Error("A geração automática só funciona dentro do PilotBlox.");
  const input = readStudioImport(request.body);
  const timed: { path: string; startedMs: number; duration: number }[] = [];
  for (const segment of input.segments) {
    try {
      timed.push({ ...segment, duration: (await inspectVideo(segment.path)).duration });
    } catch {
      // A capture that ended at once (Studio stopped) is skipped.
    }
  }
  if (!timed.length) throw new Error("As gravações do Studio estão vazias.");
  const placed = placeMarkers(timed, input.markers);
  const existing = input.replace ? recordings.find((item) => item.id === input.replace!.recording && item.origin === "studio") : undefined;
  if (existing) {
    if (generating(existing) || mediaJob?.recording === existing.id) throw new Error("Espere os clipes desta gravação ficarem prontos e tente de novo.");
    const path = recordingPath(existing);
    const joined = `${path}.next.mp4`;
    const base = existing.duration;
    try {
      await joinSegments([path, ...timed.map((segment) => segment.path)], joined);
      await rename(joined, path);
    } catch (error) {
      await rm(joined, { force: true });
      throw error;
    }
    existing.duration = (await inspectVideo(path)).duration;
    existing.breaks = [...(existing.breaks ?? []), Number(base.toFixed(2)), ...placed.breaks.map((point) => Number((base + point).toFixed(2)))];
    existing.labels = [...(existing.labels ?? existing.markers.map(() => "")), ...placed.labels];
    existing.markers = [...existing.markers, ...placed.markers.map((time) => Number((base + time).toFixed(2)))];
    existing.scenes = mergeReports(existing.scenes, input.scenes);
    const old = existing.clips.find((clip) => clip.id === input.replace!.clip);
    const fresh = takeClips(input, timed, placed, base).map((clip) => old ? { ...clip, replaces: old.id } : clip);
    existing.clips.push(...fresh);
    existing.note = fresh.length ? undefined : "A cena gravada de novo não passou na barra; o motivo está na lista de cenas.";
    saveRecordings();
    for (const segment of input.segments) await rm(dirname(segment.path), { recursive: true, force: true }).catch(() => {});
    response.status(201).json(existing);
    return;
  }
  const moments = placed.labels.map((label) => label.split("|")[0].trim());
  const recording: Recording = {
    id: newId(), game: "custom", gameName: input.gameName, name: `Sessão automática ${new Date().toLocaleString("pt-BR", { timeZone: "America/Sao_Paulo" })}`,
    prompt: input.prompt ?? autoClipPrompt(input.gameName, input.count, input.description, moments), promptAuto: !input.prompt,
    duration: 0, state: "queued", markers: placed.markers, labels: placed.labels, breaks: placed.breaks,
    count: input.count, origin: "studio", clips: [],
    ...(input.projectPath ? { projectPath: input.projectPath } : {}), ...(input.scenes ? { scenes: input.scenes } : {}),
  };
  // Directed takes: one clip per take, cut by its own markers (no AI needed to find the moment).
  const clips = takeClips(input, timed, placed, 0);
  if (clips.length || input.scenes) {
    recording.clips.push(...clips);
    recording.state = "idle";
    recording.note = clips.length
      ? "Clipes cortados pelas cenas do roteiro, com a nota da crítica de cada tomada."
      : "Nenhuma cena passou na barra de qualidade; veja o motivo de cada uma na lista de cenas.";
  }
  const path = recordingPath(recording);
  await mkdir(dirname(path), { recursive: true });
  try {
    await joinSegments(timed.map((segment) => segment.path), path);
    recording.duration = (await inspectVideo(path)).duration;
  } catch (error) {
    await rm(dirname(path), { recursive: true, force: true });
    throw error;
  }
  recordings.unshift(recording);
  saveRecordings();
  // Studio's own copies are no longer needed (each capture folder holds only its video and timing files).
  for (const segment of input.segments) await rm(dirname(segment.path), { recursive: true, force: true }).catch(() => {});
  response.status(201).json(recording);
}));

/** The Studio session asks, after each take, whether it is good enough to become a clip. */
router.post("/clips/critique", route(async (request, response) => {
  if (!desktopKey) throw new Error("A crítica de tomadas só funciona dentro do PilotBlox.");
  const body = (request.body ?? {}) as Record<string, unknown>;
  const [segment] = readStudioImport({ gameName: "take", count: 1, segments: [{ path: body.path, startedMs: body.startedMs }] }).segments;
  const scene = readScene(body.scene);
  const markers = (Array.isArray(body.markers) ? body.markers as StudioMarker[] : [])
    .filter((marker) => Number.isFinite(marker?.ms) && typeof marker.label === "string").slice(0, 40)
    .map((marker) => ({ at: (marker.ms - segment.startedMs) / 1000, label: marker.label.slice(0, 160) }));
  const raw = body.metrics as Record<string, unknown> | null | undefined;
  const number = (value: unknown) => typeof value === "number" && Number.isFinite(value) ? value : 0;
  const metrics = raw && typeof raw === "object"
    ? { samples: number(raw.samples), visible: number(raw.visible), centered: number(raw.centered), longestHidden: number(raw.longestHidden), stuck: number(raw.stuck) }
    : undefined;
  response.json(await critiqueTake(segment.path, scene, markers, { metrics }));
}));

router.get("/clips/:id/source", route((request, response) => {
  const recording = findRecording(request.params.id);
  return inspectSource(recording, response);
}));

async function inspectSource(recording: Recording, response: Response) {
  // Probe the container in case the uploaded filename has a misleading extension.
  const { format } = await inspectVideo(recordingPath(recording));
  const mime = format.includes("webm") ? "video/webm" : "video/mp4";
  response.type(mime).sendFile(recordingPath(recording));
}

router.post("/clips/:id/analyze", route((request, response) => {
  const recording = findRecording(request.params.id);
  if (["queued", "analyzing"].includes(recording.state)) throw new Error("Esta gravação já está na fila do Codex.");
  const { markers } = request.body ?? {};
  if (!Array.isArray(markers) || markers.length > 60
    || markers.some((value) => typeof value !== "number" || !Number.isFinite(value) || value < 0 || value >= recording.duration)) {
    throw new Error("Informe até 60 marcações dentro da gravação, em segundos.");
  }
  const prompt = request.body?.prompt === undefined ? recording.prompt : readPrompt(request.body.prompt);
  const next = [...new Set<number>(markers)].sort((a, b) => a - b);
  // The labels belong to the markers the session placed; edited markers lose them.
  if (next.join(" ") !== recording.markers.join(" ")) recording.labels = undefined;
  recording.markers = next;
  if (prompt !== recording.prompt) recording.promptAuto = undefined;
  recording.prompt = prompt;
  recording.note = undefined;
  recording.state = "queued";
  recording.error = undefined;
  saveRecordings();
  response.status(202).json(recording);
}));

router.post("/clips/:id/cuts", route((request, response) => {
  const recording = findRecording(request.params.id);
  const clip = queueClip(validateEdit(request.body, recording.duration));
  recording.clips.push(clip);
  saveRecordings();
  response.status(202).json(clip);
}));

router.get("/clips/:id/cuts/:clip/video", route((request, response) => {
  const { recording, clip } = findClip(request);
  if (clip.state !== "ready") throw new Error("O vídeo ainda não está pronto.");
  if (request.query.download === "1") response.attachment("autogaming-tiktok.mp4");
  response.type("video/mp4").sendFile(clipFile(recording, clip.id));
}));

const oauth = new Map<string, { verifier: string; expires: number }>();

function hasPendingPosts() {
  return posts().some(({ clip }) => ["scheduled", "sending", "processing", "uncertain"].includes(clip.post?.state ?? ""));
}

router.post("/tiktok/settings", route((request, response) => {
  if (!desktopKey) { response.sendStatus(404); return; }
  const { clientKey, clientSecret } = request.body ?? {};
  if (tiktok.saveCredentials(clientKey, clientSecret, hasPendingPosts())) oauth.clear();
  response.json({ configured: true, connected: !!tiktok.storedToken(tokenPath) });
}));

function prepareOAuth() {
  for (const [key, value] of oauth) if (value.expires < Date.now()) oauth.delete(key);
  const state = randomBytes(24).toString("hex");
  const verifier = randomBytes(48).toString("base64url");
  const url = tiktok.authorizationUrl(state, verifier);
  oauth.set(state, { verifier, expires: Date.now() + 10 * 60_000 });
  return { state, url };
}

router.post("/tiktok/authorize", route((_request, response) => {
  if (!desktopKey) throw new Error("Use o botão Conectar TikTok.");
  response.json({ url: prepareOAuth().url });
}));

router.get("/tiktok/connect", route((_request, response) => {
  if (desktopKey) throw new Error("Inicie a conexão pelo PilotBlox.");
  const { state, url } = prepareOAuth();
  response.cookie("autogaming_tiktok_state", state, { httpOnly: true, sameSite: "lax", maxAge: 10 * 60_000, path: "/api/tiktok/callback" });
  response.redirect(url);
}));

router.get("/tiktok/callback", route(async (request, response) => {
  const state = String(request.query.state ?? "");
  const session = oauth.get(state);
  const cookie = request.headers.cookie?.split(/;\s*/).find((part) => part === `autogaming_tiktok_state=${state}`);
  if (!session || (!desktopKey && !cookie) || session.expires < Date.now()) throw new Error("Sessão do TikTok expirada. Inicie a conexão novamente.");
  oauth.delete(state);
  response.clearCookie("autogaming_tiktok_state", { path: "/api/tiktok/callback" });
  if (typeof request.query.code !== "string") throw new Error("O TikTok não autorizou a conexão.");
  await tiktok.connect(tokenPath, request.query.code, session.verifier);
  if (desktopKey) response.type("text").send("TikTok conectado. Volte para o PilotBlox.");
  else response.redirect("http://127.0.0.1:5310/#/clips");
}));

router.get("/tiktok/creator", route(async (_request, response) => {
  const token = await tiktok.access(tokenPath);
  response.json({ ...(await tiktok.creatorInfo(token)), account: token.open_id });
}));

router.post("/tiktok/disconnect", route(async (_request, response) => {
  if (hasPendingPosts()) {
    throw new Error("Cancele os agendamentos e aguarde os envios em andamento antes de desconectar.");
  }
  await unlink(tokenPath).catch((error: NodeJS.ErrnoException) => {
    if (error.code !== "ENOENT") throw error;
  });
  response.json({ ok: true });
}));

function posts() {
  return recordings.flatMap((recording) => recording.clips.filter((clip) => clip.post).map((clip) => ({ recording, clip })));
}

router.post("/clips/:id/cuts/:clip/post", route(async (request, response) => {
  const { clip } = findClip(request);
  const { consent, caption, privacy, comments, duet, stitch, ownBrand, branded, account, scheduledAt } = request.body ?? {};
  const due = scheduledAt === null ? Date.now() : scheduledAt;
  if (clip.state !== "ready" || consent !== true || typeof account !== "string"
    || typeof caption !== "string" || caption.length > 2200 || typeof privacy !== "string"
    || ![comments, duet, stitch, ownBrand, branded].every((value) => typeof value === "boolean")
    || typeof due !== "number" || !Number.isSafeInteger(due) || (scheduledAt !== null && due <= Date.now())) {
    throw new Error("Revise a legenda, a privacidade, o horário e confirme a autorização de envio.");
  }
  const token = await tiktok.access(tokenPath);
  if (token.open_id !== account) throw new Error("A conta conectada mudou. Reabra a prévia de postagem.");
  const post: TikTokPost = { due, account, caption, privacy, comments, duet, stitch, ownBrand, branded, state: "scheduled" };
  tiktok.validateCreator(await tiktok.creatorInfo(token), post, clip.edit.end - clip.edit.start);
  if (tiktok.storedToken(tokenPath)?.open_id !== account) throw new Error("A conta conectada mudou.");
  if (clip.post && clip.post.state !== "failed") throw new Error("Já existe uma postagem para este clipe.");
  const day = calendar.format(due);
  const used = posts().filter(({ clip }) => clip.post?.account === account && (
    (clip.post.sentAt && clip.post.state !== "failed" && calendar.format(clip.post.sentAt) === day)
    || (["scheduled", "sending"].includes(clip.post.state) && calendar.format(clip.post.due) === day)
  )).length;
  if (used >= 2) throw new Error("Já há dois envios reservados para esse dia (horário de São Paulo).");
  clip.post = post;
  saveRecordings();
  response.status(202).json(clip);
}));

/** Why a clip cannot be deleted now, or undefined when it can. */
export function clipDeleteBlocker(clip: Clip): string | undefined {
  if (clip.state === "rendering") return "Espere o clipe terminar de renderizar para excluir.";
  if (clip.post?.state === "scheduled") return "Cancele o agendamento antes de excluir o clipe.";
  if (["sending", "processing", "uncertain"].includes(clip.post?.state ?? "")) return "Espere o envio ao TikTok terminar antes de excluir o clipe.";
  return undefined;
}

/** Why a recording (its source and every clip) cannot be deleted now, or undefined when it can. */
export function recordingDeleteBlocker(recording: Recording): string | undefined {
  if (recording.state === "analyzing") return "Espere a análise terminar para excluir a gravação.";
  for (const clip of recording.clips) {
    const blocker = clipDeleteBlocker(clip);
    if (blocker) return blocker;
  }
  return undefined;
}

// The recording whose analysis or clip the media worker is on, and how to stop it.
let mediaJob: { recording: string; controller: AbortController } | undefined;

/** Stops the clips of a recording being chosen or rendered: the clips not ready are dropped, the ready ones stay. */
router.post("/clips/:id/stop", route(async (request, response) => {
  const recording = findRecording(request.params.id);
  if (!generating(recording)) throw new Error("Nada está sendo gerado nesta gravação.");
  if (mediaJob?.recording === recording.id) mediaJob.controller.abort();
  if (["queued", "analyzing"].includes(recording.state)) {
    recording.state = "idle";
    delete recording.error;
  }
  const dropped = recording.clips.filter((clip) => ["queued", "rendering"].includes(clip.state));
  recording.clips = recording.clips.filter((clip) => !dropped.includes(clip));
  recording.note = "Geração cancelada. Use Reanalisar para gerar os clipes de novo.";
  saveRecordings();
  for (const clip of dropped) await rm(clipDirectory(recording, clip.id), { recursive: true, force: true }).catch(() => {});
  response.json(recording);
}));

router.post("/clips/:id/cuts/:clip/delete", route(async (request, response) => {
  const { recording, clip } = findClip(request);
  const blocker = clipDeleteBlocker(clip);
  if (blocker) throw new Error(blocker);
  recording.clips.splice(recording.clips.indexOf(clip), 1);
  saveRecordings();
  await rm(clipDirectory(recording, clip.id), { recursive: true, force: true });
  response.json({ deleted: clip.id });
}));

router.post("/clips/:id/delete", route(async (request, response) => {
  const recording = findRecording(request.params.id);
  const blocker = recordingDeleteBlocker(recording);
  if (blocker) throw new Error(blocker);
  recordings.splice(recordings.indexOf(recording), 1);
  saveRecordings();
  await rm(dirname(recordingPath(recording)), { recursive: true, force: true });
  response.json({ deleted: recording.id });
}));

router.post("/clips/:id/cuts/:clip/cancel", route((request, response) => {
  const { clip } = findClip(request);
  if (clip.post?.state !== "scheduled") throw new Error("Somente clipes aguardando envio podem ser cancelados.");
  delete clip.post;
  saveRecordings();
  response.json(clip);
}));

function recover() {
  let changed = false;
  for (const recording of recordings) {
    if (recording.state === "analyzing") { recording.state = "queued"; changed = true; }
    for (const clip of recording.clips) {
      if (clip.state === "rendering") { clip.state = "queued"; changed = true; }
      if (clip.post?.state === "sending") {
        clip.post.state = "uncertain";
        clip.post.detail = "O servidor parou durante o envio. Confira o TikTok antes de reenviar.";
        changed = true;
      }
    }
  }
  if (changed) saveRecordings();
}

/** Why an automatic clip is below the bar (the take's critique and the edit's review must reach {@link PASS_SCORE}), or nothing. */
export function belowBar(clip: Pick<Clip, "score" | "edited">): string | undefined {
  const low = [
    clip.score !== undefined && clip.score < PASS_SCORE ? `gravação ${clip.score}/5` : "",
    !clip.edited ? "a edição não foi revisada" : clip.edited.score < PASS_SCORE ? `edição ${clip.edited.score}/5` : "",
  ].filter(Boolean);
  if (!low.length) return undefined;
  const why = clip.edited?.notes && clip.edited.score < PASS_SCORE ? `: ${clip.edited.notes}` : "";
  return `Abaixo da barra (${low.join(", ")})${why}`.slice(0, 300);
}

/** The score a clip is compared by: the lower of its take's and its edit's. */
function clipScore(clip: Clip) {
  return Math.min(clip.score ?? 5, clip.edited?.score ?? 0);
}

/**
 * A retake that finished rendering replaces the clip it was recorded for when it
 * scores better (and that clip is not being posted); otherwise the retake goes.
 */
export function settleRetake(recording: Recording, clip: Clip) {
  if (!clip.replaces) return;
  const old = recording.clips.find((item) => item.id === clip.replaces);
  delete clip.replaces;
  if (!old) return;
  const loser = clipScore(clip) > clipScore(old) && !clipDeleteBlocker(old) ? old : clip;
  recording.clips.splice(recording.clips.indexOf(loser), 1);
  void rm(clipDirectory(recording, loser.id), { recursive: true, force: true }).catch(() => {});
  recording.note = loser === old
    ? `A nova tomada de "${clip.scene ?? "cena"}" ficou melhor e substituiu o clipe anterior.`
    : `A nova tomada de "${clip.scene ?? "cena"}" não ficou melhor; o clipe anterior ficou.`;
}

async function mediaWork() {
  const rendering = recordings.flatMap((recording) => recording.clips.map((clip) => ({ recording, clip })))
    .find(({ clip }) => clip.state === "queued");
  if (rendering) {
    const { recording, clip } = rendering;
    clip.state = "rendering";
    saveRecordings();
    const controller = new AbortController();
    mediaJob = { recording: recording.id, controller };
    try {
      const take = segmentAround(clip.edit.impact, recording.duration, recording.breaks ?? []);
      const result = await abortable(controller.signal, () => produceClip(recordingPath(recording), clipDirectory(recording, clip.id), clip.edit, [take.start, take.end]));
      clip.edit = result.edit;
      if (result.review) {
        clip.edited = { score: result.review.score, notes: result.review.notes, renders: result.renders, ...(result.review.checks ? { checks: result.review.checks } : {}) };
      } else delete clip.edited;
      if (clip.edit.style === "pro" && result.made === "plain") clip.error = "A edição completa falhou; este clipe saiu com a edição simples.";
      else delete clip.error;
      const missing = recording.origin === "studio" ? belowBar(clip) : undefined;
      clip.state = missing ? "weak" : "ready";
      if (missing) clip.missing = missing;
      else delete clip.missing;
      settleRetake(recording, clip);
    } catch (error) {
      clip.state = "failed";
      clip.error = errorMessage(error);
    } finally {
      mediaJob = undefined;
    }
    // Cancelled: the stop route already dropped the clip.
    if (!controller.signal.aborted) saveRecordings();
    return;
  }
  const recording = recordings.find((item) => item.state === "queued");
  if (!recording) return;
  recording.state = "analyzing";
  delete recording.note;
  saveRecordings();
  const controller = new AbortController();
  mediaJob = { recording: recording.id, controller };
  try {
    const name = recording.gameName ?? readSlots().find((slot) => slot.slot === recording.game)?.game ?? recording.game;
    const { edits, note } = await abortable(controller.signal, () => selectClips(recordingPath(recording), recording.duration, recording.markers, name, recording.prompt, {
      count: recording.count, labels: recording.labels, breaks: recording.breaks, fallback: recording.origin === "studio",
    }));
    if (controller.signal.aborted) return;
    // Studio sessions: the avatar is centred, so a tighter frame fills the vertical video.
    recording.clips.push(...edits.map((edit) => queueClip(recording.origin === "studio" && !edit.framing ? { ...edit, framing: "zoom" } : edit)));
    recording.note = note;
    recording.state = "idle";
  } catch (error) {
    if (controller.signal.aborted) return; // cancelled: the stop route already saved the recording
    recording.state = "failed";
    recording.error = errorMessage(error);
  } finally {
    mediaJob = undefined;
  }
  saveRecordings();
}

async function publishWork() {
  const now = Date.now();
  const all = posts();
  const scheduled = all.filter(({ clip }) => clip.post?.state === "scheduled" && clip.post.due <= now)
    .sort((a, b) => a.clip.post!.due - b.clip.post!.due);
  for (const { recording, clip } of scheduled) {
    const post = clip.post!;
    if (post.state !== "scheduled") continue;
    if (calendar.format(post.due) !== calendar.format(now)) {
      post.state = "failed";
      post.detail = "O servidor perdeu a data de envio. Revise e agende novamente.";
      saveRecordings();
      continue;
    }
    post.state = "sending";
    saveRecordings();
    let initiating = false;
    try {
      const token = await tiktok.access(tokenPath);
      if (token.open_id !== post.account) throw new Error("Reconecte a conta aprovada para este clipe.");
      const used = all.filter(({ clip }) => clip.post?.account === post.account && clip.post.sentAt
        && clip.post.state !== "failed" && calendar.format(clip.post.sentAt) === calendar.format(Date.now())).length;
      if (used >= 2) throw new Error("Limite local de dois envios por dia atingido.");
      tiktok.validateCreator(await tiktok.creatorInfo(token), post, clip.edit.end - clip.edit.start);
      if (calendar.format(post.due) !== calendar.format(Date.now())) throw new Error("A data agendada terminou antes do envio. Agende novamente.");
      post.sentAt = Date.now();
      saveRecordings();
      initiating = true;
      await tiktok.upload(token, clipFile(recording, clip.id), post, clip.edit.impact - clip.edit.start, (id) => {
        post.publishId = id;
        saveRecordings();
      });
      post.state = "processing";
      post.detail = "O TikTok está processando o vídeo.";
    } catch (error) {
      post.state = initiating && !(error instanceof tiktok.TikTokError) ? "uncertain" : "failed";
      if (post.state === "failed" && !post.publishId) delete post.sentAt;
      post.detail = errorMessage(error);
    }
    saveRecordings();
  }

  const pending = all.filter(({ clip }) => clip.post?.publishId && ["processing", "uncertain"].includes(clip.post.state));
  // At most six status queries per minute for the connected account.
  const entry = pending.filter(({ clip }) => !clip.post!.checkedAt || now - clip.post!.checkedAt! >= 60_000)
    .sort((a, b) => (a.clip.post!.checkedAt ?? 0) - (b.clip.post!.checkedAt ?? 0))[0];
  if (!entry) return;
  const post = entry.clip.post!;
  post.checkedAt = now;
  try {
    const token = await tiktok.access(tokenPath);
    if (token.open_id !== post.account) throw new Error("Reconecte a conta original para consultar o status.");
    const status = await tiktok.postStatus(token, post.publishId!);
    if (status.status === "PUBLISH_COMPLETE") { post.state = "published"; post.detail = undefined; }
    else if (status.status === "FAILED") { post.state = "failed"; post.detail = status.fail_reason || "O TikTok recusou a publicação."; }
  } catch (error) {
    post.detail = errorMessage(error);
  }
  saveRecordings();
}

function startWorker(work: () => Promise<void>, interval: number) {
  let running = false;
  const tick = async () => {
    if (running) return;
    running = true;
    try { await work(); }
    catch (error) { console.error("Falha na fila de clipes:", error); }
    finally { running = false; }
  };
  setInterval(() => void tick(), interval).unref();
  void tick();
}

export function startClipWorkers() {
  recover();
  startWorker(mediaWork, 1_000);
  startWorker(publishWork, 15_000);
}

export const clipRoutes = router;
