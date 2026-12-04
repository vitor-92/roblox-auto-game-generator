import { describe, expect, it } from "vitest";
import { cutAtSentence, joinLines, videoText, type Clip, type ClipChecks, type ClipEdit, type Recording } from "../shared/clips.js";
import { chooseBand, honestHook, sceneClips, type PlacedTake } from "../server/clip-media.js";
import { checkedScore, editFixes, reviewStats, trackInBase } from "../server/clip-pro.js";
import { belowBar, mergeReports, settleRetake } from "../server/clip-routes.js";
import { framing, subjectAt } from "../clip-studio/plan.js";

const clean: ClipChecks = {
  hookReadable: true, textCoversAction: false, payoffClear: true, subjectSmall: false, endsLong: false, textOverGameUi: false, promiseShown: true,
};

const take = (extra: Partial<PlacedTake> = {}): PlacedTake => ({
  start: 0, end: 14, score: 4,
  scene: { id: "toaster", title: "Torradeira gigante", hook: "Por que a banheira ficou VERMELHA?", seconds: 12 },
  markers: [{ at: 3, label: "warn" }, { at: 6, label: "slam | CAIU UMA TORRADEIRA! 💥" }],
  ...extra,
});

describe("honest hooks", () => {
  it("keeps a hook whose promise shows and replaces one that lies", () => {
    expect(honestHook("Olha o PEIXE", { promiseShown: true, seen: "um peixe dourado sai da água", hook: "" })).toEqual({ lied: false });
    expect(honestHook("Por que a banheira ficou VERMELHA?", { promiseShown: false, seen: "uma torradeira cai na banheira azul", hook: "Uma TORRADEIRA caiu do céu?" }))
      .toEqual({ hook: "Uma TORRADEIRA caiu do céu?", lied: false });
    // No usable rewrite (too short, or the same words): the take is marked as lying.
    expect(honestHook("Por que a banheira ficou VERMELHA?", { promiseShown: false, seen: "x", hook: "Ué" })).toEqual({ lied: true });
    expect(honestHook("Olha isso", { promiseShown: false, seen: "x", hook: "olha isso" })).toEqual({ lied: true });
  });

  it("opens the clip with the critique's hook and keeps text drawable", () => {
    const [edit] = sceneClips([take({ hook: "Uma TORRADEIRA caiu do céu?" })], "Duck Blasters");
    expect(edit.hook).toBe("Uma TORRADEIRA caiu do céu?");
    // The payoff is drawn with the display font: no emoji.
    expect(edit.payoff).toBe("CAIU UMA TORRADEIRA!");
    expect(edit.caption).toMatch(/^Uma TORRADEIRA caiu do céu\? CAIU UMA TORRADEIRA! /u);
    expect(edit.caption).not.toContain("?:");
    // 8 s: from the start of the take to 2.2 s after the payoff.
    expect(edit).toMatchObject({ start: 0.2, end: 8.2 });
  });

  it("cleans text for the video and joins hook and payoff without '?:'", () => {
    expect(videoText("CAIU UMA TORRADEIRA! 💥")).toBe("CAIU UMA TORRADEIRA!");
    expect(videoText("Peguei 🐟  um  SHINY ✨")).toBe("Peguei um SHINY");
    expect(joinLines("Por que caiu?", "CAIU!")).toBe("Por que caiu? CAIU!");
    expect(joinLines("Olha isso", "NOCAUTE")).toBe("Olha isso. NOCAUTE");
    expect(joinLines("Igual", "Igual")).toBe("Igual");
    expect(joinLines("", "Só o desfecho")).toBe("Só o desfecho");
  });
});

describe("the game's description in the prompt", () => {
  it("is cut at the end of a sentence", () => {
    const text = "Pesque com um amigo. Um é a ISCA e o outro segura a vara. Tubarões rondam o lago e roubam peixes de quem demora demais para puxar a linha de volta.";
    expect(cutAtSentence(text, 80)).toBe("Pesque com um amigo. Um é a ISCA e o outro segura a vara.");
    expect(cutAtSentence("curto", 80)).toBe("curto");
    // No sentence fits: at a word, with an ellipsis.
    expect(cutAtSentence("umapalavra outrapalavra maisumapalavra", 20)).toBe("umapalavra…");
  });
});

describe("the edit acts on its review", () => {
  const edit: ClipEdit = { start: 2, end: 14, impact: 6, hook: "Gancho", caption: "", template: "surprise", style: "pro", framing: "full", textBand: "top" };

  it("caps the score by what the review found", () => {
    expect(checkedScore(5, clean)).toBe(5);
    expect(checkedScore(5, { ...clean, textOverGameUi: true })).toBe(3);
    expect(checkedScore(5, { ...clean, endsLong: true })).toBe(3);
    expect(checkedScore(5, { ...clean, promiseShown: false })).toBe(2);
  });

  it("moves the text, boxes the hook, cuts the tail, closes in and rewrites the hook", () => {
    expect(editFixes(edit, { score: 5, notes: "", closer: false, checks: clean })).toBeUndefined();
    expect(editFixes(edit, { score: 3, notes: "", closer: false, checks: { ...clean, textOverGameUi: true } })?.textBand).toBe("low");
    expect(editFixes({ ...edit, textBand: "low" }, { score: 3, notes: "", closer: false, checks: { ...clean, textCoversAction: true } })?.textBand).toBe("top");
    expect(editFixes(edit, { score: 3, notes: "", closer: false, checks: { ...clean, hookReadable: false } })?.hookBox).toBe(true);
    const cut = editFixes(edit, { score: 3, notes: "", closer: false, checks: { ...clean, endsLong: true } }, [0, 14]);
    // 1.6 s after the impact would leave 5.6 s: the clip keeps 8 s, starting earlier.
    expect(cut?.end).toBe(10);
    expect(cut?.start).toBe(2);
    expect(editFixes(edit, { score: 3, notes: "", closer: true, checks: { ...clean, subjectSmall: true } })?.framing).toBe("zoom");
    expect(editFixes(edit, { score: 2, notes: "", closer: false, checks: { ...clean, promiseShown: false }, hook: "Uma TORRADEIRA?" })?.hook).toBe("Uma TORRADEIRA?");
  });

  it("calls a clip under 8 seconds short", () => {
    expect(reviewStats(7, true, []).notes).toContain("curto demais para o feed");
    expect(reviewStats(9, true, []).notes).not.toContain("curto demais para o feed");
  });
});

describe("text and camera around the subject", () => {
  it("puts the text away from the game's own text and from the subject", () => {
    expect(chooseBand({}, 5)).toBe("top");
    // The game draws "MOON JUMP!" across the top band.
    expect(chooseBand({ gameUi: [[0.1, 0.18, 0.8, 0.12]] }, 5)).toBe("low");
    // The subject sits in the low band at the payoff.
    expect(chooseBand({ track: [[4.5, 0.5, 0.65], [5, 0.5, 0.66], [5.5, 0.5, 0.64]] }, 5)).toBe("top");
    // The subject in the top band: the low one.
    expect(chooseBand({ track: [[4.5, 0.5, 0.25], [5, 0.5, 0.3]] }, 5)).toBe("low");
  });

  it("follows the subject and keeps the frame covered", () => {
    expect(subjectAt(undefined, 1)).toBeUndefined();
    expect(subjectAt([[0, 0.2, 0.2], [0.2, 0.4, 0.4], [3, 0.9, 0.9]], 0.1)).toEqual({ x: 0.30000000000000004, y: 0.30000000000000004 });
    expect(subjectAt([[0, 0.2, 0.2], [3, 0.9, 0.9]], 1.5)).toEqual({ x: 0.2, y: 0.2 });
    expect(framing(undefined, 1.3)).toEqual({ originX: 0.5, originY: 0.5, dx: 0, dy: 0 });
    const place = framing({ x: 0.2, y: 0.5 }, 1.25);
    expect(place.originX).toBe(0.2);
    // Slides it towards the middle, never further than the zoom covers.
    expect(place.dx).toBeGreaterThan(0);
    expect(place.dx).toBeLessThanOrEqual(0.2 * 0.25 + 1e-9);
  });

  it("moves the track into the base video's time", () => {
    const pieces = [{ from: 2, to: 4, rate: 1 }, { from: 4, to: 5, rate: 0.5 }];
    expect(trackInBase(pieces as never, [[2, 0.5, 0.5], [3, 0.4, 0.5], [4.5, 0.6, 0.5], [9, 0, 0]])).toEqual([[0, 0.5, 0.5], [1, 0.4, 0.5], [3, 0.6, 0.5]]);
  });
});

describe("the bar and the scene buttons", () => {
  it("says why a clip is below the bar", () => {
    expect(belowBar({ score: 4, edited: { score: 4, notes: "" } })).toBeUndefined();
    expect(belowBar({ score: 2, edited: { score: 2, notes: "texto sobre o jogo" } })).toBe("Abaixo da barra (gravação 2/5, edição 2/5): texto sobre o jogo");
    expect(belowBar({ score: 5 })).toBe("Abaixo da barra (a edição não foi revisada)");
  });

  it("adds a scene's new takes and fixes to its report", () => {
    const old = [{ id: "a", title: "A", state: "failed" as const, takes: 3, fixes: 2, reason: "x" }];
    const merged = mergeReports(old, [{ id: "a", title: "A", state: "fixed", takes: 2, fixes: 1, score: 4, reason: "câmera mais perto" }, { id: "b", title: "B", state: "approved", takes: 1, fixes: 0, reason: "" }]);
    expect(merged).toEqual([
      { id: "a", title: "A", state: "fixed", takes: 5, fixes: 3, score: 4, reason: "câmera mais perto" },
      { id: "b", title: "B", state: "approved", takes: 1, fixes: 0, reason: "" },
    ]);
    expect(mergeReports(old, undefined)).toBe(old);
  });

  it("keeps the better of a retake and the clip it replaces", () => {
    const clip = (id: string, score: number, edited: number, replaces?: string): Clip => ({
      id, edit: { start: 0, end: 10, impact: 5, hook: "", caption: "", template: "surprise" }, scene: "Torradeira", score, edited: { score: edited, notes: "" }, state: "ready", ...(replaces ? { replaces } : {}),
    });
    const recording = (clips: Clip[]): Recording => ({ id: "r-test-none", game: "g", name: "n", duration: 30, state: "idle", markers: [], clips });
    const better = recording([clip("old", 3, 3), clip("new", 4, 5, "old")]);
    settleRetake(better, better.clips[1]);
    expect(better.clips.map((c) => c.id)).toEqual(["new"]);
    expect(better.note).toContain("substituiu");
    const worse = recording([clip("old", 4, 4), clip("new", 2, 4, "old")]);
    settleRetake(worse, worse.clips[1]);
    expect(worse.clips.map((c) => c.id)).toEqual(["old"]);
    expect(worse.note).toContain("não ficou melhor");
  });
});
