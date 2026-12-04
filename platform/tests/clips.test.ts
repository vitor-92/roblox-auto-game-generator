import { mkdtemp, rm, truncate, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Creator, TikTokPost } from "../shared/clips.js";
import { validateEdit } from "../server/clip-media.js";
import { connectObs } from "../server/clip-capture.js";
import { access, connect, postStatus, upload, validateCreator } from "../server/tiktok.js";

const post: TikTokPost = {
  due: 0, account: "test-account", caption: "Um peixe raro", privacy: "SELF_ONLY",
  comments: false, duet: false, stitch: false, ownBrand: true, branded: false, state: "sending",
};

const creator: Creator = {
  creator_username: "tester", creator_nickname: "Tester", privacy_level_options: ["SELF_ONLY"],
  comment_disabled: true, duet_disabled: false, stitch_disabled: false, max_video_post_duration_sec: 30,
};

afterEach(() => {
  vi.unstubAllGlobals();
  vi.unstubAllEnvs();
});

describe("TikTok clips", () => {
  it("starts and stops recording through the same authenticated OBS socket", async () => {
    const operations: string[] = [];
    let sockets = 0;
    class FakeObsSocket extends EventTarget {
      static OPEN = 1;
      readyState = 1;
      constructor() {
        super();
        sockets += 1;
        queueMicrotask(() => this.reply({ op: 0, d: { authentication: { salt: "salt", challenge: "challenge" } } }));
      }
      reply(value: object) {
        this.dispatchEvent(new MessageEvent("message", { data: JSON.stringify(value) }));
      }
      send(raw: string) {
        const { op, d } = JSON.parse(raw);
        if (op === 1) {
          operations.push("Identify");
          queueMicrotask(() => this.reply({ op: 2 }));
          return;
        }
        operations.push(d.requestType);
        queueMicrotask(() => this.reply({ op: 7, d: {
          requestId: d.requestId, requestStatus: { result: true },
          responseData: d.requestType === "StopRecord" ? { outputPath: "gameplay.mp4" } : {},
        } }));
      }
      close() {
        this.readyState = 3;
        this.dispatchEvent(new Event("close"));
      }
    }
    vi.stubGlobal("WebSocket", FakeObsSocket);
    const obs = await connectObs("fixture");
    await obs.request("StartRecord");
    expect(await obs.request("StopRecord")).toEqual({ outputPath: "gameplay.mp4" });
    obs.close();
    expect(sockets).toBe(1);
    expect(operations).toEqual(["Identify", "StartRecord", "StopRecord"]);
  });

  it("validates bounded seconds and rejects an impact at the end of a cut", () => {
    const edit = { start: 1, end: 7, impact: 5, caption: "", hook: "O que aconteceu?", template: "surprise" };
    expect(validateEdit(edit, 9)).toEqual(edit);
    expect(() => validateEdit({ ...edit, impact: 7 }, 9)).toThrow();
    expect(() => validateEdit({ ...edit, end: 10 }, 9)).toThrow();
  });

  it("preserves supported framing and sound preferences without accepting arbitrary render instructions", () => {
    const edit = { start: 0, end: 6, impact: 4, caption: "", hook: "", template: "challenge", aspect: "1:1", sound: false };
    expect(validateEdit(edit, 6)).toEqual(edit);
    expect(() => validateEdit({ ...edit, aspect: "4:3" }, 6)).toThrow();
    expect(() => validateEdit({ ...edit, sound: "false" }, 6)).toThrow();
  });

  it("uses the creator's privacy, duration, and interaction restrictions", () => {
    expect(() => validateCreator(creator, post, 20)).not.toThrow();
    expect(() => validateCreator(creator, { ...post, privacy: "PUBLIC_TO_EVERYONE" }, 20)).toThrow();
    expect(() => validateCreator(creator, { ...post, branded: true }, 20)).toThrow();
    expect(() => validateCreator(creator, { ...post, comments: true }, 20)).toThrow();
    expect(() => validateCreator(creator, post, 31)).toThrow();
  });

  it("stores the OAuth token, initializes Direct Post and sends sequential byte ranges", async () => {
    const directory = await mkdtemp(join(tmpdir(), "autogaming-tiktok-test-"));
    const tokenPath = join(directory, "token.json");
    const file = join(directory, "video.mp4");
    const chunk = 16 * 1024 * 1024;
    const size = chunk * 2 + 100;
    const api = "https://open.tiktokapis.com";
    const uploadUrl = "https://open-upload.tiktokapis.com/video/?upload_id=test";
    const received: string[] = [];
    const initialized = vi.fn();
    const fakeFetch = vi.fn(async (url: string | URL, init?: RequestInit) => {
      switch (String(url)) {
        case `${api}/v2/oauth/token/`:
          expect(new URLSearchParams(String(init?.body)).get("code_verifier")).toBe("test-verifier");
          expect(new Headers(init?.headers).get("content-type")).toBe("application/x-www-form-urlencoded");
          return Response.json({
            access_token: "mock-access", refresh_token: "mock-refresh", open_id: post.account,
            scope: "video.publish", expires_in: 3600,
          });
        case `${api}/v2/post/publish/video/init/`:
          expect(init?.headers).toHaveProperty("authorization", "Bearer mock-access");
          expect(JSON.parse(init?.body as string)).toMatchObject({
            post_info: { title: post.caption, privacy_level: "SELF_ONLY", disable_comment: true, brand_organic_toggle: true },
            source_info: { source: "FILE_UPLOAD", video_size: size, chunk_size: chunk, total_chunk_count: 2 },
          });
          return Response.json({ data: { publish_id: "post-1", upload_url: uploadUrl }, error: { code: "ok" } });
        case uploadUrl: {
          expect(initialized).toHaveBeenCalledWith("post-1");
          expect(init?.method).toBe("PUT");
          const headers = new Headers(init?.headers);
          received.push(headers.get("content-range")!);
          expect((init?.body as Buffer).length).toBe(received.length === 1 ? chunk : chunk + 100);
          return new Response(null, { status: received.length === 1 ? 206 : 201 });
        }
        case `${api}/v2/post/publish/status/fetch/`:
          expect(JSON.parse(init?.body as string)).toEqual({ publish_id: "post-1" });
          return Response.json({ data: { status: "PUBLISH_COMPLETE" }, error: { code: "ok" } });
        default:
          throw new Error(`Unexpected destination ${url}`);
      }
    });
    vi.stubGlobal("fetch", fakeFetch);
    vi.stubEnv("TIKTOK_CLIENT_KEY", "mock-client");
    vi.stubEnv("TIKTOK_CLIENT_SECRET", "mock-secret");
    try {
      await writeFile(file, "");
      await truncate(file, size);
      await connect(tokenPath, "test-code", "test-verifier");
      const token = await access(tokenPath);
      await upload(token, file, post, 2, initialized);
      expect(received).toEqual([`bytes 0-${chunk - 1}/${size}`, `bytes ${chunk}-${size - 1}/${size}`]);
      expect(await postStatus(token, "post-1")).toEqual({ status: "PUBLISH_COMPLETE" });
      expect(fakeFetch).toHaveBeenCalledTimes(5);
    } finally {
      await rm(directory, { recursive: true, force: true });
    }
  });
});
