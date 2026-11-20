import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { parseRoute } from "./App";
import { asCoreError, errorKey, type Notice } from "./core";
import { isMessageKey, translate } from "./i18n";
import { noticeKey } from "./pages/Notifications";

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

describe("notices", () => {
  it("every kind the server sends has its text in the app, with its values filled in", () => {
    const kinds: Pick<Notice, "kind" | "params">[] = [
      { kind: "approval", params: { action: "publish" } },
      { kind: "approval", params: { action: "products" } },
      { kind: "published", params: { version: "24", live: false } },
      { kind: "published", params: { version: "24", live: true } },
      { kind: "errors_rising", params: { game: "Fish", errors: 20, sessions: 50, day: "2026-11-20", rate: "0.40", usual: "0.02" } },
      { kind: "retention_falling", params: { game: "Fish", d1: "10%", average: "35%", day: "2026-11-20" } },
      { kind: "no_data", params: { game: "Fish", hours: 8 } },
      { kind: "version_worse", params: { game: "Fish", version: 24, previous: 23, reason: "errors per session went from 0.01 to 0.3" } },
      { kind: "rolled_back", params: { game: "Fish", version: 24, previous: 23, reason: "errors per session went from 0.01 to 0.3" } },
    ];
    for (const n of kinds) {
      const key = noticeKey(n);
      expect(isMessageKey(`${key}.title`), key).toBe(true);
      expect(isMessageKey(`${key}.body`), key).toBe(true);
    }
    const body = translate("pt", "notice.errors_rising.body" as never, { errors: 20, sessions: 50, day: "2026-11-20", rate: "0.40", usual: "0.02" });
    expect(body).toBe("20 erros de script em 50 sessões em 2026-11-20 (0.40 por sessão; o normal é 0.02).");
    expect(noticeKey({ kind: "published", params: { live: true } })).toBe("notice.published_live");
  });
});
