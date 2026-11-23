import { describe, expect, it } from "vitest";
import { translate } from "./i18n";
import { prefixOf, runLabel } from "./runLabel";

describe("past run names", () => {
  const roadmap = prefixOf(translate("en", "roadmap.task", { title: "\u0001", detail: "" }), "\u0001");
  const first = translate("en", "ideas.buildTask", { title: "\u0001", pitch: "", coreAction: "", firstMinute: "", loop: "", shop: "" }).split("\n")[0];

  it("names a roadmap step by its title and a first build as such", () => {
    expect(runLabel("Next step of the game's roadmap: Throw, bank and score. Drag to throw a paper plane.", roadmap, first)).toEqual({ kind: "step", text: "Throw, bank and score" });
    expect(runLabel("Build the first playable version of this game. Title: Window Mail Pitch: x", roadmap, first).kind).toBe("first");
    expect(runLabel("Build the first playable version of this game.\nTitle: Window Mail", roadmap, first).kind).toBe("first");
  });

  it("a free request keeps its first line", () => {
    expect(runLabel("Add a shop\nwith three items", roadmap, first)).toEqual({ kind: "free", text: "Add a shop" });
  });
});
