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
}

export const FPS = 30;
export const WIDTH = 1080;
export const HEIGHT = 1920;

export const ACCENTS = { surprise: "#ffd166", challenge: "#7ce7ff" } as const;
