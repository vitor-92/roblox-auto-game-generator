import { describe, expect, it } from "vitest";
import { isMessageKey } from "./i18n";
import { journeyOf, type Facts } from "./journey";
import { JOURNEY } from "./routes";

const NEW_GAME: Facts = { concept: false, tested: "none", commits: 1, uncommitted: 0, ids: false, published: false, page: false, icon: false, telemetry: "none", schedules: 0, runs: 0, board: { done: 0, scheduled: false }, signedIn: true, keySaved: true };

describe("journey", () => {
  it("a new game starts on Build, with the idea behind it", () => {
    const view = journeyOf(NEW_GAME);
    expect(view.next).toBe("build");
    expect(view.done).toBe(1);
    expect(view.steps.map((s) => s.state)).toEqual(["done", "next", "todo", "todo", "todo", "todo", "todo"]);
  });

  it("each step closes on its own fact, and the next open one is recommended", () => {
    const coded = { ...NEW_GAME, commits: 4 };
    expect(journeyOf(coded).next).toBe("test");
    expect(journeyOf({ ...coded, tested: "failed" }).steps[2].status).toBe("journey.test.status.failed");
    expect(journeyOf({ ...coded, tested: "checked" }).steps[2]).toMatchObject({ state: "next", status: "journey.test.status.checked" });
    const built = { ...coded, tested: "played" as const };
    expect(journeyOf(built).next).toBe("publish");
    expect(journeyOf({ ...built, keySaved: false }).steps[3].status).toBe("journey.publish.status.key");
    expect(journeyOf({ ...built, ids: true }).steps[3].status).toBe("journey.publish.status.ids");
    const published = { ...built, ids: true, published: true };
    expect(journeyOf(published).next).toBe("launch");
    expect(journeyOf({ ...published, page: true }).steps[4].status).toBe("journey.launch.status.images");
    const launched = { ...published, page: true, icon: true };
    expect(journeyOf(launched).next).toBe("metrics");
    expect(journeyOf({ ...launched, telemetry: "waiting" }).steps[5].status).toBe("journey.metrics.status.waiting");
    const measured = { ...launched, telemetry: "data" as const };
    expect(journeyOf(measured).next).toBe("grow");
    // Build stays in progress (yellow) until the whole roadmap is done.
    expect(journeyOf({ ...measured, schedules: 1 })).toMatchObject({ next: null, done: 6 });
    expect(journeyOf({ ...measured, schedules: 1 }).steps[1].state).toBe("progress");
    expect(journeyOf({ ...measured, schedules: 1, roadmap: { done: 12, total: 12 } })).toMatchObject({ next: null, done: 7 });
  });

  it("Build turns green only when every roadmap step is done", () => {
    expect(journeyOf({ ...NEW_GAME, roadmap: { done: 0, total: 12 } }).steps[1].state).toBe("next");
    const started = journeyOf({ ...NEW_GAME, commits: 2, roadmap: { done: 3, total: 12 } });
    expect(started.steps[1]).toMatchObject({ state: "progress", status: "journey.build.status.progress", params: { done: 3, total: 12 } });
    expect(started.next).toBe("test");
    expect(journeyOf({ ...NEW_GAME, commits: 5, roadmap: { done: 12, total: 12 } }).steps[1].state).toBe("done");
  });

  it("numbers arriving prove a version went out, even from another computer", () => {
    expect(journeyOf({ ...NEW_GAME, commits: 3, ids: true, telemetry: "data" }).steps[3].state).toBe("done");
  });

  it("a step skipped ahead stays done, and the earliest open one is still next", () => {
    const view = journeyOf({ ...NEW_GAME, commits: 3, tested: "played", telemetry: "data" });
    expect(view.next).toBe("publish");
    expect(view.steps[5].state).toBe("done");
  });

  it("the idea is behind every game, and says whether the concept is written", () => {
    expect(journeyOf(NEW_GAME).steps[0]).toMatchObject({ state: "done", status: "journey.idea.status.none" });
    expect(journeyOf({ ...NEW_GAME, concept: true }).steps[0].status).toBe("journey.idea.status.done");
  });

  it("every step has its title, description, call to action and status texts", () => {
    for (const step of JOURNEY) {
      for (const part of ["title", "what", "cta"]) expect(isMessageKey(`journey.${step}.${part}`), `${step}.${part}`).toBe(true);
    }
    const all: Facts[] = [NEW_GAME, { ...NEW_GAME, concept: true, tested: "failed" }, { ...NEW_GAME, tested: "checked" }, { ...NEW_GAME, tested: "played" }, { ...NEW_GAME, keySaved: false }, { ...NEW_GAME, ids: true }, { ...NEW_GAME, page: true }, { ...NEW_GAME, telemetry: "waiting" }, { ...NEW_GAME, commits: 9, ids: true, published: true, page: true, icon: true, telemetry: "data", runs: 1 }];
    for (const facts of all) for (const step of journeyOf(facts).steps) expect(isMessageKey(step.status), step.status).toBe(true);
  });
});

describe("launch ends public", () => {
  it("stays open with the page ready until the game is public", async () => {
    const { journeyOf } = await import("./journey");
    const ready: Facts = { ...NEW_GAME, commits: 9, concept: true, tested: "played", ids: true, published: true, page: true, icon: true, isPublic: false };
    expect(journeyOf(ready).next).toBe("launch");
    expect(journeyOf({ ...ready, isPublic: true }).steps.find((s) => s.step === "launch")?.state).toBe("done");
  });
});
