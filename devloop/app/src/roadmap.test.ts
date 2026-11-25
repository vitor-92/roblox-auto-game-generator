import { describe, expect, it } from "vitest";
import { creatorStepLink, defaultRoadmap, isCreatorStep, nextItem, parseRoadmap, roadmapSections, serializeRoadmap, toggled, withLaunchDone } from "./roadmap";
import { openSteps } from "./roadmapQueue";

describe("roadmap", () => {
  it("reads what the agent wrote, leniently", () => {
    const raw = JSON.stringify({
      items: [
        { id: "core", phase: "first_test", title: "Throw the plane", detail: "Swipe to throw", done: true },
        { phase: "grow", title: "Daily routes", done: "yes" },
        { title: "" },
        "junk",
        { id: "core", title: "Duplicate id" },
      ],
      features: [{ title: "Paper plane throw", detail: "Swipe and let go" }, { detail: "no title" }],
      extra: 1,
    });
    const roadmap = parseRoadmap(raw)!;
    expect(roadmap.items.map((i) => [i.id, i.phase, i.done])).toEqual([
      ["core", "first_test", true],
      ["daily_routes", "grow", false],
      ["core_", "first_test", false],
    ]);
    expect(roadmap.features).toEqual([{ title: "Paper plane throw", detail: "Swipe and let go" }]);
    expect(parseRoadmap("not json")).toBeNull();
    expect(parseRoadmap(JSON.stringify({ features: [] }))).toBeNull();
    expect(parseRoadmap(null)).toBeNull();
  });

  it("starts from the concept before the first build", () => {
    const concept = { idea: { title: "Window Mail", pitch: "Throw mail", sections: { coreAction: "Throw paper planes into windows" } }, note: "" };
    const roadmap = defaultRoadmap(concept, (id) => `T:${id}`, (id) => `F:${id}`);
    expect(roadmap.items[0]).toEqual({ id: "core_action", phase: "first_test", title: "T:core_action", detail: "Throw paper planes into windows", done: false });
    expect(roadmap.items.find((i) => i.id === "phones")?.detail).toBe("F:phones");
    expect(roadmap.items.filter((i) => i.phase === "first_test").map((i) => i.id)).toEqual(["core_action", "first_minute", "session_loop", "shop", "play_test"]);
  });

  it("ticks by hand, finds the next step and writes the file back", () => {
    const start = defaultRoadmap({ idea: null, note: "" }, (id) => id, (id) => id);
    expect(nextItem(start)?.id).toBe("core_action");
    const one = toggled(start, "core_action");
    expect(nextItem(one)?.id).toBe("first_minute");
    expect(parseRoadmap(serializeRoadmap(one))).toEqual(one);
  });
});

describe("roadmap sections", () => {
  const item = (id: string, phase: "first_test" | "grow", done: boolean) => ({ id, phase, title: id, detail: "", done });
  it("puts open steps first by phase and done ones at the end, still by phase", () => {
    const sections = roadmapSections({
      items: [item("a", "first_test", true), item("b", "first_test", false), item("c", "grow", true), item("d", "grow", false), item("e", "first_test", true)],
      features: [],
    });
    expect(sections.open.map((s) => [s.phase, s.items.map((i) => i.id), s.done, s.total])).toEqual([
      ["first_test", ["b"], 2, 3],
      ["grow", ["d"], 1, 2],
    ]);
    expect(sections.done.map((s) => [s.phase, s.items.map((i) => i.id)])).toEqual([
      ["first_test", ["a", "e"]],
      ["grow", ["c"]],
    ]);
  });
  it("a finished phase leaves the open part; nothing done means no done part", () => {
    const allDone = roadmapSections({ items: [item("a", "first_test", true), item("b", "grow", false)], features: [] });
    expect(allDone.open.map((s) => s.phase)).toEqual(["grow"]);
    expect(roadmapSections({ items: [item("a", "grow", false)], features: [] }).done).toEqual([]);
  });
});

describe("the launch step", () => {
  const plan = {
    items: [
      { id: "core_action", phase: "first_test" as const, title: "Core", detail: "", done: true },
      { id: "polish", phase: "grow" as const, title: "Polish", detail: "", done: false },
      { id: "launch", phase: "grow" as const, title: "Page and launch", detail: "", done: false },
    ],
    features: [],
  };
  it("is never sent to the agent and leads to Launch", () => {
    expect(isCreatorStep({ id: "launch" })).toBe(true);
    expect(openSteps(plan, "all").map((i) => i.id)).toEqual(["polish"]);
    expect(creatorStepLink({ id: "launch" })).toEqual({ stage: "launch", label: "roadmap.openLaunch" });
    expect(creatorStepLink({ id: "play_test" }).stage).toBe("test");
  });
  it("is ticked once the game is public", () => {
    const done = withLaunchDone(plan);
    expect(done?.items.find((i) => i.id === "launch")?.done).toBe(true);
    expect(done && withLaunchDone(done)).toBeNull();
  });
});
