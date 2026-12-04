import { useEffect, useState } from "react";
import {
  AbsoluteFill, Audio, continueRender, delayRender, Easing, interpolate, OffthreadVideo, random, Sequence, spring, staticFile,
  useCurrentFrame, useVideoConfig,
} from "remotion";
import { ACCENTS, framing, HEIGHT, subjectAt, WIDTH, type ProClipPlan } from "./plan";

const FONT = "PilotBloxDisplay";

/** Loads the display font before the first frame is drawn. */
function useFont() {
  const [handle] = useState(() => delayRender("font"));
  useEffect(() => {
    const face = new FontFace(FONT, `url(${staticFile("fonts/lilita-one.woff2")}) format("woff2")`);
    face.load().then((loaded) => {
      document.fonts.add(loaded);
      continueRender(handle);
    }, () => continueRender(handle));
  }, [handle]);
}

/** 0 → 1 → settles, the pop of something arriving `at` seconds in. */
function pop(frame: number, fps: number, at: number, stiffness = 180) {
  return spring({ frame: frame - Math.round(at * fps), fps, config: { damping: 11, stiffness, mass: 0.6 } });
}

/**
 * The camera: a slow push in, a punch at the impact, bumps on the beats, a
 * shake when it lands. With a subject track every zoom is around the subject,
 * and a closer start (`zoom`) slides it towards the middle.
 */
function useCamera(plan: ProClipPlan) {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;
  let scale = interpolate(t, [plan.coldOpen, plan.duration], [1.0, 1.07], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  if (plan.coldOpen > 0 && t < plan.coldOpen) scale = interpolate(t, [0, plan.coldOpen], [1.18, 1.1]);
  // Punch in at the impact, easing back over a second and a half.
  const punch = pop(frame, fps, plan.impact - 0.08, 260);
  const release = interpolate(t, [plan.impact + 0.6, plan.impact + 2.2], [1, 0.35], { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.inOut(Easing.cubic) });
  scale *= 1 + 0.2 * punch * release;
  for (const beat of plan.beats) {
    const bump = pop(frame, fps, beat.at, 300);
    const fade = interpolate(t, [beat.at + 0.25, beat.at + 0.7], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
    scale *= 1 + 0.06 * bump * fade;
  }
  // A short, decaying shake when it lands.
  const since = t - plan.impact;
  const shake = since >= 0 && since < 0.45 ? (1 - since / 0.45) ** 2 : 0;
  const x = (random(`x${frame}`) - 0.5) * 36 * shake;
  const y = (random(`y${frame}`) - 0.5) * 36 * shake;
  const rotate = (random(`r${frame}`) - 0.5) * 2.2 * shake;
  scale *= plan.zoom ?? 1;
  const place = framing(subjectAt(plan.track, t), scale);
  return {
    transformOrigin: `${(place.originX * 100).toFixed(2)}% ${(place.originY * 100).toFixed(2)}%`,
    transform: `translate(${x + place.dx * WIDTH}px, ${y + place.dy * HEIGHT}px) rotate(${rotate}deg) scale(${scale})`,
  };
}

function Flash({ at }: { at: number }) {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const opacity = interpolate(frame, [at * fps, at * fps + 5], [0.75, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  if (frame < at * fps - 0.5) return null;
  return <AbsoluteFill style={{ backgroundColor: "white", opacity }} />;
}

/** Darker edges while the impact plays slowly: the eye goes to the middle. */
function Vignette({ plan }: { plan: ProClipPlan }) {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;
  if (plan.slow.to <= plan.slow.from) return null;
  const opacity = interpolate(t, [plan.slow.from, plan.slow.from + 0.25, plan.slow.to - 0.2, plan.slow.to + 0.2], [0, 1, 1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  return <AbsoluteFill style={{ background: "radial-gradient(ellipse at center, transparent 45%, rgba(0,0,0,0.55) 100%)", opacity }} />;
}

const outline = (size: number) => ({
  WebkitTextStroke: `${size}px #111`,
  paintOrder: "stroke fill" as const,
  textShadow: `0 ${size}px 0 #111, 0 ${size * 1.6}px ${size * 2}px rgba(0,0,0,0.45)`,
});

/** The text band: under TikTok's header (top) or above its caption (low), away from the subject and the game's own text. */
function bandStyle(plan: ProClipPlan, top: number) {
  return plan.band === "low" ? { top: "58%", bottom: "auto", height: "22%" } : { top: `${top}%`, bottom: "auto", height: "28%" };
}

/** The hook, word by word from the first frame, in the band the plan chose. */
function Hook({ plan }: { plan: ProClipPlan }) {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const accent = ACCENTS[plan.template];
  const words = plan.hook.split(/\s+/u).filter(Boolean);
  const size = plan.hook.length > 44 ? 64 : plan.hook.length > 30 ? 74 : 86;
  // Gives the screen to the payoff's own text and does not come back: a hook
  // returning after the payoff reads as the clip starting over.
  const away = interpolate(frame / fps, [plan.impact - 0.15, plan.impact + 0.1], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  const visible = plan.payoff ? away : 1;
  // Clear of TikTok's header above and of the game's side buttons.
  const box = plan.hookBox ? { backgroundColor: "rgba(0,0,0,0.58)", borderRadius: 28, padding: "18px 26px" } : {};
  return <AbsoluteFill style={{ ...bandStyle(plan, 13), alignItems: "center", justifyContent: "flex-start", padding: "0 150px", opacity: visible }}>
    <div style={{ fontFamily: FONT, fontSize: size, lineHeight: 1.08, textAlign: "center", color: "white", ...outline(size * 0.09), ...box }}>
      {words.map((word, index) => {
        // The first words are already up on frame 0: it is the clip's cover in the feed.
        const shown = pop(frame, fps, index * 0.07 - 0.3, 220);
        const loud = word.length > 1 && word === word.toUpperCase() && /\p{Lu}/u.test(word);
        return <span key={index} style={{ display: "inline-block", marginRight: "0.24em", color: loud ? accent : "white", transform: `scale(${0.4 + 0.6 * shown}) translateY(${(1 - shown) * 30}px)`, opacity: Math.min(1, shown * 1.6) }}>{word}</span>;
      })}
    </div>
  </AbsoluteFill>;
}

/** The payoff's words, big and tilted, when it happens: in the hook's band, clear of the subject. */
function Payoff({ plan }: { plan: ProClipPlan }) {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  if (!plan.payoff || frame < (plan.impact - 0.05) * fps) return null;
  const shown = pop(frame, fps, plan.impact, 200);
  const t = frame / fps - plan.impact;
  const size = plan.payoff.length > 34 ? 72 : plan.payoff.length > 22 ? 86 : 104;
  const float = Math.sin(t * 2.4) * 6;
  // It stays to the end: the last thing on screen is what happened.
  const leave = 1;
  return <AbsoluteFill style={{ ...bandStyle(plan, 14), alignItems: "center", justifyContent: "flex-start", padding: "0 130px" }}>
    <div style={{
      fontFamily: FONT, fontSize: size, lineHeight: 1.05, textAlign: "center", color: ACCENTS[plan.template], ...outline(size * 0.1),
      transform: `translateY(${float}px) rotate(-4deg) scale(${0.3 + 0.7 * shown})`, opacity: Math.min(1, shown * 2) * leave,
    }}>{plan.payoff}</div>
  </AbsoluteFill>;
}

function Sounds({ plan }: { plan: ProClipPlan }) {
  const { fps } = useVideoConfig();
  if (!plan.sound) return null;
  const at = (seconds: number) => Math.max(0, Math.round(seconds * fps));
  return <>
    {plan.coldOpen > 0 && <Sequence from={at(plan.coldOpen - 0.3)} durationInFrames={at(0.6)}><Audio src={staticFile("sfx/whoosh.wav")} volume={0.7} /></Sequence>}
    {plan.impact - plan.coldOpen > 1.6 && <Sequence from={at(plan.impact - 1.3)} durationInFrames={at(1.3)}><Audio src={staticFile("sfx/riser.wav")} volume={0.55} /></Sequence>}
    <Sequence from={at(plan.impact)} durationInFrames={at(0.9)}><Audio src={staticFile("sfx/boom.wav")} volume={0.9} /></Sequence>
    {plan.payoff && <Sequence from={at(plan.impact + 0.05)} durationInFrames={at(0.2)}><Audio src={staticFile("sfx/pop.wav")} volume={0.5} /></Sequence>}
    {plan.beats.map((beat) => <Sequence key={beat.at} from={at(beat.at)} durationInFrames={at(0.2)}><Audio src={staticFile("sfx/pop.wav")} volume={0.45} /></Sequence>)}
  </>;
}

export function ProClip(plan: ProClipPlan) {
  useFont();
  const camera = useCamera(plan);
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;
  // The game's sound dips under the slow motion and the boom.
  const gameVolume = (f: number) => {
    const s = f / fps;
    return plan.slow.to > plan.slow.from && s >= plan.slow.from && s < plan.slow.to ? 0.35 : 0.85;
  };
  return <AbsoluteFill style={{ backgroundColor: "black" }}>
    <AbsoluteFill style={camera}>
      <OffthreadVideo src={plan.src} volume={gameVolume} style={{ width: "100%", height: "100%", objectFit: "cover" }} />
    </AbsoluteFill>
    <Vignette plan={plan} />
    {plan.coldOpen > 0 && <Flash at={plan.coldOpen} />}
    <Flash at={plan.impact} />
    <Hook plan={plan} />
    <Payoff plan={plan} />
    <Sounds plan={plan} />
    {/* A thin bar of how much is left: people stay for the end. */}
    <AbsoluteFill style={{ top: "auto", height: 8, backgroundColor: "rgba(255,255,255,0.18)" }}>
      <div style={{ width: `${(t / plan.duration) * 100}%`, height: "100%", backgroundColor: ACCENTS[plan.template] }} />
    </AbsoluteFill>
  </AbsoluteFill>;
}
