import { describe, expect, it } from "vitest";
import type { ScoredIdea } from "./core";
import { latestVersions, versionsOf } from "./ideasStore";

const idea = (id: string, revisionOf: string | null = null): ScoredIdea =>
  ({ id, revisionOf, total: 40, verdict: "review", criteria: [], failedRequirements: [], idea: { title: id } }) as unknown as ScoredIdea;

describe("idea versions", () => {
  // Newest first, as the server lists them: a -> b -> c, and d on its own.
  const list = [idea("d"), idea("c", "b"), idea("b", "a"), idea("a")];

  it("the submenu lists only each idea's latest version", () => {
    expect(latestVersions(list).map((i) => i.id)).toEqual(["d", "c"]);
  });

  it("any version opens the whole chain, oldest first", () => {
    expect(versionsOf("b", list).map((i) => i.id)).toEqual(["a", "b", "c"]);
    expect(versionsOf("d", list).map((i) => i.id)).toEqual(["d"]);
    expect(versionsOf("x", list)).toEqual([]);
  });

  it("an earlier version that fell out of the list starts the chain", () => {
    expect(versionsOf("c", [idea("c", "b"), idea("b", "gone")]).map((i) => i.id)).toEqual(["b", "c"]);
  });
});

describe("games made from ideas", () => {
  it("the newest version that has a game wins", async () => {
    const { gameOfIdea } = await import("./handoff");
    expect(gameOfIdea(["v1", "v2", "v3"], { v1: "C:/g1", v2: "C:/g2" })).toBe("C:/g2");
    expect(gameOfIdea(["v1"], {})).toBeUndefined();
  });
});

describe("linking games to ideas", () => {
  const scored = (id: string, title: string, pitch: string): ScoredIdea => ({ ...idea(id), idea: { title, pitch } }) as unknown as ScoredIdea;

  it("an older game finds its idea by folder, then by its concept", async () => {
    const { matchIdea } = await import("./handoff");
    const ideas = [scored("v2", "Window Mail", "Throw planes"), scored("v1", "Window Mail", "Throw planes"), scored("x", "Other", "p")];
    expect(matchIdea("C:/g", null, { v1: "C:/g" }, ideas)).toBe("v1");
    // No folder remembered: the newest version with the same title and pitch.
    expect(matchIdea("C:/g", { title: "Window Mail", pitch: "Throw planes", sections: {} }, {}, ideas)).toBe("v2");
    expect(matchIdea("C:/g", { title: "Window Mail", pitch: "changed", sections: {} }, {}, ideas)).toBeNull();
    expect(matchIdea("C:/g", null, {}, ideas)).toBeNull();
  });
});
