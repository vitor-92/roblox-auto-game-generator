import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { autoClipPrompt } from "../shared/clips.js";
import { foreground, heuristicClips, heuristicCritique, metricProblems, sceneClips, type FrameStat } from "../server/clip-media.js";
import { placeMarkers, readScene, readStudioImport } from "../server/clip-routes.js";

const root = join("C:", "Users", "me", "AppData", "Local", "Roblox", "tmp-capture-storage");
const capture = (id: string) => join(root, "mcp", id, `wob-${id}.mp4`);

describe("automatic Studio clips", () => {
  it("writes a prompt from the game, its page and the marked moments", () => {
    const prompt = autoClipPrompt("Bait Buddy", 4, "One of you is the BAIT.\n\nThe other holds the ROD.", ["catch", "catch", "shark"]);
    expect(prompt).toContain("Crie 4 shorts verticais 9:16 de gameplay de Bait Buddy");
    expect(prompt).toContain("Sobre o jogo: One of you is the BAIT. The other holds the ROD.");
    expect(prompt).toContain("Momentos marcados pelo jogo para priorizar: catch, shark.");
    expect(prompt).toContain("#baitbuddy");
    expect(autoClipPrompt("X", 1)).toContain("Crie 1 short vertical");
  });

  it("places markers on the joined captures and records the breaks", () => {
    const placed = placeMarkers(
      [{ startedMs: 10_000, duration: 25 }, { startedMs: 40_000, duration: 20 }],
      [{ ms: 45_000, label: "win" }, { ms: 12_000, label: "catch | Peguei um tubarão!" }, { ms: 37_000, label: "lost between captures" }],
    );
    expect(placed).toEqual({ markers: [2, 30], labels: ["catch | Peguei um tubarão!", "win"], breaks: [25], duration: 45 });
  });

  it("cuts clips around markers without crossing a capture break or overlapping", () => {
    const edits = heuristicClips(45, [2, 30], "Bait Buddy", [26, 40], { count: 3, breaks: [25], labels: ["catch | Peguei um tubarão!", "win"] });
    expect(edits).toHaveLength(3);
    for (const edit of edits) {
      expect(edit.end - edit.start).toBeGreaterThanOrEqual(5);
      expect(edit.start < 25 && edit.end > 25).toBe(false);
      expect(edit.impact).toBeGreaterThanOrEqual(edit.start);
      expect(edit.impact).toBeLessThan(edit.end);
      expect(edit.aspect).toBe("9:16");
    }
    for (const [index, edit] of edits.entries()) {
      for (const other of edits.slice(index + 1)) expect(edit.start < other.end && edit.end > other.start).toBe(false);
    }
    expect(edits[0]).toMatchObject({ start: 0, hook: "Peguei um tubarão!" });
    expect(edits[0].caption).toContain("#baitbuddy");
  });

  it("returns fewer clips when the video has no room for more", () => {
    expect(heuristicClips(12, [], "Tiny", [], { count: 5 }).length).toBeLessThan(5);
  });

  it("imports only Studio capture files and validates the request", () => {
    const valid = readStudioImport({
      gameName: " Bait Buddy ", count: 4, description: "Fish together",
      segments: [{ path: capture("A1"), startedMs: 1 }], markers: [{ ms: 5, label: " catch  big " }, { ms: "x", label: "bad" }],
    }, root);
    expect(valid).toMatchObject({ gameName: "Bait Buddy", count: 4, markers: [{ ms: 5, label: "catch big" }], prompt: undefined });
    const request = (path: string, count = 2) => () => readStudioImport({ gameName: "G", count, segments: [{ path, startedMs: 1 }] }, root);
    expect(request(join("C:", "Users", "me", "video.mp4"))).toThrow(/Roblox Studio/);
    expect(request(join(root, "loose.mp4"))).toThrow(/Roblox Studio/);
    expect(request(join(root, "mcp", "..", "..", "x", "y.mp4"))).toThrow(/Roblox Studio/);
    expect(request(capture("A1").replace(".mp4", ".exe"))).toThrow(/Roblox Studio/);
    expect(request(capture("A1"), 0)).toThrow(/1 a 12/);
    expect(request(capture("A1"), 13)).toThrow(/1 a 12/);
  });

  const moving = (seconds: number): FrameStat[] => Array.from({ length: seconds * 2 }, (_, index) => ({ brightness: 120, contrast: 40, motion: index ? 6 : 0 }));

  it("critiques a take from its frames and its payoff", () => {
    expect(heuristicCritique(moving(12), true, true)).toMatchObject({ score: 5, retake: false, framing: "full", by: "heuristic" });
    expect(heuristicCritique(moving(12), true, false).framing).toBe("zoom");
    const noPayoff = heuristicCritique(moving(12), false, true);
    expect(noPayoff).toMatchObject({ score: 2, retake: true });
    expect(noPayoff.notes).toContain("momento");
    const loading = [...Array.from({ length: 6 }, () => ({ brightness: 5, contrast: 2, motion: 0 })), ...moving(10)];
    expect(heuristicCritique(loading, true, true).score).toBeLessThanOrEqual(3);
    const idle = moving(12).map((frame, index) => index > 4 && index < 12 ? { ...frame, motion: 0.3 } : frame);
    const still = heuristicCritique(idle, true, true);
    expect(still.score).toBe(4);
    expect(still.notes).toContain("parada");
    expect(heuristicCritique(moving(3), true, true).score).toBe(4);
  });

  it("rejects a take whose subject left the screen or whose avatar got stuck, as measured in Studio", () => {
    const clean = { samples: 150, visible: 0.96, centered: 0.8, longestHidden: 0.3, stuck: 0 };
    expect(metricProblems(clean)).toEqual([]);
    expect(heuristicCritique(moving(12), true, true, clean).score).toBe(5);
    const lost = heuristicCritique(moving(12), true, true, { ...clean, visible: 0.6, longestHidden: 4 });
    expect(lost).toMatchObject({ score: 2, retake: true });
    expect(lost.notes).toContain("fora da tela");
    expect(heuristicCritique(moving(12), true, true, { ...clean, stuck: 3 }).notes).toContain("sem sair do lugar");
    expect(metricProblems({ ...clean, centered: 0.2 })[0]).toContain("centro");
    expect(metricProblems({ ...clean, samples: 2, visible: 0 })).toEqual([]);
  });

  it("cuts one clip per take around its own moments", () => {
    const scene = { id: "giant", title: "Peixe gigante fisgado", hook: "Fisguei um GIGANTE", seconds: 20 };
    const edits = sceneClips([
      { start: 0, end: 24, scene, score: 4, framing: "full", markers: [{ at: 4, label: "grab" }, { at: 15, label: "catch | 40 kg" }, { at: 30, label: "other take" }] },
      { start: 24, end: 50, scene: { ...scene, id: "snap", hook: "" }, markers: [{ at: 26, label: "grab" }, { at: 48, label: "snap | Escapou no último segundo" }] },
      { start: 50, end: 60, scene, markers: [] },
    ], "Bait Buddy");
    expect(edits).toHaveLength(2);
    // The scene's planned hook opens; what the marker says happened lands on the impact.
    expect(edits[0]).toMatchObject({
      start: 2, end: 17.2, impact: 15, hook: "Fisguei um GIGANTE", payoff: "40 kg", framing: "full", aspect: "9:16",
      style: "pro", beats: [{ at: 4, label: "grab" }],
    });
    expect(edits[0].caption).toContain("40 kg");
    // A long take keeps the payoff and drops its start; with no planned hook the marker's words open it.
    expect(edits[1]).toMatchObject({ end: 50, start: 28, hook: "Escapou no último segundo" });
    expect(edits[1].payoff).toBeUndefined();
    for (const edit of edits) expect(edit.end - edit.start).toBeLessThanOrEqual(22);
    // A payoff early in its take: everything before it, and at most 3.5 s after it (no long tail).
    const [short] = sceneClips([{ start: 10, end: 20, scene, markers: [{ at: 12, label: "hook | Olha" }] }], "X");
    expect(short).toMatchObject({ start: 10, end: 15.5 });
  });

  it("frames vertical takes full screen and landscape ones as before", () => {
    const edit = { start: 0, end: 10, impact: 1, hook: "", caption: "", template: "surprise" as const, aspect: "9:16" as const };
    expect(foreground({ ...edit, framing: "full" }, 1080, 1920, true)).toContain("crop='iw*1':'ih*1',scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920");
    expect(foreground({ ...edit, framing: "zoom" }, 1080, 1920, true)).toContain("crop='iw*0.8':'ih*0.8'");
    expect(foreground({ ...edit, framing: "zoom" }, 1080, 1920, false)).toContain("crop='min(iw,ih*3/4)'");
    expect(foreground({ ...edit, framing: "fit" }, 1080, 1920, true)).toContain("force_original_aspect_ratio=decrease");
    expect(foreground({ ...edit, framing: "full" }, 1080, 1920, false)).toContain("force_original_aspect_ratio=increase");
  });

  it("reads the scene of each take and drops bad critique fields", () => {
    expect(readScene({ id: "giant", title: " Peixe  gigante ", hook: "x".repeat(90), seconds: 99 })).toEqual({ id: "giant", title: "Peixe gigante", hook: "x".repeat(64), seconds: 24 });
    expect(() => readScene({ id: "../x" })).toThrow(/Cena/);
    const input = readStudioImport({
      gameName: "Bait Buddy", count: 1,
      segments: [{ path: capture("B2"), startedMs: 1, scene: { id: "shark", title: "Tubarão" }, take: 2, score: 9, notes: 5, framing: "wide" }],
    }, root);
    expect(input.segments[0]).toMatchObject({ scene: { id: "shark", title: "Tubarão", hook: "", seconds: 18 }, take: 2 });
    expect(input.segments[0].score).toBeUndefined();
    expect(input.segments[0].notes).toBeUndefined();
    expect(input.segments[0].framing).toBeUndefined();
  });
});
