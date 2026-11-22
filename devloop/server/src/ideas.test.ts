import type Anthropic from "@anthropic-ai/sdk";
import { readFileSync } from "node:fs";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { resolve } from "node:path";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { CRITERION_LABELS, evaluate, languageOf, loadCriteria, MAX_REVISIONS, medianScores, partialFields, type Scores } from "./ideas.js";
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

  it("several scorers count by the median of each criterion and the majority of each requirement", () => {
    const first = criteria.criteria[0].id;
    const strict = { ...scoresOf(1), reasons: { ...scoresOf(1).reasons, [first]: "strict" } };
    const merged = medianScores(criteria, [scoresOf(3), strict, scoresOf(2)]);
    expect(merged.scores[first]).toBe(2);
    // The sentence comes from a scorer who gave the median, not from the first one.
    expect(merged.reasons[first]).toBe(`why ${first}`);
    expect(medianScores(criteria, [scoresOf(3, { [first]: 0 }), scoresOf(3, { [first]: 4 }), scoresOf(3, { [first]: 4 })]).scores[first]).toBe(4);
    const failing = { ...scoresOf(3), requirements: { ...allTrue, original: false } };
    expect(medianScores(criteria, [failing, scoresOf(3), scoresOf(3)]).requirements.original).toBe(true);
    expect(medianScores(criteria, [failing, failing, scoresOf(3)]).requirements.original).toBe(false);
  });

  it("reads the finished and the current field of a concept still being written", () => {
    expect(partialFields("")).toEqual({});
    expect(partialFields('{"title":"Kite Cl')).toEqual({ title: "Kite Cl" });
    expect(partialFields('{"title":"Kite Clash","pitch":"Fly \\"high\\"')).toEqual({ title: "Kite Clash", pitch: 'Fly "high"' });
    // An escape cut in the middle waits for the rest; a finished empty value counts.
    expect(partialFields('{"title":"Caf\\u00e')).toEqual({ title: "Caf" });
    expect(partialFields('{"title":"Caf\\u00e9","pitch":"","coreAction":"Tap\\')).toEqual({ title: "Café", pitch: "", coreAction: "Tap" });
    expect(partialFields('{"title":"A\\nB"}')).toEqual({ title: "A\nB" });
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
    // 75 on the first pass is above the second-pass line: two more scorers, and the median counts.
    const answers: unknown[] = [idea, scoresOf(3), scoresOf(4), scoresOf(1)];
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
    const CALL = (10000 * 4 + 500 * 20) / 1_000_000;
    expect(requests).toHaveLength(4);
    expect(await manager.spentUsd()).toBeCloseTo(4 * CALL);

    // Improving it: the improver sees the old concept and the reviewer's sentences; the new scorer sees only the new concept.
    const better = { ...idea, title: "Kite Clash Duo", coreAction: "Steer, dive and pass the kite to a partner" };
    answers.push({ ...better, changes: "The partner pass is now the main action." }, scoresOf(1));
    const revised = await post(`/ideas/${made.id}/review`, { focus: "friends", language: "pt" }, me.accessToken);
    expect(revised).toMatchObject({ idea: { title: "Kite Clash Duo" }, total: 25, verdict: "discard", revisionOf: made.id, previousTotal: 75, changes: "The partner pass is now the main action." });
    expect(revised.idea.changes).toBeUndefined();
    expect(String(requests[4].system)).toContain("# Improve a game idea");
    expect(String(requests[4].messages[0].content)).toContain("why icon");
    expect(String(requests[4].messages[0].content)).toContain("Focus from the creator: friends");
    expect(String(requests[5].system)).toContain("# Blind idea score");
    expect(String(requests[5].messages[0].content)).toContain("Kite Clash Duo");
    expect(String(requests[5].messages[0].content)).not.toContain("why icon");
    expect(String(requests[5].messages[0].content)).not.toContain("partner pass is now");
    // Below the second-pass line one scorer is enough.
    expect(requests).toHaveLength(6);
    const both = (await (await fetch(base + "/ideas", { headers: { authorization: `Bearer ${me.accessToken}` } })).json()) as { ideas: { id: string; revisionOf: string | null; changes: string | null }[] };
    expect(both.ideas.find((i) => i.id === revised.id)).toMatchObject({ revisionOf: made.id, changes: "The partner pass is now the main action." });

    // A change the creator asks for reaches the improver word for word.
    answers.push({ ...better, title: "Kite Clash Space", changes: "Moved to space." }, scoresOf(1));
    const asked = await post(`/ideas/${revised.id}/review`, { change: "set it in space" }, me.accessToken);
    expect(asked).toMatchObject({ idea: { title: "Kite Clash Space" }, revisionOf: revised.id });
    expect(String(requests.at(-2)!.messages[0].content)).toContain("Change the creator asks for: set it in space");
    // Someone else's idea is not found; automatic improvements stop at their limit (changes have a larger one).
    expect((await post(`/ideas/${made.id.replace(/^./, (c: string) => (c === "0" ? "1" : "0"))}/review`, {}, me.accessToken)).error).toBe("not_found");
    let last = asked.id as string;
    for (let i = 2; i < MAX_REVISIONS; i += 1) {
      answers.push({ ...better, changes: "Again." }, scoresOf(1));
      last = (await post(`/ideas/${last}/review`, {}, me.accessToken)).id;
    }
    expect((await post(`/ideas/${last}/review`, {}, me.accessToken)).error).toBe("review_limit");
  });

  it("writes an idea live: the app follows the stage and the fields as they are written", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "ideas-live-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const idea = { title: "Kite Clash", pitch: "Fly kites, cut lines.", coreAction: "Steer and dive", firstMinute: "Launch", loop: "Rounds", comeBack: "Daily winds", social: "Teams", monetization: "Kite skins", risks: "Physics" };
    const message = (body: unknown) =>
      ({ id: "m", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason: "end_turn", content: [{ type: "text", text: JSON.stringify(body) }], usage: { input_tokens: 100, output_tokens: 50, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } }) as unknown as Anthropic.Beta.BetaMessage;
    let release!: () => void;
    const halfway = new Promise<void>((done) => (release = done));
    const manager = new SessionManager({
      db,
      bridgeFor: () => undefined,
      // Scorers are not streamed; 1 everywhere keeps it to one scorer.
      createMessage: async () => message(scoresOf(1)),
      streamMessage: async (_params, onText) => {
        const text = JSON.stringify(idea);
        onText(text.slice(0, text.indexOf("Fly") + 3));
        await halfway;
        onText(text.slice(text.indexOf("Fly") + 3));
        return message(idea);
      },
      spendCapUsd: 10,
    });
    server = createServer(app({ version: "t", db, auth, manager }));
    await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const call = async (method: string, path: string, body?: unknown, token?: string) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    await call("POST", "/auth/start", { email: "live@devloop.test" });
    const me = (await call("POST", "/auth/verify", { email: "live@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true })).body;

    const started = await call("POST", "/ideas", { theme: "kites", live: true }, me.accessToken);
    expect(started.status).toBe(202);
    const job = `/ideas/jobs/${started.body.jobId}`;
    const writing = (await call("GET", job, undefined, me.accessToken)).body;
    expect(writing).toMatchObject({ stage: "concept", partial: { title: "Kite Clash", pitch: "Fly" } });
    // A second idea while one is being written is refused at once.
    expect((await call("POST", "/ideas", { live: true }, me.accessToken)).body.error).toBe("busy");
    // Someone else cannot follow it.
    await call("POST", "/auth/start", { email: "other-live@devloop.test" });
    const other = (await call("POST", "/auth/verify", { email: "other-live@devloop.test", code: outbox.at(-1), deviceName: "PC", acceptTerms: true })).body;
    expect((await call("GET", job, undefined, other.accessToken)).status).toBe(404);

    release();
    let done = writing;
    for (let i = 0; i < 50 && done.stage !== "done"; i += 1) {
      await new Promise((r) => setTimeout(r, 20));
      done = (await call("GET", job, undefined, me.accessToken)).body;
    }
    expect(done).toMatchObject({ stage: "done", partial: {}, idea: { idea: { title: "Kite Clash" }, total: 25, verdict: "discard" } });
    expect(done.idea.costUsd).toBeUndefined();
    expect((await call("GET", "/ideas", undefined, me.accessToken)).body.ideas).toHaveLength(1);
  });
});
