import { resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { describe, expect, it } from "vitest";
import { health, shortCommit } from "./health.js";

const tool = (await import(pathToFileURL(resolve(import.meta.dirname, "../../tools/version.mjs")).href)) as {
  versions: () => [string, string | null][];
  current: () => string;
  next: (version: string, kind?: string) => string;
};

describe("version", () => {
  it("is the same in every file that holds it", () => {
    // Cargo.toml, Cargo.lock, tauri.conf.json (what the updater compares) and the three packages.
    const found = tool.versions();
    expect(found.length).toBe(14); // 1 + 1 + 3 packages x 2 + 6 crates in Cargo.lock
    expect(() => tool.current()).not.toThrow();
  });

  it("bumps by semver and only forward", () => {
    expect(tool.next("0.1.9")).toBe("0.1.10");
    expect(tool.next("0.1.9", "minor")).toBe("0.2.0");
    expect(tool.next("0.9.3", "major")).toBe("1.0.0");
    expect(tool.next("0.1.9", "0.3.0")).toBe("0.3.0");
    expect(() => tool.next("0.1.9", "0.1.9")).toThrow(/not newer/);
    expect(() => tool.next("0.1.9", "1.0")).toThrow();
  });

  it("the health check names the deployed commit, short, and nothing else", () => {
    expect(shortCommit("0D04F18ABCDEF0123456789")).toBe("0d04f18");
    expect(shortCommit("not a hash")).toBeUndefined();
    expect(health("1.2.3", "ok", "0d04f18")).toEqual({ status: "ok", service: "pilotblox-server", version: "1.2.3", commit: "0d04f18", database: "ok" });
    expect(health("1.2.3", "ok", undefined)).not.toHaveProperty("commit");
  });
});
