import type Anthropic from "@anthropic-ai/sdk";
import { readFileSync } from "node:fs";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { resolve } from "node:path";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { CRITERION_LABELS, evaluate, languageOf, loadCriteria, type Scores } from "./ideas.js";
import { SessionManager } from "./manager.js";
import { testDb } from "./testdb.js";

const criteria = loadCriteria();
const allTrue = Object.fromEntries(criteria.requirements.map((r) => [r.id, true]));
const scoresOf = (value: number, overrides: Record<string, number> = {}): Scores => ({
  requirements: allTrue,
  scores: { ...Object.fromEntries(criteria.criteria.map((c) => [c.id, value])), ...overrides },
  reasons: Object.fromEntries(criteria.criteria.map((c) => [c.id, `why ${c.id}`])),
});

describe("idea score", () => {
  it("is the weighted total with gates and thresholds", () => {
    expect(criteria.criteria.reduce((sum, c) => sum + c.weight, 0)).toBe(100);
    expect(evaluate(criteria, scoresOf(3))).toMatchObject({ total: 75, verdict: "toy_test" });
    expect(evaluate(criteria, scoresOf(2))).toMatchObject({ total: 50, verdict: "toy_test" });
    // 2 everywhere but the core action below its gate (min 2): revise, not toy test.
    expect(evaluate(criteria, scoresOf(2, { action: 1 })).verdict).toBe("revise");
    expect(evaluate(criteria, scoresOf(1))).toMatchObject({ total: 25, verdict: "discard" });
    expect(evaluate(criteria, { ...scoresOf(3), requirements: { ...allTrue, original: false } })).toMatchObject({ verdict: "fails_requirement", failedRequirements: ["original"] });
    // Out-of-range answers are clamped, missing ones count as 0.
    expect(evaluate(criteria, scoresOf(9)).total).toBe(100);
    expect(evaluate(criteria, { ...scoresOf(3), scores: {} }).total).toBe(0);
  });

  it("every criterion has a plain label", () => {
    for (const c of criteria.criteria) expect(CRITERION_LABELS[c.id], c.id).toBeTruthy();
  });
});

describe("ideas over HTTP", () => {
  let db: Db;
  let server: Server;
  afterEach(async () => {
    await new Promise((done) => server.close(done));
    await db.close();
  });

  it("writes an idea, scores it blind and returns no criteria text", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "ideas-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const requests: Anthropic.Beta.Messages.MessageCreateParamsNonStreaming[] = [];
    const idea = { title: "Kite Clash", pitch: "Fly kites, cut lines.", coreAction: "Steer and dive", firstMinute: "Launch", loop: "Rounds", comeBack: "Daily winds", social: "Teams", monetization: "Kite skins", risks: "Physics" };
    const answers = [idea, scoresOf(3)];
    const manager = new SessionManager({
      db,
      bridgeFor: () => undefined,
      createMessage: async (params) => {
        requests.push(params);
        const body = answers.shift();
        return { id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason: "end_turn", content: [{ type: "text", text: JSON.stringify(body) }], usage: { input_tokens: 10000, output_tokens: 500, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } } as unknown as Anthropic.Beta.BetaMessage;
      },
      spendCapUsd: 10,
    });
    server = createServer(app({ version: "t", db, auth, manager }));
    await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const post = async (path: string, body: unknown, token?: string) =>
      (await fetch(base + path, { method: "POST", headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: JSON.stringify(body) })).json() as Promise<Record<string, any>>;
    await post("/auth/start", { email: "idea@devloop.test" });
    const me = await post("/auth/verify", { email: "idea@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true });

    const made = await post("/ideas", { theme: "kites", language: "pt" }, me.accessToken);
    expect(made).toMatchObject({ idea: { title: "Kite Clash" }, total: 75, verdict: "toy_test" });
    expect(made.criteria[0]).toEqual({ id: "icon", label: CRITERION_LABELS.icon, score: 3, reason: "why icon" });
    expect(made.costUsd).toBeUndefined();

    // Blind: the scorer got the concept only, and its own instructions.
    expect(String(requests[1].messages[0].content)).toContain("Kite Clash");
    expect(String(requests[1].messages[0].content)).not.toContain("Theme from the creator");
    expect(String(requests[1].system)).toContain("# Blind idea score");
    expect(String(requests[0].messages[0].content)).toContain("kites");
    // Written in the creator's language; an unknown one falls back to English.
    expect(String(requests[0].messages[0].content)).toContain("Write every field in Brazilian Portuguese.");
    expect(String(requests[1].messages[0].content)).toContain("Write the reasons in Brazilian Portuguese.");
    expect(languageOf("xx")).toBe("English");

    // No criteria or market text reaches the creator.
    const sent = JSON.stringify(made);
    const knowledge = readFileSync(resolve(import.meta.dirname, "../knowledge/CRITERIA.md"), "utf8");
    for (const line of knowledge.split("\n").filter((l) => l.trim().length > 40).slice(0, 30)) expect(sent).not.toContain(line.trim());
    expect(sent).not.toContain("ausente ou contra");

    const list = (await (await fetch(base + "/ideas", { headers: { authorization: `Bearer ${me.accessToken}` } })).json()) as { ideas: { id: string }[] };
    expect(list.ideas.map((i) => i.id)).toEqual([made.id]);
    // The idea's cost counts toward the spend cap.
    expect(await manager.spentUsd()).toBeCloseTo(2 * ((10000 * 4 + 500 * 20) / 1_000_000));
  });
});
