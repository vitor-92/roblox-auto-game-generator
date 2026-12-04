import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { request as httpRequest } from "node:http";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import express from "express";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import type { Clip, Recording } from "../shared/clips.js";

const dataDir = mkdtempSync(join(tmpdir(), "clips-delete-"));
process.env.CLIPS_DATA_DIR = dataDir;
const store = await import("../server/clip-store.js");
const { clipRoutes, clipDeleteBlocker, recordingDeleteBlocker } = await import("../server/clip-routes.js");
const { abortable, inspectVideo } = await import("../server/clip-media.js");

const edit = { start: 0, end: 10, impact: 2, hook: "", caption: "", template: "surprise" as const };
const clip = (id: string, extra: Partial<Clip> = {}): Clip => ({ id, edit, state: "failed", ...extra });

function addRecording(id: string, clips: Clip[], state: Recording["state"] = "idle") {
  const recording: Recording = { id, game: "06-bait-buddy", name: id, duration: 30, state, markers: [], clips };
  mkdirSync(join(dataDir, id), { recursive: true });
  writeFileSync(join(dataDir, id, "source"), "video");
  for (const item of clips) {
    mkdirSync(join(dataDir, id, item.id), { recursive: true });
    writeFileSync(join(dataDir, id, item.id, "clip.mp4"), "clip");
  }
  store.recordings.unshift(recording);
  return recording;
}

let base = "";
let close = () => {};

beforeAll(async () => {
  const app = express();
  app.use(express.json());
  app.use("/api", clipRoutes);
  const server = app.listen(0, "127.0.0.1");
  await new Promise((resolve) => server.once("listening", resolve));
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}/api`;
  close = () => server.close();
});

afterAll(() => {
  close();
  rmSync(dataDir, { recursive: true, force: true });
});

// The panel's guard lets through only its own host and origin, so the request says it comes from there.
function post(path: string) {
  return new Promise<{ status: number; body: unknown }>((resolve, reject) => {
    const request = httpRequest(`${base}${path}`, {
      method: "POST",
      headers: { Host: "127.0.0.1:4310", Origin: "http://127.0.0.1:5310", "X-Autogaming": "clips", "Content-Type": "application/json" },
    }, (response) => {
      let text = "";
      response.on("data", (chunk) => { text += chunk; }).on("end", () => resolve({ status: response.statusCode ?? 0, body: JSON.parse(text) }));
    });
    request.on("error", reject);
    request.end("{}");
  });
}

describe("deleting clips", () => {
  it("blocks a clip that is rendering or has a TikTok post in flight", () => {
    expect(clipDeleteBlocker(clip("a"))).toBeUndefined();
    expect(clipDeleteBlocker(clip("a", { state: "ready" }))).toBeUndefined();
    expect(clipDeleteBlocker(clip("a", { state: "rendering" }))).toMatch(/renderizar/);
    const post = { due: 0, account: "x", caption: "", privacy: "SELF_ONLY", comments: false, duet: false, stitch: false, ownBrand: true, branded: false };
    expect(clipDeleteBlocker(clip("a", { state: "ready", post: { ...post, state: "scheduled" } }))).toMatch(/agendamento/);
    expect(clipDeleteBlocker(clip("a", { state: "ready", post: { ...post, state: "sending" } }))).toMatch(/envio/);
    expect(clipDeleteBlocker(clip("a", { state: "ready", post: { ...post, state: "published" } }))).toBeUndefined();
  });

  it("blocks a recording under analysis or with a clip that cannot go", () => {
    const recording = { id: "r", game: "g", name: "r", duration: 1, state: "idle", markers: [], clips: [clip("a")] } as Recording;
    expect(recordingDeleteBlocker(recording)).toBeUndefined();
    expect(recordingDeleteBlocker({ ...recording, state: "analyzing" })).toMatch(/análise/);
    expect(recordingDeleteBlocker({ ...recording, clips: [clip("a", { state: "rendering" })] })).toMatch(/renderizar/);
  });

  it("deletes one clip and its file, then the whole recording", async () => {
    const id = "11111111-1111-1111-1111-111111111111";
    const recording = addRecording(id, [clip("a1"), clip("a2")]);
    expect(await post(`/clips/${id}/cuts/a1/delete`)).toEqual({ status: 200, body: { deleted: "a1" } });
    expect(recording.clips.map((item) => item.id)).toEqual(["a2"]);
    expect(existsSync(join(dataDir, id, "a1"))).toBe(false);
    expect(existsSync(join(dataDir, id, "a2"))).toBe(true);
    expect(await post(`/clips/${id}/delete`)).toEqual({ status: 200, body: { deleted: id } });
    expect(store.recordings.some((item) => item.id === id)).toBe(false);
    expect(existsSync(join(dataDir, id))).toBe(false);
  });

  it("keeps a recording whose clip is still rendering", async () => {
    const busy = addRecording("22222222-2222-2222-2222-222222222222", [clip("b1", { state: "rendering" })]);
    expect(await post(`/clips/${busy.id}/delete`)).toMatchObject({ status: 400 });
    expect(store.recordings.includes(busy)).toBe(true);
    expect(existsSync(join(dataDir, busy.id, "source"))).toBe(true);
  });
});

describe("cancelling clip generation", () => {
  it("stops a recording's analysis and drops its unfinished clips, keeping the ready ones", async () => {
    const id = "33333333-3333-3333-3333-333333333333";
    const recording = addRecording(id, [clip("c1", { state: "ready" }), clip("c2", { state: "queued" }), clip("c3", { state: "rendering" })], "analyzing");
    const stopped = await post(`/clips/${id}/stop`);
    expect(stopped.status).toBe(200);
    expect(recording.state).toBe("idle");
    expect(recording.note).toMatch(/cancelada/);
    expect(recording.clips.map((item) => item.id)).toEqual(["c1"]);
    expect(existsSync(join(dataDir, id, "c1"))).toBe(true);
    expect(existsSync(join(dataDir, id, "c2"))).toBe(false);
    expect(existsSync(join(dataDir, id, "c3"))).toBe(false);
    // Nothing left to stop.
    expect(await post(`/clips/${id}/stop`)).toMatchObject({ status: 400 });
  });

  it("passes the cancel signal to the media processes it starts", async () => {
    const previous = process.env.FFPROBE_BIN;
    process.env.FFPROBE_BIN = process.execPath;
    try {
      // Without the signal the probe would fail on its output; with it, the process is killed first.
      await expect(abortable(AbortSignal.abort(), () => inspectVideo("clip.mp4"))).rejects.toMatchObject({ name: "AbortError" });
      await expect(inspectVideo("clip.mp4")).rejects.not.toMatchObject({ name: "AbortError" });
    } finally {
      process.env.FFPROBE_BIN = previous;
    }
  });
});
