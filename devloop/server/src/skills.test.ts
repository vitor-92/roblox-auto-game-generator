import { readdirSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { SYSTEM, TOOLS } from "./agent.js";
import { loadSkill, marketAge, SESSION_KINDS, sessionKind, SKILLS_DIR } from "./skills.js";

const ROOT = resolve(import.meta.dirname, "../../..");
const KNOWLEDGE = resolve(import.meta.dirname, "../knowledge");
const text = (path: string) => readFileSync(path, "utf8").replaceAll("\r\n", "\n");

describe("skills", () => {
  it("every kind of session has its own instructions over the shared rules", () => {
    const heads = new Set<string>();
    for (const kind of SESSION_KINDS) {
      const skill = loadSkill(kind);
      heads.add(skill.split("\n")[0]);
      // Scope, approvals and the final reply apply to every run.
      expect(skill, kind).toContain("# Rules for every run");
      expect(skill, kind).toContain("decline_request");
      expect(skill, kind).toContain("## Things you never do on your own");
    }
    expect(heads.size).toBe(SESSION_KINDS.length);
    // Runs that write game code get the craft notes; the others do not pay for them.
    for (const kind of ["cycle", "first_build", "fix"] as const) expect(loadSkill(kind)).toContain("# Roblox craft notes");
    for (const kind of ["launch_prepare", "analysis"] as const) expect(loadSkill(kind)).not.toContain("# Roblox craft notes");
  });

  it("every run that writes code keeps the roadmap moving", () => {
    // Window Mail, 2026-11-22: a step rewritten into "play it in Studio" stayed open run after run,
    // work done on the side was never ticked, and a request in another language translated the list.
    for (const kind of ["cycle", "first_build", "fix"] as const) {
      const skill = loadSkill(kind);
      expect(skill, kind).toContain("go through every item that is not done");
      expect(skill, kind).toContain("Playing the game is not part of any step except the play test");
      expect(skill, kind).toContain("rewrite that item's detail to what is still missing");
      expect(skill, kind).toContain("never translate the ones already there");
    }
  });

  it("anything that is not a known kind is a plain cycle", () => {
    expect(sessionKind("fix")).toBe("fix");
    for (const raw of [undefined, null, "", "FIX", "idea-new", 3, { kind: "fix" }]) expect(sessionKind(raw)).toBe("cycle");
  });

  it("the instructions only name tools the agent has", () => {
    const tools = new Set(TOOLS.map((tool) => tool.name));
    const named = new Set<string>();
    const all = [SYSTEM, ...readdirSync(SKILLS_DIR).map((name) => text(resolve(SKILLS_DIR, name))), text(resolve(KNOWLEDGE, "ROBLOX_CRAFT.md"))].join("\n");
    for (const match of all.matchAll(/`([a-z]+_[a-z_]+)`/g)) named.add(match[1]);
    const known = (name: string) => tools.has(name) || /^[a-z]+_(case|minute|action|reward|spent|bought|streak|played|v1)$/.test(name) || name === "snake_case" || name.startsWith("fishquest_");
    expect([...named].filter((name) => !known(name))).toEqual([]);
    // And the tools a kind depends on exist.
    for (const tool of ["run_checks", "game_metrics", "studio_state", "studio_play", "studio_output", "cloud_test", "decline_request", "search_text", "list_dir"]) expect(tools.has(tool), tool).toBe(true);
  });

  it("market notes go stale after 30 days", () => {
    const { updated } = marketAge();
    expect(updated).toMatch(/^\d{4}-\d{2}-\d{2}$/);
    const at = (days: number) => new Date(Date.parse(`${updated}T00:00:00Z`) + days * 86_400_000);
    expect(marketAge(at(30))).toMatchObject({ days: 30, stale: false });
    expect(marketAge(at(31))).toMatchObject({ days: 31, stale: true });
  });

  it("the server's criteria and market notes are the portfolio's, word for word", () => {
    // Copies: the portfolio's files are the source. A change there must be copied here (and the reverse), or ideas are scored by stale rules.
    const pairs: [string, string][] = [
      ["portfolio/CRITERIA.md", "CRITERIA.md"],
      ["portfolio/MARKET.md", "MARKET.md"],
      ["portfolio/criteria.json", "criteria.json"],
      ["portfolio/BLIND_SCORING.md", "BLIND_SCORING.md"],
      ["portfolio/ideas/TEMPLATE.md", "IDEA_TEMPLATE.md"],
      ["platform/rules.json", "rules.json"],
    ];
    for (const [source, copy] of pairs) expect(text(resolve(KNOWLEDGE, copy)), `${copy} differs from ${source}: copy the newer one over the other`).toBe(text(resolve(ROOT, source)));
  });
});
