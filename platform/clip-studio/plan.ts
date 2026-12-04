/**
 * The edit plan of a "pro" clip, shared by the worker (which builds it and
 * the base video) and the Remotion composition (which draws it).
 *
 * Times are seconds in the base video: the worker has already cut it,
 * opened it on a glimpse of the payoff and slowed the impact down, so the
 * composition only adds motion, text and sound on top.
 */
export interface ProClipPlan {
  /** URL of the base video (the worker serves it while it renders). */
  src: string;
  /** Length of the base video in seconds. */
  duration: number;
  /** The hook at the top, from the first frame. Words in CAPITALS are highlighted. */
  hook: string;
  /** The payoff's own words, popped in at the impact (empty: none). */
  payoff: string;
  /** The decisive moment. */
  impact: number;
  /** Seconds at the start that tease the payoff before the clip proper (0: none). */
  coldOpen: number;
  /** Where the impact plays in slow motion (from === to: none). */
  slow: { from: number; to: number };
  /** Smaller moments before the payoff (a strike, a grab): a bump and a pop. */
  beats: { at: number; label: string }[];
  /** "surprise" (gold) or "challenge" (cyan). */
  template: "surprise" | "challenge";
  /** Sound effects on (the game's own audio always plays). */
  sound: boolean;
  /** Where the hook and payoff text sit: under TikTok's header, or above its caption. */
  band?: "top" | "low";
  /** A dark box behind the hook (it was hard to read over the game). */
  hookBox?: boolean;
  /** How much closer the camera starts (1: as recorded), zooming around the subject. */
  zoom?: number;
  /** The subject on screen, in seconds of the base video: [at, x, y] (0 to 1 from the top left). */
  track?: [number, number, number][];
}

/** Where the subject is at `t` (seconds of the base video): the track eased between its samples. */
export function subjectAt(track: [number, number, number][] | undefined, t: number): { x: number; y: number } | undefined {
  if (!track?.length) return undefined;
  // A short moving average keeps the camera from twitching with the samples.
  const near = track.filter(([at]) => Math.abs(at - t) <= 0.35);
  if (near.length) {
    return { x: near.reduce((sum, [, x]) => sum + x, 0) / near.length, y: near.reduce((sum, [, , y]) => sum + y, 0) / near.length };
  }
  const after = track.find(([at]) => at > t);
  const before = [...track].reverse().find(([at]) => at <= t);
  const point = before ?? after!;
  return { x: point[1], y: point[2] };
}

/**
 * The camera's transform around the subject: scaling about it (it stays where
 * it is on screen) and sliding it towards the middle as far as the frame stays
 * covered. `scale` is at least 1.
 */
export function framing(subject: { x: number; y: number } | undefined, scale: number) {
  if (!subject || scale <= 1.0001) return { originX: 0.5, originY: 0.5, dx: 0, dy: 0 };
  const ox = Math.min(0.95, Math.max(0.05, subject.x));
  const oy = Math.min(0.95, Math.max(0.05, subject.y));
  const slide = (origin: number) => Math.min(origin * (scale - 1), Math.max(-(1 - origin) * (scale - 1), 0.5 - origin));
  return { originX: ox, originY: oy, dx: slide(ox), dy: slide(oy) };
}

export const FPS = 30;
export const WIDTH = 1080;
export const HEIGHT = 1920;

export const ACCENTS = { surprise: "#ffd166", challenge: "#7ce7ff" } as const;
