import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import type { ClipEdit } from "../shared/clips.js";

// The FFmpeg that ships inside the app is the LGPL build, which lacks the GPL
// filters (boxblur, for one) a full build on a developer's PATH has. Every
// render runs here through that binary, so a filter the app cannot run fails
// the tests instead of every clip on the creator's PC. Skipped until
// tools/prepare-clips.ps1 has put it in place.
const bundled = resolve(import.meta.dirname, "../../devloop/app/src-tauri/resources/clips-runtime/ffmpeg");
const ffmpegBin = join(bundled, process.platform === "win32" ? "ffmpeg.exe" : "ffmpeg");
const ffprobeBin = join(bundled, process.platform === "win32" ? "ffprobe.exe" : "ffprobe");

describe.skipIf(!existsSync(ffmpegBin))("clips with the bundled LGPL FFmpeg", () => {
  let dir = "";
  let media: typeof import("../server/clip-media.js");
  const saved = { ffmpeg: process.env.FFMPEG_BIN, ffprobe: process.env.FFPROBE_BIN };

  beforeAll(async () => {
    process.env.FFMPEG_BIN = ffmpegBin;
    process.env.FFPROBE_BIN = ffprobeBin;
    media = await import("../server/clip-media.js");
    dir = mkdtempSync(join(tmpdir(), "clips-ffmpeg-"));
    for (const [name, size] of [["landscape", "640x360"], ["portrait", "360x640"]]) {
      execFileSync(ffmpegBin, ["-hide_banner", "-loglevel", "error", "-y",
        "-f", "lavfi", "-i", `testsrc2=s=${size}:d=4:r=30`, "-f", "lavfi", "-i", "sine=frequency=440:d=4",
        "-c:v", "mpeg4", "-c:a", "aac", "-shortest", join(dir, `${name}.mp4`)]);
    }
  });

  afterAll(() => {
    process.env.FFMPEG_BIN = saved.ffmpeg;
    process.env.FFPROBE_BIN = saved.ffprobe;
    if (dir) rmSync(dir, { recursive: true, force: true });
  });

  const edits: [string, Partial<ClipEdit>][] = [
    ["fit 9:16", { framing: "fit" }],
    ["zoom 9:16", { framing: "zoom" }],
    ["full 9:16", { framing: "full" }],
    ["fit 16:9", { framing: "fit", aspect: "16:9" }],
    ["fit 1:1", { framing: "fit", aspect: "1:1" }],
  ];

  for (const source of ["landscape", "portrait"]) {
    for (const [name, edit] of edits) {
      it(`renders a ${source} take, ${name}`, async () => {
        const out = join(dir, `${source}-${name.replace(/\W+/g, "-")}`);
        await media.renderClip(join(dir, `${source}.mp4`), out, {
          start: 0.5, end: 3.5, impact: 1.5, hook: "Ninguém esperava isso", caption: "", template: "surprise", ...edit,
        });
        const info = await media.inspectVideo(join(out, "clip.mp4"));
        expect(info.duration).toBeGreaterThan(2.8);
        expect(info.hasAudio).toBe(true);
      }, 60_000);
    }
  }

  it("critiques a take from its frames", async () => {
    const critique = await media.critiqueTake(join(dir, "portrait.mp4"), { id: "x", title: "x", hook: "x", seconds: 4 },
      [{ at: 1, label: "x | gancho" }], { codex: false });
    expect(critique.score).toBeGreaterThanOrEqual(1);
  }, 60_000);
});
