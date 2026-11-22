import type Anthropic from "@anthropic-ai/sdk";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { costUsd, CUT_OFF, fileLines, MAX_CUT_OFFS, MAX_RESULT_CHARS, MIN_READ_LINES, READ_MAX_CHARS, runAgent, toolResultContent, TOOLS, type CreateMessage } from "./agent.js";
import type { ToolResult } from "./bridge.js";
import { startBridge, type LiveBridge } from "./testkit.js";

type Block = Record<string, unknown>;
type Params = Anthropic.Beta.Messages.MessageCreateParamsNonStreaming;

const USAGE = { input_tokens: 1000, output_tokens: 200, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 };

function reply(stop_reason: string, content: Block[], model = "claude-opus-5-5"): Anthropic.Beta.BetaMessage {
  return { id: "msg", type: "message", role: "assistant", model, stop_reason, content, usage: USAGE } as unknown as Anthropic.Beta.BetaMessage;
}

const toolUse = (id: string, name: string, input: Block): Block => ({ type: "tool_use", id, name, input });

/** A scripted model: returns the next reply and records each request. */
function scripted(replies: Anthropic.Beta.BetaMessage[]): { create: CreateMessage; requests: Params[] } {
  const requests: Params[] = [];
  return {
    requests,
    create: async (params) => {
      requests.push(structuredClone(params));
      const next = replies.shift();
      if (!next) throw new Error("script ran out of replies");
      return next;
    },
  };
}

describe("cost", () => {
  it("prices every token kind at the answering model", () => {
    expect(costUsd("claude-opus-5-5", { input: 1_000_000, output: 0, cacheWrite: 0, cacheRead: 0 })).toBe(4);
    expect(costUsd("claude-opus-5-5", { input: 0, output: 1_000_000, cacheWrite: 1_000_000, cacheRead: 1_000_000 })).toBeCloseTo(25.2);
    expect(() => costUsd("nope", { input: 1, output: 0, cacheWrite: 0, cacheRead: 0 })).toThrow();
  });

  it("cuts long tool results before they reach the model", () => {
    const small = toolResultContent({ id: "a", ok: true, output: { text: "x".repeat(100) } });
    expect(small).toBe(JSON.stringify({ text: "x".repeat(100) }));
    const big = toolResultContent({ id: "b", ok: true, output: { text: "y".repeat(MAX_RESULT_CHARS * 3) } });
    expect(big.length).toBeLessThan(MAX_RESULT_CHARS + 200);
    expect(big).toContain("PilotBlox cut this result");
    expect(toolResultContent({ id: "c", ok: false, error: { code: "not_found", message: "no file" } })).toBe("not_found: no file");
  });

  it("gives the model only the lines it asked for, in parts when a file is long", () => {
    const file = (content: string) => ({ id: "r", ok: true as const, output: { path: "a.luau", content } });
    const out = (r: ToolResult): Record<string, unknown> => (r.ok ? r.output : r.error);
    const text = "one\ntwo\nthree\nfour\n";
    expect(out(fileLines(file(text), 1, 0))).toEqual({ path: "a.luau", content: text, total_lines: 4 });
    const numbered = Array.from({ length: 1000 }, (_, i) => `l${i + 1}`).join("\n") + "\n";
    const rows = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => `l${from + i}`).join("\n");
    expect(out(fileLines(file(numbered), 301, 200))).toEqual({ path: "a.luau", content: rows(301, 500), start_line: 301, end_line: 500, total_lines: 1000, more: "Lines 501 to 1000 are not shown; read them with start_line 501 if you need them." });
    expect(out(fileLines(file(numbered), 901, 999))).toMatchObject({ content: rows(901, 1000), end_line: 1000 });
    expect(out(fileLines(file(numbered), 901, 999)).more).toBeUndefined();
    // A tiny range grows to MIN_READ_LINES around the lines asked for.
    expect(out(fileLines(file(numbered), 500, 10))).toMatchObject({ start_line: 430, end_line: 430 + MIN_READ_LINES - 1 });
    expect(out(fileLines(file(numbered), 2, 3))).toMatchObject({ start_line: 1, end_line: MIN_READ_LINES });
    expect(out(fileLines(file(text), 2, 2))).toMatchObject({ content: "one\ntwo\nthree\nfour", start_line: 1, end_line: 4 });
    const past = fileLines(file(text), 9, 1);
    expect(past.ok).toBe(false);
    expect(out(fileLines(file(""), 5, 5))).toEqual({ path: "a.luau", content: "", total_lines: 0 });
    // Bad numbers fall back to the whole file instead of failing.
    expect(out(fileLines(file(text), -3, Number.NaN))).toMatchObject({ content: text, total_lines: 4 });

    const long = Array.from({ length: 2000 }, (_, i) => `line ${i + 1} ${"x".repeat(40)}`).join("\n");
    const first = out(fileLines(file(long), 1, 0));
    expect(String(first.content).length).toBeLessThanOrEqual(READ_MAX_CHARS);
    expect(first.start_line).toBe(1);
    expect(first.more).toContain(`start_line ${Number(first.end_line) + 1}`);
    expect(toolResultContent({ id: "r", ok: true, output: first })).not.toContain("PilotBlox cut this result");

    const failed = { id: "r", ok: false as const, error: { code: "not_found", message: "x" } };
    expect(fileLines(failed, 1, 1)).toBe(failed);
  });

  it("tools are strict and closed", () => {
    for (const tool of TOOLS) {
      expect(tool.strict).toBe(true);
      expect(tool.input_schema.additionalProperties).toBe(false);
    }
  });
});

describe("agent loop through the Rust core", () => {
  let project: string;
  let live: LiveBridge;
  const file = () => join(project, "src", "Score.luau");

  beforeAll(async () => {
    project = mkdtempSync(join(tmpdir(), "devloop-agent-"));
    mkdirSync(join(project, "src"));
    live = await startBridge(project);
  });

  afterAll(async () => {
    await live?.stop();
    rmSync(project, { recursive: true, force: true });
  });

  it("renames a function: reads, edits, finishes, and counts tokens", async () => {
    writeFileSync(file(), "local function addPoints(n)\n\treturn n + 1\nend\nreturn addPoints\n");
    const model = scripted([
      reply("tool_use", [{ type: "text", text: "Reading." }, toolUse("t1", "read_file", { path: "src/Score.luau" })]),
      reply("tool_use", [toolUse("t2", "edit_file", { path: "src/Score.luau", old_text: "addPoints", new_text: "awardPoints", replace_all: true })]),
      reply("end_turn", [{ type: "text", text: "Renamed addPoints to awardPoints." }]),
    ]);

    const run = await runAgent({ task: "Rename addPoints to awardPoints in src/Score.luau", bridge: live.bridge, createMessage: model.create });

    expect(run.outcome).toBe("done");
    expect(run.iterations).toBe(3);
    expect(run.toolCalls).toEqual([
      { name: "read_file", ok: true },
      { name: "edit_file", ok: true },
    ]);
    expect(readFileSync(file(), "utf8")).toBe("local function awardPoints(n)\n\treturn n + 1\nend\nreturn awardPoints\n");
    expect(run.tokens).toEqual({ input: 3000, output: 600, cacheWrite: 0, cacheRead: 0 });
    expect(run.costUsd).toBeCloseTo((3000 * 4 + 600 * 20) / 1_000_000);
    expect(run.finalText).toBe("Renamed addPoints to awardPoints.");

    // The second request carried the file content back as a tool result,
    // in one user message right after the assistant turn.
    const second = model.requests[1];
    const last = second.messages[second.messages.length - 1];
    expect(last.role).toBe("user");
    const result = (last.content as unknown as Block[])[0];
    expect(result).toMatchObject({ type: "tool_result", tool_use_id: "t1", is_error: false });
    expect(String(result.content)).toContain("local function addPoints(n)");
    // Request shape: our model, explicit effort, caching and refusal fallback.
    expect(second).toMatchObject({ model: "claude-opus-5-5", output_config: { effort: "medium" }, fallbacks: "default" });
  });

  it("passes core refusals back to the model as errors", async () => {
    const model = scripted([
      reply("tool_use", [toolUse("t1", "read_file", { path: "../outside.txt" }), toolUse("t2", "run_shell", { command: "rm -rf src" })]),
      reply("end_turn", [{ type: "text", text: "Could not do it." }]),
    ]);
    const run = await runAgent({ task: "x", bridge: live.bridge, createMessage: model.create });
    expect(run.toolCalls).toEqual([
      { name: "read_file", ok: false, code: "invalid_path" },
      { name: "run_shell", ok: false, code: "unknown_tool" },
    ]);
    const results = model.requests[1].messages.at(-1)?.content as unknown as Block[];
    expect(results.map((r) => r.is_error)).toEqual([true, true]);
  });

  it("stops on budget, iteration cap, max_tokens and refusal", async () => {
    const loop = () => reply("tool_use", [toolUse("t", "read_file", { path: "src/Score.luau" })]);

    const capped = await runAgent({ task: "x", bridge: live.bridge, createMessage: scripted([loop(), loop(), loop()]).create, maxIterations: 2 });
    expect(capped).toMatchObject({ outcome: "max_iterations", iterations: 2 });

    const broke = await runAgent({ task: "x", bridge: live.bridge, createMessage: scripted([loop(), loop()]).create, budgetUsd: 0.001 });
    expect(broke).toMatchObject({ outcome: "budget", iterations: 1 });

    // A reply cut off at the output limit is dropped and asked again in smaller steps, a couple of times.
    const cut = () => reply("max_tokens", [{ type: "text", text: "half a fi" }]);
    const recovered = scripted([cut(), reply("tool_use", [toolUse("w1", "write_file", { path: "src/Small.luau", content: "return 1\n" })]), reply("end_turn", [{ type: "text", text: "Done in small steps." }])]);
    const again = await runAgent({ task: "x", bridge: live.bridge, createMessage: recovered.create });
    expect(again).toMatchObject({ outcome: "done", cutOffs: 1, finalText: "Done in small steps." });
    const second = recovered.requests[1].messages;
    expect(second.at(-1)).toEqual({ role: "user", content: [{ type: "text", text: CUT_OFF }] });
    expect(JSON.stringify(second)).not.toContain("half a fi");
    const long = await runAgent({ task: "x", bridge: live.bridge, createMessage: scripted(Array.from({ length: MAX_CUT_OFFS + 1 }, cut)).create });
    expect(long).toMatchObject({ outcome: "max_tokens", cutOffs: MAX_CUT_OFFS, iterations: MAX_CUT_OFFS + 1 });

    const refused = await runAgent({ task: "x", bridge: live.bridge, createMessage: scripted([reply("refusal", [])]).create });
    expect(refused.outcome).toBe("refusal");
  });

  it("asks the model to wrap up once, near the end of the budget, so the cycle can finish", async () => {
    // US$ 0.008 a turn: the third turn crosses 75% of US$ 0.03.
    const loop = (i: number) => reply("tool_use", [toolUse(`w${i}`, "read_file", { path: "src/Score.luau" })]);
    const script = scripted([loop(1), loop(2), loop(3), reply("end_turn", [{ type: "text", text: "Wrapped up." }])]);
    const run = await runAgent({ task: "x", bridge: live.bridge, createMessage: script.create, budgetUsd: 0.03 });
    expect(run.outcome).toBe("done");
    expect(run.wrapUp).toBe(true);
    const notices = script.requests.map((r) => JSON.stringify(r.messages.at(-1)).includes("close to its limit"));
    expect(notices).toEqual([false, false, false, true]);
    // Sent once: only the message after the third turn carries it.
    const last = script.requests.at(-1)!.messages;
    expect(last.filter((m) => JSON.stringify(m).includes("close to its limit"))).toHaveLength(1);

    // Two turns before the turn limit too.
    const near = scripted([loop(5), loop(6), reply("end_turn", [{ type: "text", text: "ok" }])]);
    await runAgent({ task: "x", bridge: live.bridge, createMessage: near.create, maxIterations: 3 });
    expect(JSON.stringify(near.requests[1].messages.at(-1))).toContain("close to its limit");
  });

  it("prices a turn served by a fallback model at that model's rate", async () => {
    const model = scripted([reply("end_turn", [{ type: "text", text: "ok" }], "claude-opus-4-8")]);
    const run = await runAgent({ task: "x", bridge: live.bridge, createMessage: model.create });
    expect(run.models).toEqual(["claude-opus-4-8"]);
    expect(run.costUsd).toBeCloseTo((1000 * 5 + 200 * 25) / 1_000_000);
  });
  it("uses the new file tools through the Rust core", async () => {
    const model = scripted([
      reply("tool_use", [toolUse("s1", "search_text", { query: "awardPoints", path: "", max_results: 10 })]),
      reply("tool_use", [toolUse("w1", "write_file", { path: "src/Bonus.luau", content: "return 10\n" }), toolUse("l1", "list_dir", { path: "src" })]),
      reply("end_turn", [{ type: "text", text: "done" }]),
    ]);
    const run = await runAgent({ task: "x", bridge: live.bridge, createMessage: model.create });
    expect(run.toolCalls).toEqual([
      { name: "search_text", ok: true },
      { name: "write_file", ok: true },
      { name: "list_dir", ok: true },
    ]);
    expect(readFileSync(join(project, "src", "Bonus.luau"), "utf8")).toBe("return 10\n");
    const listing = (model.requests[2].messages.at(-1)?.content as unknown as Block[])[1];
    expect(String(listing.content)).toContain("Bonus.luau");
  });

  it("reads whole files by default: no range fields, no range hint, the app's reply as it is", async () => {
    writeFileSync(join(project, "src", "Short.luau"), "return 1\n");
    const model = scripted([reply("tool_use", [toolUse("r0", "read_file", { path: "src/Short.luau" })]), reply("end_turn", [{ type: "text", text: "done" }])]);
    await runAgent({ task: "x", bridge: live.bridge, createMessage: model.create });
    const readTool = model.requests[0].tools?.find((t) => "name" in t && t.name === "read_file") as Anthropic.Beta.BetaTool;
    expect(Object.keys(readTool.input_schema.properties ?? {})).toEqual(["path"]);
    expect(JSON.stringify(model.requests[0].system)).not.toContain("generous range");
    const result = (model.requests[1].messages.at(-1)?.content as unknown as Block[])[0];
    expect(JSON.parse(String(result.content))).toEqual({ path: "src/Short.luau", content: "return 1\n" });
  });

  it("reads a range of lines through the core, which only ever gets the path", async () => {
    writeFileSync(join(project, "src", "Long.luau"), Array.from({ length: 400 }, (_, i) => `v${i + 1} = ${i + 1}`).join("\n"));
    const model = scripted([
      reply("tool_use", [toolUse("r1", "read_file", { path: "src/Long.luau", start_line: 201, line_count: 150 })]),
      reply("end_turn", [{ type: "text", text: "done" }]),
    ]);
    const run = await runAgent({ task: "x", bridge: live.bridge, createMessage: model.create, readRanges: true });
    const readTool = (params: Params) => params.tools?.find((t) => "name" in t && t.name === "read_file") as Anthropic.Beta.BetaTool;
    expect(Object.keys(readTool(model.requests[0]).input_schema.properties ?? {})).toEqual(["path", "start_line", "line_count"]);
    expect(JSON.stringify(model.requests[0].system)).toContain("generous range");
    expect(run.toolCalls).toEqual([{ name: "read_file", ok: true }]);
    const result = (model.requests[1].messages.at(-1)?.content as unknown as Block[])[0];
    const output = JSON.parse(String(result.content));
    expect(output).toMatchObject({ path: "src/Long.luau", start_line: 201, end_line: 350, total_lines: 400, more: "Lines 351 to 400 are not shown; read them with start_line 351 if you need them." });
    expect(output.content.split("\n")[0]).toBe("v201 = 201");
  });
});

describe("approval tools", () => {
  it("wait up to 16 minutes for the creator; other tools use the default", async () => {
    const timeouts: (number | undefined)[] = [];
    const bridge = {
      call: async (_tool: string, _input: Record<string, unknown>, timeoutMs?: number) => {
        timeouts.push(timeoutMs);
        return { id: "x", ok: false as const, error: { code: "declined", message: "the creator declined this action" } };
      },
    };
    const model = scripted([
      reply("tool_use", [toolUse("p", "publish_place", { live: false, reason: "new fish" }), toolUse("g", "git_status", {})]),
      reply("end_turn", [{ type: "text", text: "ok" }]),
    ]);
    const run = await runAgent({ task: "x", bridge, createMessage: model.create });
    expect(timeouts).toEqual([16 * 60 * 1000, undefined]);
    expect(run.toolCalls[0]).toEqual({ name: "publish_place", ok: false, code: "declined" });
  });
});