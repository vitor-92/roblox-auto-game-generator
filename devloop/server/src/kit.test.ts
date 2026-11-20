import { spawnSync } from "node:child_process";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import type { ToolName, ToolResult } from "./bridge.js";
import { installTelemetry, TELEMETRY_FOLDER, telemetryKit } from "./kit.js";

const URL = "https://devloop.example/ingest";

describe("telemetry kit", () => {
  it("fills in the server's address and puts the files under src/server/PilotBlox", () => {
    const files = telemetryKit(URL);
    expect(files.map((f) => f.path)).toEqual([`${TELEMETRY_FOLDER}/Core.luau`, `${TELEMETRY_FOLDER}/Telemetry.luau`, `${TELEMETRY_FOLDER}/Start.server.luau`]);
    const start = files.find((f) => f.path.endsWith("Start.server.luau"))!.content;
    expect(start).toContain(`local URL = "${URL}"`);
    expect(files.some((f) => f.content.includes("{{"))).toBe(false);
    // The token never goes into the files.
    expect(files.some((f) => /dlt_[A-Za-z0-9_-]{20,}/.test(f.content))).toBe(false);
    expect(() => telemetryKit('https://x"; os.exit()')).toThrow();
  });

  it("installs file by file in the right game and commits once", async () => {
    const calls: { tool: ToolName; input: Record<string, unknown> }[] = [];
    const bridge = {
      call: async (tool: ToolName, input: Record<string, unknown>): Promise<ToolResult> => {
        calls.push({ tool, input });
        if (tool === "git_commit") return { id: "x", ok: true, output: { commit: { short_id: "abc1234" } } };
        return { id: "x", ok: true, output: {} };
      },
    };
    const result = await installTelemetry(bridge, "b".repeat(32), URL);
    expect(result).toEqual({ ok: true, files: telemetryKit(URL).map((f) => f.path), commit: "abc1234" });
    expect(calls.map((c) => c.tool)).toEqual(["select_project", "write_file", "write_file", "write_file", "git_commit"]);
    expect(calls[0].input).toEqual({ projectId: "b".repeat(32) });

    const refused = await installTelemetry({ call: async () => ({ id: "x", ok: false, error: { code: "unknown_project", message: "no" } }) }, "c".repeat(32), URL);
    expect(refused).toMatchObject({ ok: false, code: "unknown_project" });
  });

  it("the Luau rules pass under lune (when lune is installed)", () => {
    const run = spawnSync("lune", ["run", "kit/telemetry/core.spec"], { cwd: resolve(import.meta.dirname, ".."), encoding: "utf8" });
    if (run.error) return; // lune not on this machine (e.g. the server container)
    expect(run.stdout + run.stderr).toContain("all checks passed");
    expect(run.status).toBe(0);
  });
});
