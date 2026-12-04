export type ClipTemplate = "surprise" | "challenge";

export type ClipAspect = "9:16" | "1:1" | "16:9";
export const DEFAULT_CLIP_PROMPT = "Crie até três shorts verticais 9:16 de Roblox, de 8 a 22 segundos quando possível. Abra perto da ação com um gancho em português, mostre a jogada e seu desfecho, preserve o áudio do gameplay e use um efeito sonoro discreto no momento decisivo.";

export interface ClipEdit {
  start: number;
  end: number;
  impact: number;
  hook: string;
  caption: string;
  template: ClipTemplate;
  aspect?: ClipAspect;
  sound?: boolean;
  /**
   * "full": the game fills the whole vertical video (a vertical Studio take whose camera framed the action);
   * "zoom": tighter, for a subject that would look small; "fit": all of it over a blurred copy.
   */
  framing?: "fit" | "zoom" | "full";
  /**
   * "pro": the motion edit (a glimpse of the payoff first, slow motion on the
   * impact, camera punch, animated text, sound effects), drawn by Remotion.
   * Absent: the plain edit.
   */
  style?: "pro";
  /** The payoff's own words, shown big at the impact (pro edit). */
  payoff?: string;
  /** Smaller moments before the impact, in seconds of the recording (pro edit). */
  beats?: { at: number; label: string }[];
  /**
   * Where the clip's text sits (pro edit): "top" (the band under TikTok's header)
   * or "low" (above TikTok's caption). Chosen away from the subject and the game's own text.
   */
  textBand?: "top" | "low";
  /** A dark box behind the hook, for a hook that was hard to read over the game. */
  hookBox?: boolean;
  /**
   * Where the subject was on screen during the take (pro edit): seconds of the
   * recording and the point, 0 to 1 from the top left of the vertical frame.
   * The edit keeps it in frame when it zooms in.
   */
  track?: [number, number, number][];
}

/** What the review of a finished clip found, as fields the edit acts on. */
export interface ClipChecks {
  hookReadable: boolean;
  textCoversAction: boolean;
  payoffClear: boolean;
  subjectSmall: boolean;
  /** The clip goes on for a while after the payoff. */
  endsLong: boolean;
  /** The clip's text sits on the game's own text or buttons. */
  textOverGameUi: boolean;
  /** What the hook promises shows in the picture. */
  promiseShown: boolean;
}

/** One scene the automatic session tried, and what became of it. */
export interface SceneReport {
  id: string;
  title: string;
  /** approved: a take passed; fixed: it passed after the agent fixed the scene; failed: no take passed. */
  state: "approved" | "fixed" | "failed";
  /** Takes recorded and agent fixes made in this session. */
  takes: number;
  fixes: number;
  /** The best take's critique score (1 to 5). */
  score?: number;
  /** One sentence: why it failed, or what the fix changed. */
  reason: string;
}

export interface TikTokPost {
  due: number;
  account: string;
  caption: string;
  privacy: string;
  comments: boolean;
  duet: boolean;
  stitch: boolean;
  ownBrand: boolean;
  branded: boolean;
  state: "scheduled" | "sending" | "processing" | "published" | "failed" | "uncertain";
  publishId?: string;
  sentAt?: number;
  checkedAt?: number;
  detail?: string;
}

export interface Clip {
  id: string;
  edit: ClipEdit;
  /** The scene of a directed Studio take, and the critique's score (1 to 5) and notes. */
  scene?: string;
  /** The scene's id in the game's driver (for the scene buttons). */
  sceneId?: string;
  score?: number;
  critique?: string;
  /** The review of the finished edit (1 to 5) and what it found. */
  edited?: { score: number; notes: string; checks?: ClipChecks; renders?: number };
  /**
   * ready: passed the bar (take and edit 4 or more, or a manual cut);
   * weak: rendered, but below the bar (`missing` says why).
   */
  state: "queued" | "rendering" | "ready" | "weak" | "failed";
  /** For a weak clip: what keeps it below the bar, in one sentence. */
  missing?: string;
  /** A retake of a scene: replaces this clip of the same recording if it ends up better. */
  replaces?: string;
  error?: string;
  post?: TikTokPost;
}

export interface Recording {
  id: string;
  game: string;
  gameName?: string;
  name: string;
  duration: number;
  state: "idle" | "queued" | "analyzing" | "failed";
  error?: string;
  markers: number[];
  prompt?: string;
  clips: Clip[];
  /** How many clips to cut from it (3 when absent). */
  count?: number;
  /** The prompt was written by PilotBlox, not by the creator. */
  promptAuto?: boolean;
  /** What happened at each marker ("catch", "win"…), same order as `markers`. */
  labels?: string[];
  /** Seconds where one Studio capture ends and the next begins (a clip never crosses one). */
  breaks?: number[];
  /** Where the video came from: the automatic Studio session, an upload or OBS. */
  origin?: "studio" | "upload" | "obs";
  /** A note shown on the card (for example, chosen without AI). */
  note?: string;
  /** Automatic sessions: the game's folder (for the scene buttons) and every scene tried. */
  projectPath?: string;
  scenes?: SceneReport[];
}

/** A moment the game or the showcase driver marked while the video was recorded. */
export interface StudioMarker {
  /** Unix time in milliseconds (Studio's `DateTime.now().UnixTimestampMillis`). */
  ms: number;
  label: string;
}

/** One Studio capture (Roblox caps each one near 30 seconds). */
export interface StudioSegment {
  path: string;
  /** Unix ms of the first frame (the capture manifest's `creation_timestamp_ms`). */
  startedMs: number;
  /** A take of a directed scene (version 2 showcase drivers), with its critique. */
  scene?: { id: string; title: string; hook: string; seconds: number };
  take?: number;
  score?: number;
  notes?: string;
  framing?: "fit" | "zoom" | "full";
  /** A hook the critique rewrote from what the take really shows (the scene's own promised more). */
  hook?: string;
  /** Where the subject was on screen: [unix ms, x, y] (0 to 1 from the top left). */
  track?: [number, number, number][];
  /** Where the game drew big text or buttons during the take: [x, y, width, height] (0 to 1). */
  gameUi?: [number, number, number, number][];
}

export const MAX_AUTO_CLIPS = 12;

/** The bar a clip must reach to be ready: the take's critique and the edit's review, 1 to 5. */
export const PASS_SCORE = 4;

/**
 * Text drawn on the video: no emoji (the display font has none, and a missing
 * glyph shows as a box), no doubled spaces.
 */
export function videoText(text: string): string {
  return text.replace(/[\p{Extended_Pictographic}\u{FE0F}\u{200D}\u{20E3}]/gu, "").replace(/\s+/gu, " ").trim();
}

/** Hook and payoff as one line for the caption: "Hook? Payoff", never "Hook?: Payoff". */
export function joinLines(first: string, second: string): string {
  const a = first.trim();
  const b = second.trim();
  if (!b || b === a) return a;
  if (!a) return b;
  return `${a}${/[.!?…:]$/u.test(a) ? "" : "."} ${b}`;
}

/** Text cut to at most `max` characters at the end of a sentence (or of a word, when no sentence fits). */
export function cutAtSentence(text: string, max: number): string {
  const clean = text.replace(/\s+/gu, " ").trim();
  if (clean.length <= max) return clean;
  const head = clean.slice(0, max + 1);
  const end = Math.max(...[". ", "! ", "? ", "… "].map((mark) => head.lastIndexOf(mark)));
  if (end >= max * 0.35) return head.slice(0, end + 1).trim();
  const space = head.lastIndexOf(" ");
  return `${head.slice(0, space > 0 ? space : max).replace(/[,;:\s]+$/u, "")}…`;
}

/**
 * The editing prompt PilotBlox writes when the creator leaves it empty: built
 * from the game's name, its page description and what the session marked.
 */
export function autoClipPrompt(game: string, count: number, description = "", moments: string[] = []): string {
  const about = cutAtSentence(description, 320);
  const highlights = [...new Set(moments.map((moment) => moment.trim()).filter(Boolean))].slice(0, 6);
  return [
    `Crie ${count} ${count === 1 ? "short vertical" : "shorts verticais"} 9:16 de gameplay de ${game} para TikTok, de 10 a 20 segundos cada.`,
    "Público: jogadores de Roblox de 9 a 16 anos que rolam o feed rápido; os primeiros 2 segundos decidem.",
    about && `Sobre o jogo: ${about}`,
    highlights.length ? `Momentos marcados pelo jogo para priorizar: ${highlights.join(", ")}.` : "",
    "Abra já na ação, mostre a jogada inteira e o resultado, e corte menus, carregamentos e esperas.",
    "Gancho na tela em português, curto e curioso, que faça querer ver até o fim sem contar o final.",
    `Legenda com o nome do jogo, uma frase que convide a jogar e 3 a 5 hashtags como #roblox #robloxgames #${game.replace(/[^\p{L}\p{N}]+/gu, "").toLowerCase() || "jogo"}.`,
    "Preserve o áudio do jogo e use um efeito sonoro discreto no momento decisivo. Clipes diferentes entre si.",
  ].filter(Boolean).join(" ");
}

export interface CaptureStatus {
  configured: boolean;
  state: "idle" | "starting" | "recording" | "stopping" | "saved";
  game?: string;
  startedAt?: number;
}

export interface Creator {
  creator_nickname: string;
  creator_username: string;
  privacy_level_options: string[];
  comment_disabled: boolean;
  duet_disabled: boolean;
  stitch_disabled: boolean;
  max_video_post_duration_sec: number;
}

/** Whether the clips of a recording are still being chosen or rendered. */
export function generating(recording: Recording): boolean {
  return ["queued", "analyzing"].includes(recording.state) || recording.clips.some((clip) => ["queued", "rendering"].includes(clip.state));
}
