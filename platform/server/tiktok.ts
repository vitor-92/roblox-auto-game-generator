import { createCipheriv, createDecipheriv, createHash, randomBytes } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import { open, stat } from "node:fs/promises";
import type { Creator, TikTokPost } from "../shared/clips.js";
import { join } from "node:path";
import { clipRoot, saveJson } from "./clip-store.js";

const api = "https://open.tiktokapis.com";
const redirectUri = process.env.PILOTBLOX_CLIPS_KEY
  ? "http://127.0.0.1:4311/api/tiktok/callback"
  : "http://127.0.0.1:4310/api/tiktok/callback";

interface Token {
  access_token: string;
  refresh_token: string;
  open_id: string;
  scope: string;
  expires_in: number;
  expiresAt: number;
}

export class TikTokError extends Error {}

const settingsPath = join(clipRoot, "tiktok-settings.json");
const settingsKey = process.env.PILOTBLOX_CLIPS_KEY && /^[a-f0-9]{64}$/.test(process.env.TIKTOK_SETTINGS_KEY ?? "")
  ? Buffer.from(process.env.TIKTOK_SETTINGS_KEY!, "hex") : undefined;
delete process.env.TIKTOK_SETTINGS_KEY;

type Credentials = { client_key: string; client_secret: string };
type Settings = Credentials & { tokenSalt: string };

function readSettings(): Settings | undefined {
  if (!settingsKey || !existsSync(settingsPath)) return undefined;
  try {
    return decrypt(settingsPath, settingsKey);
  } catch {
    return undefined;
  }
}

let settings = readSettings();

export function configured() {
  if (settings) return true;
  return !existsSync(settingsPath) && Boolean(process.env.TIKTOK_CLIENT_KEY && process.env.TIKTOK_CLIENT_SECRET);
}

function credentials(): Credentials {
  if (settings) return { client_key: settings.client_key, client_secret: settings.client_secret };
  if (!configured()) throw new Error("Configure as credenciais do TikTok para continuar.");
  return { client_key: process.env.TIKTOK_CLIENT_KEY!, client_secret: process.env.TIKTOK_CLIENT_SECRET! };
}

export function saveCredentials(clientKey: unknown, clientSecret: unknown, hasPendingPosts: boolean) {
  if (!settingsKey) throw new Error("O cofre de credenciais do Windows está indisponível. Reabra o PilotBlox e tente novamente.");
  const key = typeof clientKey === "string" ? clientKey.trim() : "";
  const secret = typeof clientSecret === "string" ? clientSecret.trim() : "";
  if (!/^[!-~]{1,256}$/.test(key) || !/^[!-~]{1,256}$/.test(secret)) {
    throw new Error("Informe o Client Key e o Client Secret do TikTok sem espaços.");
  }
  if (settings?.client_key === key && settings.client_secret === secret) return false;
  if (hasPendingPosts) throw new Error("Cancele os agendamentos e aguarde os envios em andamento antes de trocar as credenciais.");
  const next = { client_key: key, client_secret: secret, tokenSalt: randomBytes(32).toString("hex") };
  encrypt(settingsPath, settingsKey, next);
  settings = next;
  return true;
}

export function authorizationUrl(state: string, verifier: string) {
  const params = new URLSearchParams({
    client_key: credentials().client_key, scope: "video.publish", redirect_uri: redirectUri, state,
    response_type: "code", code_challenge_method: "S256",
    code_challenge: createHash("sha256").update(verifier).digest("hex"),
  });
  return `https://www.tiktok.com/v2/auth/authorize/?${params}`;
}

async function exchange(params: Record<string, string>) {
  const response = await fetch(`${api}/v2/oauth/token/`, {
    // TikTok rejects the ";charset=UTF-8" suffix fetch adds to URLSearchParams bodies (invalid_request).
    method: "POST", body: new URLSearchParams({ ...credentials(), ...params }).toString(),
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    signal: AbortSignal.timeout(20_000),
  });
  const token = await response.json() as Token & { error?: string; error_description?: string };
  if (!response.ok || token.error || !token.access_token || !token.refresh_token || !token.open_id) {
    throw new TikTokError(`Autorização do TikTok indisponível (${[token.error || response.status, token.error_description].filter(Boolean).join(": ")}). Reconecte a conta.`);
  }
  if (!token.scope.split(",").includes("video.publish")) throw new TikTokError("A conta não concedeu acesso a video.publish.");
  return { ...token, expiresAt: Date.now() + token.expires_in * 1000 };
}

function encryptionKey() {
  const hash = createHash("sha256").update(credentials().client_secret);
  if (settings) hash.update("\0").update(settings.tokenSalt);
  return hash.digest();
}

function decrypt(path: string, key: Buffer) {
  const { iv, tag, encrypted } = JSON.parse(readFileSync(path, "utf8"));
  const decipher = createDecipheriv("aes-256-gcm", key, Buffer.from(iv, "hex"));
  decipher.setAuthTag(Buffer.from(tag, "hex"));
  return JSON.parse(Buffer.concat([decipher.update(Buffer.from(encrypted, "hex")), decipher.final()]).toString());
}

function encrypt(path: string, key: Buffer, value: object) {
  const iv = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", key, iv);
  const encrypted = Buffer.concat([cipher.update(JSON.stringify(value)), cipher.final()]);
  saveJson(path, { iv: iv.toString("hex"), tag: cipher.getAuthTag().toString("hex"), encrypted: encrypted.toString("hex") });
}

export function storedToken(path: string): Token | null {
  if (!configured() || !existsSync(path)) return null;
  try {
    return decrypt(path, encryptionKey());
  } catch {
    return null;
  }
}

function storeToken(path: string, token: Token) {
  encrypt(path, encryptionKey(), token);
  return token;
}

export async function connect(path: string, code: string, verifier: string) {
  const initialSettings = settings;
  const token = await exchange({ grant_type: "authorization_code", code, redirect_uri: redirectUri, code_verifier: verifier });
  if (settings !== initialSettings) throw new Error("As credenciais do TikTok mudaram. Inicie a conexão novamente.");
  storeToken(path, token);
}

let refreshing: Promise<Token> | undefined;
export async function access(path: string) {
  const token = storedToken(path);
  if (!token) throw new Error("Conecte a conta do TikTok.");
  if (token.expiresAt > Date.now() + 60_000) return token;
  refreshing ??= exchange({ grant_type: "refresh_token", refresh_token: token.refresh_token }).then((fresh) => {
    if (storedToken(path)?.refresh_token !== token.refresh_token) throw new Error("A conta do TikTok mudou durante a renovação.");
    return storeToken(path, fresh);
  }).finally(() => { refreshing = undefined; });
  return refreshing;
}

async function call<T>(endpoint: string, token: Token, body: object) {
  const response = await fetch(`${api}/v2/post/publish/${endpoint}/`, {
    method: "POST", headers: { authorization: `Bearer ${token.access_token}`, "content-type": "application/json" },
    body: JSON.stringify(body), signal: AbortSignal.timeout(20_000),
  });
  const result = await response.json() as { data: T; error: { code: string; message: string } };
  if (!response.ok || result.error?.code !== "ok") {
    const message = `TikTok: ${result.error?.message || result.error?.code || response.status}`;
    // An upstream 5xx can arrive after creation. Let the worker treat it as ambiguous.
    if (response.status >= 500) throw new Error(message);
    throw new TikTokError(message);
  }
  return result.data;
}

export const creatorInfo = (token: Token) => call<Creator>("creator_info/query", token, {});
export const postStatus = (token: Token, id: string) =>
  call<{ status: string; fail_reason?: string }>("status/fetch", token, { publish_id: id });

export function validateCreator(creator: Creator, post: TikTokPost, duration: number) {
  if (!creator.privacy_level_options.includes(post.privacy)) throw new Error("A visibilidade escolhida não está disponível nesta conta.");
  if (duration > creator.max_video_post_duration_sec) throw new Error("O vídeo excede a duração permitida para esta conta.");
  if ((post.comments && creator.comment_disabled) || (post.duet && creator.duet_disabled) || (post.stitch && creator.stitch_disabled)) {
    throw new Error("As permissões da conta do TikTok mudaram. Revise o clipe.");
  }
  if (post.branded && post.privacy === "SELF_ONLY") throw new Error("Parcerias comerciais exigem visibilidade além de Somente eu.");
}

export async function upload(token: Token, path: string, post: TikTokPost, cover: number, initialized: (id: string) => void) {
  const { size } = await stat(path);
  const chunkSize = Math.min(size, 16 * 1024 * 1024);
  const chunks = Math.floor(size / chunkSize);
  const result = await call<{ publish_id: string; upload_url: string }>("video/init", token, {
    post_info: {
      title: post.caption, privacy_level: post.privacy, disable_comment: !post.comments,
      disable_duet: !post.duet, disable_stitch: !post.stitch, brand_organic_toggle: post.ownBrand,
      brand_content_toggle: post.branded, video_cover_timestamp_ms: Math.round(cover * 1000),
    },
    source_info: { source: "FILE_UPLOAD", video_size: size, chunk_size: chunkSize, total_chunk_count: chunks },
  });
  initialized(result.publish_id);
  const url = new URL(result.upload_url);
  if (url.protocol !== "https:" || !url.hostname.endsWith(".tiktokapis.com")) throw new Error("URL de upload inesperada do TikTok.");
  const file = await open(path, "r");
  try {
    for (let index = 0; index < chunks; index++) {
      const start = index * chunkSize;
      const end = index === chunks - 1 ? size : start + chunkSize;
      const body = Buffer.alloc(end - start);
      const { bytesRead } = await file.read(body, 0, body.length, start);
      if (bytesRead !== body.length) throw new Error("O arquivo do clipe mudou durante o envio.");
      const response = await fetch(url, {
        method: "PUT", redirect: "error", body, signal: AbortSignal.timeout(120_000),
        headers: { "content-type": "video/mp4", "content-length": String(body.length), "content-range": `bytes ${start}-${end - 1}/${size}` },
      });
      if (response.status !== (index === chunks - 1 ? 201 : 206)) throw new Error(`Falha no envio ao TikTok (HTTP ${response.status}).`);
    }
  } finally {
    await file.close();
  }
}

