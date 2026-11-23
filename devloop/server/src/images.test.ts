import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { codexImagePrompt, imageCost, imagePrices, imagePrompt, openAiImages, readBrief, type ImageRequest } from "./images.js";
import { SessionManager } from "./manager.js";
import { testDb } from "./testdb.js";

describe("image brief and prompt", () => {
  it("needs a known kind and something about the game", () => {
    expect(readBrief({ kind: "banner", title: "x" })).toBeNull();
    expect(readBrief({ kind: "icon" })).toBeNull();
    expect(readBrief({ kind: "icon", title: "  Pet   Bakery ", about: 5 })).toEqual({ kind: "icon", title: "Pet Bakery", about: "", scene: "" });
    expect(readBrief({ kind: "thumbnail", about: "x".repeat(5000) })!.about).toHaveLength(1200);
  });

  it("frames each kind for Roblox and keeps the safety rules", () => {
    const icon = imagePrompt({ kind: "icon", title: "Pet Bakery Rush", about: "Pets bake cakes.", scene: "a corgi with a cake" });
    expect(icon).toContain("square game icon");
    expect(icon).toContain("Pet Bakery Rush");
    expect(icon).toContain("a corgi with a cake");
    expect(icon).toContain("No text");
    expect(imagePrompt({ kind: "thumbnail", title: "T", about: "", scene: "" })).toContain("wide promotional thumbnail");
    for (const prompt of [icon]) expect(prompt).toContain("Never show real people");
    const codex = codexImagePrompt({ kind: "thumbnail", title: "T", about: "", scene: "" });
    expect(codex).toContain("Landscape");
    expect(codex).toContain("wide promotional thumbnail");
  });

  it("prices from the tokens used, with a fallback and prices from the environment", () => {
    const prices = imagePrices({ DEVLOOP_IMAGE_OUTPUT_USD_PER_M: "40", DEVLOOP_IMAGE_INPUT_USD_PER_M: "nope" });
    expect(prices).toEqual({ inputPerM: 5, outputPerM: 40, fallbackUsd: 0.06 });
    expect(imageCost({ inputTokens: 200, outputTokens: 1000 }, prices)).toBeCloseTo(0.041);
    expect(imageCost(null, prices)).toBe(0.06);
  });

  it("calls OpenAI with the key in a header and marks refusals", async () => {
    const seen: { url: string; init: RequestInit }[] = [];
    const fake = (status: number, body: unknown) => (async (url: string, init: RequestInit) => {
      seen.push({ url, init });
      return new Response(JSON.stringify(body), { status });
    }) as unknown as typeof fetch;
    const ok = openAiImages("sk-test", fake(200, { data: [{ b64_json: "AAAA" }], usage: { input_tokens: 50, output_tokens: 1600 } }));
    const request: ImageRequest = { model: "m", prompt: "p", size: "1024x1024", quality: "medium" };
    expect(await ok(request)).toEqual({ b64: "AAAA", usage: { inputTokens: 50, outputTokens: 1600 } });
    expect((seen[0].init.headers as Record<string, string>).authorization).toBe("Bearer sk-test");
    expect(JSON.parse(String(seen[0].init.body))).toMatchObject({ model: "m", size: "1024x1024", n: 1 });
    const refused = openAiImages("sk-test", fake(400, { error: { message: "Your request was rejected by the safety system." } }));
    await expect(refused(request)).rejects.toMatchObject({ refused: true });
    const broke = openAiImages("sk-test", fake(429, { error: { message: "You have no credits remaining. Add credits to continue." } }));
    await expect(broke(request)).rejects.toMatchObject({ unavailable: true, refused: false });
  });
});

describe("images over HTTP", () => {
  let db: Db;
  let server: Server;
  afterEach(async () => {
    await new Promise((done) => server.close(done));
    await db.close();
  });

  it("makes an image, records its cost and never shows the prompt", async () => {
    db = await testDb();
    await migrate(db);
    const outbox: string[] = [];
    const auth = new Auth(db, "images-test-secret-0123456789-012345678", async (_e, code) => void outbox.push(code));
    const requests: ImageRequest[] = [];
    const manager = new SessionManager({
      db,
      bridgeFor: () => undefined,
      createMessage: null,
      generateImage: async (request) => {
        requests.push(request);
        return { b64: "iVBORw0KGgo=", usage: { inputTokens: 100, outputTokens: 1600 } };
      },
      imageModel: "gpt-image-test",
      spendCapUsd: 10,
    });
    server = createServer(app({ version: "t", db, auth, manager }));
    await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const post = async (path: string, body: unknown, token?: string) => {
      const response = await fetch(base + path, { method: "POST", headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: JSON.stringify(body) });
      return { status: response.status, body: (await response.json()) as Record<string, any> };
    };
    await post("/auth/start", { email: "img@devloop.test" });
    const me = (await post("/auth/verify", { email: "img@devloop.test", code: outbox[0], deviceName: "PC", acceptTerms: true })).body;

    expect((await post("/images", { kind: "icon", title: "Pet Bakery Rush" })).status).toBe(401);
    expect((await post("/images", { kind: "poster", title: "x" }, me.accessToken)).body.error).toBe("invalid_image");

    const made = await post("/images", { kind: "thumbnail", title: "Pet Bakery Rush", about: "Pets bake cakes against the clock." }, me.accessToken);
    expect(made.status).toBe(201);
    expect(made.body).toMatchObject({ kind: "thumbnail", size: "1536x1024", png: "iVBORw0KGgo=" });
    // Cost 0.0485, price with the 30% margin.
    expect(made.body.priceUsd).toBeCloseTo(0.063, 3);
    expect(JSON.stringify(made.body)).not.toContain("Never show");
    expect(requests[0]).toMatchObject({ model: "gpt-image-test", size: "1536x1024", quality: "medium" });
    expect(requests[0].prompt).toContain("Pets bake cakes");

    // On the creator's own ChatGPT plan: only the request for Codex, no image made here and nothing charged.
    const own = await post("/images", { kind: "icon", title: "Pet Bakery Rush", own: "codex" }, me.accessToken);
    expect(own.status).toBe(201);
    expect(own.body).toMatchObject({ kind: "icon", size: "1024x1024" });
    expect(own.body.prompt).toContain("image_gen tool exactly once");
    expect(own.body.prompt).toContain("Square");
    expect(own.body.png).toBeUndefined();
    expect(requests).toHaveLength(1);

    const [usage] = await db.query<{ kind: string; cost_usd: number; output_tokens: number }>("SELECT kind, cost_usd, output_tokens FROM usage_events");
    expect(usage).toMatchObject({ kind: "image", output_tokens: 1600 });
    expect(usage.cost_usd).toBeCloseTo(0.0485);
    expect(await manager.spentUsd()).toBeCloseTo(0.0485);
  });
});
