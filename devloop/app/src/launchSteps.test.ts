import { describe, expect, it } from "vitest";
import type { LaunchOverview } from "./core";
import { isMessageKey } from "./i18n";
import { LAUNCH_STEPS, launchStepsOf, NO_MARKS, pageTextPrint, pastedNow } from "./launchSteps";

const EMPTY: LaunchOverview = { universeId: 1, placeId: 2, products: null, productsProblem: "missing", passes: null, passesProblem: "missing", page: null, pageProblem: "missing", questionnaireAnswers: 0, kit: [] };
const PAGE: LaunchOverview["page"] = { name: "Bait Buddy", description: "Fish with a friend.", languages: ["pt"], icon: "assets/icon.png", thumbnails: [{ file: "assets/t1.png", altText: "a lake" }] };
const KIT = [
  { id: "name", title: "Name", copy: "Bait Buddy", link: "https://create.roblox.com/", steps: [], warnings: [] },
  { id: "translation:pt", title: "pt", copy: "x", link: "https://create.roblox.com/", steps: [], warnings: [] },
];
const READY: LaunchOverview = { ...EMPTY, page: PAGE, pageProblem: null, kit: KIT, products: [{ key: "bait", name: "Bait", price: 25 }], productsProblem: null };

describe("launch steps", () => {
  it("a game with nothing starts on preparing the page; ads are optional", () => {
    const view = launchStepsOf(EMPTY, NO_MARKS);
    expect(view.next).toBe("prepare");
    expect(view.steps.map((s) => s.state)).toEqual(["next", "todo", "todo", "todo", "todo", "optional"]);
    expect(view.steps[1].status).toBe("launch.step.needsPage");
  });

  it("each part closes on its own fact, in order", () => {
    let view = launchStepsOf(READY, NO_MARKS);
    expect(view.next).toBe("images");
    expect(view.steps[2]).toMatchObject({ state: "todo", status: "launch.step.products.todo", params: { n: 1 } });

    view = launchStepsOf(READY, { ...NO_MARKS, imagesSent: true });
    expect(view.next).toBe("products");

    view = launchStepsOf(READY, { imagesSent: true, productsDone: true, pasted: ["name"] });
    expect(view.next).toBe("paste");
    expect(view.steps[3].params).toEqual({ done: 1, total: 2 });

    view = launchStepsOf(READY, { imagesSent: true, productsDone: true, pasted: ["name", "translation:pt", "old-item"] });
    expect(view.next).toBe("public");
    expect(view.steps[4].status).toBe("launch.step.public.todo");
    expect(launchStepsOf(READY, { imagesSent: true, productsDone: true, pasted: ["name", "translation:pt"], questionnaireSent: true }).steps[4].status).toBe("launch.step.public.ready");

    // Going public closes the launch (and is not one of the page's items).
    view = launchStepsOf({ ...READY, kit: [...KIT, { id: "go_public", title: "Public", copy: null, link: "https://create.roblox.com/", steps: [], warnings: [] }] }, { imagesSent: true, productsDone: true, pasted: ["name", "translation:pt", "go_public"], questionnaireSent: true });
    expect(view.next).toBeNull();
    expect(view.steps.map((s) => s.state)).toEqual(["done", "done", "done", "done", "done", "optional"]);
  });

  it("a game that sells nothing skips products once the page is ready; a broken file does not", () => {
    expect(launchStepsOf({ ...READY, products: null, productsProblem: "missing" }, NO_MARKS).steps[2]).toMatchObject({ state: "done", status: "launch.step.products.none" });
    expect(launchStepsOf({ ...READY, products: null, productsProblem: "invalid" }, NO_MARKS).steps[2].status).toBe("launch.products.invalid");
    expect(launchStepsOf({ ...EMPTY, pageProblem: "invalid" }, NO_MARKS).steps[0].status).toBe("launch.page.invalid");
  });

  it("every status and title has a text", () => {
    const views = [launchStepsOf(EMPTY, NO_MARKS), launchStepsOf(READY, NO_MARKS), launchStepsOf(READY, { imagesSent: true, productsDone: true, pasted: ["name", "translation:pt"] })];
    for (const view of views) for (const step of view.steps) expect(isMessageKey(step.status)).toBe(true);
    for (const step of LAUNCH_STEPS) expect(isMessageKey(`launch.step.${step}.title`)).toBe(true);
  });
  it("a page text changed after it was sent reopens the page part", () => {
    const sent = { imagesSent: true, productsDone: true, pasted: ["name", "translation:pt"], pageText: pageTextPrint(PAGE) };
    expect(launchStepsOf(READY, sent).steps[3].state).toBe("done");
    const edited = { ...READY, page: { ...PAGE!, description: "Fish with a friend. Now with boats." } };
    const view = launchStepsOf(edited, sent);
    expect(view.next).toBe("paste");
    expect(view.steps[3].status).toBe("launch.step.paste.changed");
    expect(pastedNow(edited, sent)).toEqual([]);
    // Marks from before the fingerprint existed stay done.
    expect(launchStepsOf(edited, { ...sent, pageText: undefined }).steps[3].state).toBe("done");
  });
});
