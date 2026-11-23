// Game page images (icon and thumbnails) made with OpenAI's image model, on
// our key. The app sends what the game is; the prompt that turns it into a
// Roblox-ready picture stays here, like every other prompt.

export type ImageKind = "icon" | "thumbnail";
export const IMAGE_KINDS: readonly ImageKind[] = ["icon", "thumbnail"];

export type ImageRequest = { model: string; prompt: string; size: string; quality: "low" | "medium" | "high" };
export type ImageUsage = { inputTokens: number; outputTokens: number };
export type ImageResult = { b64: string; usage: ImageUsage | null };
/** One call to the image model; injected so tests never reach OpenAI. */
export type GenerateImage = (request: ImageRequest) => Promise<ImageResult>;

/** Dollars per million tokens, from the environment (prices change faster than releases). */
export type ImagePrices = { inputPerM: number; outputPerM: number; fallbackUsd: number };

export const IMAGE_SIZE: Record<ImageKind, string> = {
  // Square: Roblox shows the icon at 512 x 512.
  icon: "1024x1024",
  // The widest the model makes; the app crops it to 16:9 for Roblox.
  thumbnail: "1536x1024",
};

const MAX_TEXT = 1200;

function clean(value: unknown, max: number): string {
  return typeof value === "string" ? value.replace(/\s+/g, " ").trim().slice(0, max) : "";
}

export type ImageBrief = { kind: ImageKind; title: string; about: string; scene: string };

/** Checks what the app sent; `null` when the kind is unknown or nothing describes the game. */
export function readBrief(raw: Record<string, unknown>): ImageBrief | null {
  const kind = raw.kind;
  if (typeof kind !== "string" || !(IMAGE_KINDS as readonly string[]).includes(kind)) return null;
  const brief = { kind: kind as ImageKind, title: clean(raw.title, 80), about: clean(raw.about, MAX_TEXT), scene: clean(raw.scene, 500) };
  return brief.title || brief.about || brief.scene ? brief : null;
}

/** The prompt for the image model. */
export function imagePrompt(brief: ImageBrief): string {
  const what = [brief.title && `Game: ${brief.title}.`, brief.about && `What it is: ${brief.about}`, brief.scene && `The creator asks for: ${brief.scene}`].filter(Boolean).join("\n");
  const frame =
    brief.kind === "icon"
      ? "A square game icon for a Roblox experience. One clear subject, centered, big and readable at 150 pixels, bold shapes, strong contrast, a simple bright background. No text, no letters, no logos, no borders."
      : "A wide promotional thumbnail for a Roblox experience: a lively scene of the game being played, blocky Roblox-style characters having fun, the main action clear at a glance, saturated colors, cinematic lighting. Keep the important things in the middle, away from the edges. No text, no letters, no logos, no user interface.";
  return [
    frame,
    what,
    "Style: polished 3D render in the look of popular Roblox games, friendly for all ages.",
    "Never show real people, brands, copyrighted characters, Robux or money symbols, weapons aimed at the viewer, blood, or anything scary for children.",
  ].join("\n");
}

/**
 * What Codex is told when the image is made on the creator's own ChatGPT plan:
 * the same picture, through Codex's built-in image tool, one call, nothing else.
 */
export function codexImagePrompt(brief: ImageBrief): string {
  const shape = brief.kind === "icon" ? "Square (1:1)." : "Landscape (3:2).";
  return [
    "Call the image_gen tool exactly once to make the picture below, then reply with one word: DONE. Do not write code, do not save or move files, do not use any other tool.",
    shape,
    imagePrompt(brief),
  ].join("\n");
}

export function imageCost(usage: ImageUsage | null, prices: ImagePrices): number {
  if (!usage) return prices.fallbackUsd;
  return (usage.inputTokens * prices.inputPerM + usage.outputTokens * prices.outputPerM) / 1_000_000;
}

export function imagePrices(env: Record<string, string | undefined>): ImagePrices {
  const number = (name: string, fallback: number) => {
    const value = Number(env[name]);
    return Number.isFinite(value) && value > 0 ? value : fallback;
  };
  return {
    inputPerM: number("DEVLOOP_IMAGE_INPUT_USD_PER_M", 5),
    outputPerM: number("DEVLOOP_IMAGE_OUTPUT_USD_PER_M", 30),
    // A medium 1536 x 1024 image is about 1,600 output tokens.
    fallbackUsd: number("DEVLOOP_IMAGE_FALLBACK_USD", 0.06),
  };
}

type OpenAiAnswer = { data?: { b64_json?: string }[]; usage?: { input_tokens?: number; output_tokens?: number }; error?: { message?: string } };

/** The real call, with our key from the environment. */
export function openAiImages(apiKey: string, fetcher: typeof fetch = fetch): GenerateImage {
  return async (request) => {
    const response = await fetcher("https://api.openai.com/v1/images/generations", {
      method: "POST",
      headers: { authorization: `Bearer ${apiKey}`, "content-type": "application/json" },
      body: JSON.stringify({ model: request.model, prompt: request.prompt, size: request.size, quality: request.quality, n: 1 }),
      signal: AbortSignal.timeout(180_000),
    });
    const answer = (await response.json().catch(() => ({}))) as OpenAiAnswer;
    if (!response.ok) {
      const message = answer.error?.message ?? "";
      const refused = response.status === 400 && /safety|moderation|policy/i.test(message);
      // Our OpenAI account is out of credit or over its limit: not the creator's fault.
      const unavailable = response.status === 401 || response.status === 403 || (response.status === 429 && /quota|credits|billing/i.test(message));
      throw Object.assign(new Error(message || `image model answered ${response.status}`), { refused, unavailable });
    }
    const b64 = answer.data?.[0]?.b64_json;
    if (!b64) throw new Error("the image model returned no image");
    const usage = answer.usage ? { inputTokens: answer.usage.input_tokens ?? 0, outputTokens: answer.usage.output_tokens ?? 0 } : null;
    return { b64, usage };
  };
}
