import { describe, expect, it } from "vitest";
import { repoName } from "./pages/Projects";

describe("GitHub repository name", () => {
  it("is the project's folder name", () => {
    expect(repoName("Pancake Skyscraper")).toBe("pancake-skyscraper");
    expect(repoName("  Fish!! Quest 2 ")).toBe("fish-quest-2");
    expect(repoName("???")).toBe("roblox-game");
  });
});
