import { describe, expect, it } from "vitest";
import { defaultRoadmap, nextItem, parseRoadmap, serializeRoadmap, toggled } from "./roadmap";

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
    expect(roadmap.items.filter((i) => i.phase === "first_test")).toHaveLength(4);
  });

  it("ticks by hand, finds the next step and writes the file back", () => {
    const start = defaultRoadmap({ idea: null, note: "" }, (id) => id, (id) => id);
    expect(nextItem(start)?.id).toBe("core_action");
    const one = toggled(start, "core_action");
    expect(nextItem(one)?.id).toBe("first_minute");
    expect(parseRoadmap(serializeRoadmap(one))).toEqual(one);
  });
});
