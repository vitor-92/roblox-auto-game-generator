import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { parseRoute } from "./App";
import { asCoreError, errorKey } from "./core";

// Principle 1 of DESKTOP.md: nothing of value in the app. A cheap tripwire
// against copying our skills, criteria, market notes or prompts into the
// client.
describe("app source", () => {
  const FORBIDDEN = [/CRITERIA\.md/, /MARKET\.md/, /BLIND_SCORING/, /SKILL\.md/, /\/cycle\b/, /\/idea-new\b/, /\/idea-review\b/, /Prompt para o Claude/i];

  function files(dir: string): string[] {
    return readdirSync(dir).flatMap((name) => {
      const path = join(dir, name);
      return statSync(path).isDirectory() ? files(path) : [path];
    });
  }

  it("does not mention our skills, criteria, market files or prompts", () => {
    const self = join("src", "source.test.ts");
    for (const path of files("src")) {
      if (path.endsWith(self)) continue;
      const text = readFileSync(path, "utf8");
      for (const pattern of FORBIDDEN) expect(`${path}: ${pattern.test(text)}`).toBe(`${path}: false`);
    }
  });
});

describe("routes", () => {
  it("parses project paths with any characters", () => {
    const path = "C:\\Users\\Ana Maria\\games\\fish #1";
    expect(parseRoute(`#/project/${encodeURIComponent(path)}`)).toEqual({ page: "project", path });
    expect(parseRoute("#/key")).toEqual({ page: "key" });
    expect(parseRoute("#/account")).toEqual({ page: "account" });
    expect(parseRoute("#/ideas")).toEqual({ page: "ideas" });
    expect(parseRoute(`#/dashboard/${encodeURIComponent(path)}`)).toEqual({ page: "dashboard", path });
    expect(parseRoute("")).toEqual({ page: "projects" });
    expect(parseRoute("#/project/%E0%A4%A")).toEqual({ page: "projects" });
  });
});

describe("core errors", () => {
  it("maps core codes to messages and anything else to unknown", () => {
    expect(errorKey(asCoreError({ code: "not_listed", message: "x" }))).toBe("error.not_listed");
    expect(errorKey(asCoreError({ code: "brand_new_code", message: "x" }))).toBe("error.unknown");
    expect(asCoreError(new Error("boom"))).toEqual({ code: "unknown", message: "boom" });
    expect(asCoreError("plain")).toEqual({ code: "unknown", message: "plain" });
  });
});
