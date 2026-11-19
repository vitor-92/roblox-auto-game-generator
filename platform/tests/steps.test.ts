// Prompt steps: marking a prompt done in the panel shows the next step, and
// the list starts later once the repository records the work.

import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { decide, type Rules } from "../server/decision.js";
import { parseIdea, readCriteria, toyStatus } from "../server/ideas.js";
import { ROOT, parseGameState } from "../server/repo.js";
import { ideaSteps } from "../server/service.js";
import type { Slot } from "../shared/types.js";

const rules = JSON.parse(readFileSync(join(ROOT, "platform", "rules.json"), "utf8")) as Rules;
const criteria = readCriteria();

const FRONT = [
  "id: x",
  "name: X",
  "requirements:",
  ...["original", "allAges", "audience16", "noFreeChat", "languages", "mobileFirst", "noPaidRandom", "serverAuthority", "artFeasible"].map(
    (id) => `  ${id}: yes`,
  ),
  "scores:",
  ...["icon", "genre", "action", "emptyServer", "comeBack", "social", "depthCost", "spend", "execution"].map(
    (id) => `  ${id}: 3`,
  ),
].join("\n");

const idea = (extra: string, body = "") => parseIdea(criteria, "x.md", `---\n${FRONT}\n${extra}---\n# X\n\n${body}`);

const toySection = (text: string) => `## Teste de brinquedo\n\n${text}\n\n## Riscos\n`;

describe("prompt steps", () => {
  it("reads where the toy test stands", () => {
    expect(toyStatus(toySection("Preencher depois do teste."))).toBe("none");
    expect(toyStatus(toySection("Construído em `toys/x/`. Resultado: pendente."))).toBe("built");
    expect(toyStatus(toySection("Em `toys/x/`.\n\n**Resultado (2026-11-19): passou.**"))).toBe("passed");
    expect(toyStatus(toySection("Em `toys/x/`.\n\nResultado: não passou, o toque falha."))).toBe("failed");
  });

  it("walks an idea from toy test to its result to the prototype", () => {
    const fresh = ideaSteps(idea(""), criteria, []);
    expect(fresh).toHaveLength(3);
    expect(fresh[0]).toMatch(/^Faça o teste de brinquedo/);
    expect(fresh[1]).toMatch(/^Joguei o brinquedo/);
    expect(fresh[2]).toMatch(/^Escolhi X para protótipo/);

    const built = ideaSteps(idea("", toySection("Em `toys/x/`.")), criteria, []);
    expect(built).toEqual([fresh[1], fresh[2]]);

    const passed = ideaSteps(idea("", toySection("Em `toys/x/`. Resultado: passou.")), criteria, []);
    expect(passed).toEqual([fresh[2]]);

    expect(ideaSteps(idea("status: chosen\n"), criteria, [])[0]).toMatch(/^Construa o protótipo/);
    expect(ideaSteps(idea("status: prototype\n"), criteria, [])).toEqual([]);
  });

  it("lists one cycle step per open task of a game", () => {
    const slot: Slot = { slot: "09-test", universeId: 1, placeId: 2, status: "building", game: "Test", gameKey: "test", since: null } as Slot;
    const state = parseGameState("## Tarefas\n\n- [x] Done\n- [ ] First task\n- [ ] Second task\n");
    const result = decide(slot, state, null, rules);
    expect(result.steps).toHaveLength(2);
    expect(result.prompt).toBe(result.steps[0]);
    expect(result.steps[0]).toMatch(/First task/);
    expect(result.steps[1]).toMatch(/Second task/);
  });
});
