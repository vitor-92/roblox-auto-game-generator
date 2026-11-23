import { describe, expect, it } from "vitest";
import type { Roadmap, RoadmapItem } from "./roadmap";
import { afterRun, began, openSteps, startQueue } from "./roadmapQueue";

const item = (id: string, phase: "first_test" | "grow", done = false): RoadmapItem => ({ id, phase, title: id, detail: "", done });
const plan = (...items: RoadmapItem[]): Roadmap => ({ items, features: [] });

describe("roadmap queue", () => {
  const roadmap = plan(item("a", "first_test", true), item("b", "first_test"), item("c", "grow"), item("d", "grow"));

  it("runs the open steps of the scope, first test before growing", () => {
    expect(openSteps(roadmap, "all").map((i) => i.id)).toEqual(["b", "c", "d"]);
    expect(openSteps(roadmap, "grow").map((i) => i.id)).toEqual(["c", "d"]);
    expect(startQueue(roadmap, "all")).toMatchObject({ runs: 0, maxRuns: 9, lastDone: 1 });
    expect(startQueue(plan(item("a", "first_test", true)), "all")).toBeNull();
  });

  it("never sends the agent to the creator's own play test", () => {
    const withTest = plan(item("b", "first_test"), item("play_test", "first_test"), item("c", "grow"));
    expect(openSteps(withTest, "all").map((i) => i.id)).toEqual(["b", "c"]);
    expect(startQueue(plan(item("play_test", "first_test")), "all")).toBeNull();
  });

  it("goes on after a tick, and after a step split into parts", () => {
    const q = began(startQueue(roadmap, "all")!, roadmap);
    const ticked = plan(item("a", "first_test", true), item("b", "first_test", true), item("c", "grow"), item("d", "grow"));
    expect(afterRun(q, ticked, { status: "done" })).toMatchObject({ next: { id: "c" } });
    const split = plan(item("a", "first_test", true), item("b_1", "first_test", true), item("b", "first_test"), item("c", "grow"), item("d", "grow"));
    expect(afterRun(q, split, { status: "done" })).toMatchObject({ next: { id: "b" } });
  });

  it("stops when done, on failure, at a limit, after two runs without a tick, or at the most runs agreed", () => {
    const q = began(startQueue(roadmap, "first_test")!, roadmap);
    const doneAll = plan(item("a", "first_test", true), item("b", "first_test", true), item("c", "grow"));
    expect(afterRun(q, doneAll, { status: "done" })).toEqual({ stop: "finished" });
    expect(afterRun(q, roadmap, { status: "failed" })).toEqual({ stop: "failed" });
    expect(afterRun(q, roadmap, { status: "stopped" })).toEqual({ stop: "failed" });
    // A run cut by the turn limit is not a failure: the same step goes on in the next run.
    expect(afterRun(q, roadmap, { status: "stopped", stopCode: "max_iterations" })).toMatchObject({ next: { id: "b" } });
    expect(afterRun(q, roadmap, { status: "done", stopCode: "no_credits" })).toEqual({ stop: "limit" });
    // The creator's own Claude plan ran out: the queue waits for them, like with credits.
    expect(afterRun(q, roadmap, { status: "stopped", stopCode: "claude_limit" })).toEqual({ stop: "limit" });
    // The per-run budget is normal: the queue goes on.
    expect(afterRun(q, roadmap, { status: "done", stopCode: "session_limit" })).toMatchObject({ next: { id: "b" } });
    // One run without a tick is allowed, the second in a row stops.
    const once = afterRun(q, roadmap, { status: "done" });
    expect(once).toMatchObject({ next: { id: "b" }, queue: { stalls: 1 } });
    expect(afterRun((once as { queue: typeof q }).queue, roadmap, { status: "done" })).toEqual({ stop: "stalled" });
    expect(afterRun({ ...q, runs: q.maxRuns }, plan(item("a", "first_test", true), item("b_1", "first_test", true), item("b", "first_test")), { status: "done" })).toEqual({ stop: "max_runs" });
  });
});
