import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { api, READ_ONLY, sampleDays } from "./api";

describe("sample api", () => {
  it("sample metrics are deterministic and cover the asked days", () => {
    const days = sampleDays(14);
    expect(days).toHaveLength(14);
    expect(sampleDays(14)).toEqual(days);
    expect(days[13].day).toBe("2026-11-19");
  });

  it("serves every listed game and refuses writes", async () => {
    const portfolio = await api.portfolio();
    for (const game of portfolio.games) {
      const detail = await api.game(game.slot.slot, 30);
      expect(detail.slot.slot).toBe(game.slot.slot);
    }
    await expect(api.game("nope", 7)).rejects.toThrow();
    await expect(api.setIdeaStatus("sample-idea", "rejected", "x")).rejects.toThrow(READ_ONLY);
  });

  it("ships no real prompt text", async () => {
    const portfolio = await api.portfolio();
    const ideas = await api.ideas();
    const prompts = [
      ...portfolio.games.flatMap((g) => [g.recommendation.prompt, ...g.recommendation.steps]),
      ideas.newIdeaPrompt,
      ...Object.values(ideas.prompts).flat(),
    ];
    for (const prompt of prompts) expect(prompt).toBe("(sample)");
  });
});

// Principle 1 of DESKTOP.md: nothing of value in the app. A cheap tripwire
// against copying our skills, criteria or market notes into the client.
describe("app source", () => {
  const FORBIDDEN = [/CRITERIA\.md/, /MARKET\.md/, /BLIND_SCORING/, /SKILL\.md/, /\/cycle\b/, /\/idea-new\b/, /\/idea-review\b/];

  function files(dir: string): string[] {
    return readdirSync(dir).flatMap((name) => {
      const path = join(dir, name);
      return statSync(path).isDirectory() ? files(path) : [path];
    });
  }

  it("does not mention our skills, criteria or market files", () => {
    const self = join("src", "api.test.ts");
    for (const path of files("src")) {
      if (path.endsWith(self)) continue;
      const text = readFileSync(path, "utf8");
      for (const pattern of FORBIDDEN) expect(`${path}: ${pattern.test(text)}`).toBe(`${path}: false`);
    }
  });
});
