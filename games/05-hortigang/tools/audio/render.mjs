// Renders HortiGang's Web Audio synthesis (client/src/audio.ts + music.ts) offline to files for Roblox.
// The recipes below are copied from the web client nearly verbatim; only browser-only bits changed:
// no window/localStorage, seeded random (reproducible renders), noise buffer cached per context.
// Usage: node render.mjs   (writes out/*.wav, out/*.ogg if ffmpeg is found, and manifest.json)
import { OfflineAudioContext } from 'node-web-audio-api';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, writeFileSync } from 'node:fs';
import { basename, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const OUT = join(HERE, 'out');
const RATE = 44100;
const PEAK = 10 ** (-1 / 20); // -1 dBFS
const FFMPEG =
  process.env.FFMPEG ?? 'C:/Users/vitor/projects/mobish/repositories/mobishgames/node_modules/ffmpeg-static/ffmpeg.exe';

// Seeded PRNG (mulberry32) in place of Math.random, so every render is identical.
let seed = 0x4f7a11;
function random() {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = seed;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}

// ------------------------------------------------------------------ audio.ts (Sfx building blocks)

const noiseByCtx = new WeakMap();
function noiseFor(ctx) {
  let noise = noiseByCtx.get(ctx);
  if (!noise) {
    noise = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate);
    const data = noise.getChannelData(0);
    for (let i = 0; i < data.length; i++) data[i] = random() * 2 - 1;
    noiseByCtx.set(ctx, noise);
  }
  return noise;
}

const sfx = {
  tone(out, at, type, from, to, duration, gain) {
    const ctx = out.context;
    const osc = ctx.createOscillator();
    osc.type = type;
    osc.frequency.setValueAtTime(from, at);
    osc.frequency.exponentialRampToValueAtTime(Math.max(20, to), at + duration);
    const env = ctx.createGain();
    env.gain.setValueAtTime(0.0001, at);
    env.gain.exponentialRampToValueAtTime(gain, at + 0.008);
    env.gain.exponentialRampToValueAtTime(0.0001, at + duration);
    osc.connect(env).connect(out);
    osc.start(at);
    osc.stop(at + duration + 0.02);
  },
  burst(out, at, filter, from, to, duration, gain) {
    const ctx = out.context;
    const src = ctx.createBufferSource();
    src.buffer = noiseFor(ctx);
    const f = ctx.createBiquadFilter();
    f.type = filter;
    f.frequency.setValueAtTime(from, at);
    f.frequency.exponentialRampToValueAtTime(Math.max(20, to), at + duration);
    const env = ctx.createGain();
    env.gain.setValueAtTime(0.0001, at);
    env.gain.exponentialRampToValueAtTime(gain, at + 0.01);
    env.gain.exponentialRampToValueAtTime(0.0001, at + duration);
    src.connect(f).connect(env).connect(out);
    src.start(at, random() * 0.5);
    src.stop(at + duration + 0.02);
  },
  notes(out, at, type, freqs, step, gain) {
    freqs.forEach((f, i) => this.tone(out, at + i * step, type, f, f * 1.01, step * 1.6, gain));
  },
};

const RECIPES = {
  shot: (s, o, t) => {
    s.tone(o, t, 'square', 900, 260, 0.09, 0.18);
    s.burst(o, t, 'highpass', 3000, 1200, 0.06, 0.12);
  },
  pop: (s, o, t) => s.tone(o, t, 'triangle', 1400, 500, 0.06, 0.2),
  super: (s, o, t) => {
    s.tone(o, t, 'sawtooth', 220, 880, 0.32, 0.16);
    s.burst(o, t, 'bandpass', 400, 3000, 0.35, 0.2);
  },
  hit: (s, o, t) => {
    s.tone(o, t, 'sine', 180, 70, 0.1, 0.35);
    s.burst(o, t, 'lowpass', 1800, 300, 0.06, 0.15);
  },
  hurt: (s, o, t) => {
    s.tone(o, t, 'square', 320, 120, 0.14, 0.2);
    s.burst(o, t, 'lowpass', 1200, 200, 0.1, 0.2);
  },
  ko: (s, o, t) => {
    s.burst(o, t, 'lowpass', 2500, 120, 0.35, 0.5);
    s.tone(o, t + 0.03, 'triangle', 520, 90, 0.4, 0.25);
  },
  boom: (s, o, t) => {
    s.burst(o, t, 'lowpass', 1600, 60, 0.45, 0.55);
    s.tone(o, t, 'sine', 110, 35, 0.4, 0.45);
  },
  'big-boom': (s, o, t) => {
    s.burst(o, t, 'lowpass', 2400, 40, 0.9, 0.7);
    s.tone(o, t, 'sine', 90, 25, 0.8, 0.6);
    s.tone(o, t + 0.05, 'square', 160, 40, 0.5, 0.15);
  },
  pickup: (s, o, t) => s.notes(o, t, 'triangle', [660, 990], 0.06, 0.2),
  deliver: (s, o, t) => s.notes(o, t, 'triangle', [523, 659, 784, 1047], 0.07, 0.22),
  goal: (s, o, t) => {
    s.notes(o, t, 'square', [523, 659, 784, 1047, 784, 1047], 0.09, 0.14);
    s.burst(o, t, 'bandpass', 900, 1400, 1.2, 0.18);
  },
  pass: (s, o, t) => s.tone(o, t, 'triangle', 400, 1200, 0.12, 0.22),
  shield: (s, o, t) => s.tone(o, t, 'sine', 1800, 1500, 0.08, 0.12),
  win: (s, o, t) => s.notes(o, t, 'square', [523, 659, 784, 1047, 1319], 0.11, 0.14),
  lose: (s, o, t) => s.notes(o, t, 'triangle', [392, 330, 262, 196], 0.18, 0.2),
  overtime: (s, o, t) => s.notes(o, t, 'square', [880, 880, 1175], 0.12, 0.12),
  chaos: (s, o, t) => s.notes(o, t, 'square', [988, 740, 988, 740, 988], 0.13, 0.12),
};

// ------------------------------------------------------------------ music.ts

const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);
const C = [60, 64, 67];
const Am = [57, 60, 64];
const F = [53, 57, 60];
const G = [55, 59, 62];
const D = [62, 66, 69];
const E = [52, 56, 59];

const SONGS = [
  {
    id: 'bandinha', name: 'Bandinha da Horta', bpm: 120, bars: [C, Am, F, G, F, G, C, G],
    lead: 'whistle', banjo: false, groove: 'oompah', drums: 'kit',
    melody: [
      [0, 76, 2], [2, 79, 2], [4, 81, 2], [6, 79, 2], [8, 76, 4], [12, 72, 4],
      [16, 69, 2], [18, 72, 2], [20, 76, 2], [22, 72, 2], [24, 74, 4], [28, 76, 4],
      [32, 77, 2], [34, 81, 2], [36, 84, 2], [38, 81, 2], [40, 79, 4], [44, 77, 4],
      [48, 74, 2], [50, 76, 2], [52, 77, 2], [54, 74, 2], [56, 79, 8],
      [64, 84, 4], [68, 81, 4], [72, 77, 2], [74, 81, 2], [76, 84, 4],
      [80, 83, 4], [84, 79, 4], [88, 74, 2], [90, 79, 2], [92, 83, 4],
      [96, 84, 2], [98, 83, 2], [100, 81, 2], [102, 79, 2], [104, 76, 4], [108, 79, 4],
      [112, 74, 4], [116, 67, 4], [120, 71, 4], [124, 74, 4],
    ],
  },
  {
    id: 'milharal', name: 'Corrida no Milharal', bpm: 132, bars: [G, C, G, D, G, C, D, G],
    lead: 'fiddle', banjo: true, groove: 'boomchick', drums: 'washboard',
    melody: [
      [0, 74, 2], [2, 79, 2], [4, 83, 2], [6, 79, 2], [8, 81, 2], [10, 79, 2], [12, 76, 2], [14, 74, 2],
      [16, 76, 2], [18, 79, 2], [20, 84, 4], [24, 83, 2], [26, 81, 2], [28, 79, 4],
      [32, 83, 2], [34, 81, 2], [36, 79, 2], [38, 76, 2], [40, 74, 4], [44, 79, 4],
      [48, 78, 2], [50, 81, 2], [52, 86, 4], [56, 84, 2], [58, 81, 2], [60, 78, 4],
      [64, 79, 2], [66, 83, 2], [68, 86, 2], [70, 83, 2], [72, 79, 2], [74, 83, 2], [76, 86, 4],
      [80, 88, 4], [84, 86, 2], [86, 84, 2], [88, 83, 2], [90, 81, 2], [92, 79, 4],
      [96, 81, 2], [98, 78, 2], [100, 74, 2], [102, 78, 2], [104, 81, 4], [108, 86, 4],
      [112, 83, 4], [116, 79, 4], [120, 74, 2], [122, 78, 2], [124, 79, 4],
    ],
  },
  {
    id: 'galinheiro', name: 'Briga no Galinheiro', bpm: 138, bars: [Am, Am, G, G, F, F, E, E],
    lead: 'fiddle', banjo: true, groove: 'boomchick', drums: 'washboard',
    melody: [
      [0, 76, 2], [2, 81, 2], [4, 84, 2], [6, 81, 2], [8, 88, 4], [12, 84, 2], [14, 81, 2],
      [16, 83, 2], [18, 84, 2], [20, 83, 2], [22, 81, 2], [24, 79, 2], [26, 81, 2], [28, 76, 4],
      [32, 79, 2], [34, 83, 2], [36, 86, 2], [38, 83, 2], [40, 91, 4], [44, 86, 2], [46, 83, 2],
      [48, 84, 2], [50, 83, 2], [52, 81, 2], [54, 79, 2], [56, 74, 4], [60, 79, 4],
      [64, 77, 2], [66, 81, 2], [68, 84, 2], [70, 81, 2], [72, 89, 4], [76, 88, 2], [78, 86, 2],
      [80, 84, 2], [82, 86, 2], [84, 84, 2], [86, 81, 2], [88, 77, 4], [92, 81, 4],
      [96, 80, 2], [98, 83, 2], [100, 88, 2], [102, 83, 2], [104, 80, 2], [106, 83, 2], [108, 88, 4],
      [112, 86, 2], [114, 84, 2], [116, 83, 2], [118, 80, 2], [120, 76, 4], [124, 80, 4],
    ],
  },
  {
    id: 'colheita', name: 'Festa da Colheita', bpm: 124, bars: [C, F, C, G, C, F, G, C],
    lead: 'harmonica', banjo: true, groove: 'boomchick', drums: 'kit',
    melody: [
      [0, 72, 2], [2, 76, 2], [4, 79, 4], [8, 79, 2], [10, 81, 2], [12, 79, 4],
      [16, 77, 2], [18, 81, 2], [20, 84, 4], [24, 81, 2], [26, 77, 2], [28, 72, 4],
      [32, 76, 2], [34, 79, 2], [36, 84, 2], [38, 79, 2], [40, 76, 2], [42, 72, 2], [44, 76, 4],
      [48, 74, 4], [52, 79, 2], [54, 83, 2], [56, 86, 4], [60, 83, 4],
      [64, 84, 2], [66, 83, 2], [68, 84, 2], [70, 88, 2], [72, 84, 4], [76, 79, 4],
      [80, 81, 2], [82, 84, 2], [84, 89, 4], [88, 88, 2], [90, 86, 2], [92, 84, 4],
      [96, 83, 2], [98, 86, 2], [100, 91, 4], [104, 89, 2], [106, 86, 2], [108, 83, 4],
      [112, 84, 4], [116, 79, 2], [118, 76, 2], [120, 72, 4], [124, 79, 4],
    ],
  },
];

const plucks = new Map();
function pluckBuffer(ctx, midi) {
  const key = midi; // one context per song render; the cache is cleared per context below
  const cached = plucks.get(key);
  if (cached) return cached;
  const rate = ctx.sampleRate;
  const period = Math.max(2, Math.round(rate / hz(midi)));
  const length = Math.floor(rate * 0.7);
  const buffer = ctx.createBuffer(1, length, rate);
  const data = buffer.getChannelData(0);
  const ring = new Float32Array(period);
  for (let i = 0; i < period; i++) ring[i] = random() * 2 - 1;
  for (let n = 0, i = 0; n < length; n++) {
    const next = (i + 1) % period;
    const value = ring[i];
    data[n] = value;
    ring[i] = (0.62 * value + 0.38 * ring[next]) * 0.9935;
    i = next;
  }
  plucks.set(key, buffer);
  return buffer;
}

function banjo(out, at, midi, gain) {
  const ctx = out.context;
  const src = ctx.createBufferSource();
  src.buffer = pluckBuffer(ctx, midi);
  const thin = ctx.createBiquadFilter();
  thin.type = 'highpass';
  thin.frequency.value = 250;
  const env = ctx.createGain();
  env.gain.setValueAtTime(gain, at);
  env.gain.exponentialRampToValueAtTime(0.0001, at + 0.65);
  src.connect(thin).connect(env).connect(out);
  src.start(at);
  src.stop(at + 0.7);
}

function bowed(out, at, midi, duration, kind, gain) {
  const ctx = out.context;
  const f = hz(midi);
  const osc = ctx.createOscillator();
  osc.type = kind === 'fiddle' ? 'sawtooth' : 'square';
  osc.frequency.setValueAtTime(f, at);
  if (kind === 'fiddle') {
    osc.frequency.setValueAtTime(f * 0.97, at);
    osc.frequency.exponentialRampToValueAtTime(f, at + 0.05);
  }
  const vibrato = ctx.createOscillator();
  vibrato.frequency.value = kind === 'fiddle' ? 5.5 : 6.5;
  const depth = ctx.createGain();
  depth.gain.setValueAtTime(0, at);
  depth.gain.linearRampToValueAtTime(f * (kind === 'fiddle' ? 0.012 : 0.008), at + Math.min(0.15, duration * 0.6));
  vibrato.connect(depth).connect(osc.frequency);
  const tone = ctx.createBiquadFilter();
  tone.type = kind === 'fiddle' ? 'lowpass' : 'bandpass';
  tone.frequency.value = kind === 'fiddle' ? 3200 : 1600;
  tone.Q.value = kind === 'fiddle' ? 0.8 : 1.2;
  const env = ctx.createGain();
  const attack = kind === 'fiddle' ? 0.03 : 0.015;
  env.gain.setValueAtTime(0.0001, at);
  env.gain.exponentialRampToValueAtTime(gain, at + attack);
  env.gain.setValueAtTime(gain, at + Math.max(attack, duration - 0.05));
  env.gain.exponentialRampToValueAtTime(0.0001, at + duration + 0.04);
  osc.connect(tone).connect(env).connect(out);
  osc.start(at);
  vibrato.start(at);
  osc.stop(at + duration + 0.06);
  vibrato.stop(at + duration + 0.06);
}

/** music.ts Music.playStep (normal speed: fast = false). */
function playStep(song, melodyAt, stepSeconds, out, step, at) {
  const fast = false;
  const beat = step % 16;
  const chord = song.bars[Math.floor(step / 16) % song.bars.length];
  const len = stepSeconds;

  if (song.groove === 'oompah') {
    if (beat === 0 || beat === 8) {
      const bass = (beat === 0 ? chord[0] : chord[2]) - 24;
      sfx.tone(out, at, 'triangle', hz(bass), hz(bass), len * 3.5, 0.55);
    }
    if (beat === 4 || beat === 12) for (const note of chord) sfx.tone(out, at, 'square', hz(note), hz(note), len * 1.6, 0.06);
  } else {
    if (beat % 4 === 0) {
      const bass = (beat % 8 === 0 ? chord[0] : chord[2] - 12) - 24;
      sfx.tone(out, at, 'triangle', hz(bass) * 1.02, hz(bass), len * 2.6, 0.5);
    }
    if (beat % 4 === 2) {
      for (const note of chord) sfx.tone(out, at, 'sawtooth', hz(note), hz(note), len * 0.9, 0.025);
      sfx.burst(out, at, 'bandpass', 2500, 1800, 0.05, 0.12);
    }
  }

  if (song.banjo) {
    const [root, third, fifth] = chord;
    const roll = [root + 12, third + 12, fifth + 12, root + 24, third + 12, fifth + 12, root + 24, fifth + 12];
    banjo(out, at, roll[beat % 8], beat % 4 === 0 ? 0.32 : 0.22);
  }

  const melody = melodyAt.get(step);
  if (melody) {
    const duration = len * melody.length * 0.92;
    if (song.lead === 'whistle') {
      const f = hz(melody.note);
      sfx.tone(out, at, 'triangle', f, f, duration, 0.32);
      sfx.tone(out, at, 'square', f * 2, f * 2, len * Math.min(2, melody.length) * 0.6, 0.03);
    } else {
      bowed(out, at, melody.note, duration, song.lead, song.lead === 'fiddle' ? 0.16 : 0.1);
    }
  }

  if (song.drums === 'kit') {
    if (beat === 0 || beat === 8) sfx.tone(out, at, 'sine', 150, 45, 0.14, 0.7);
    if (beat === 4 || beat === 12) sfx.burst(out, at, 'bandpass', 1800, 900, 0.1, 0.35);
    const hat = fast ? beat % 2 === 1 : beat % 4 === 2;
    if (hat) sfx.burst(out, at, 'highpass', 8000, 6000, 0.03, 0.18);
  } else {
    sfx.burst(out, at, 'highpass', 6500, 5000, 0.035, beat % 4 === 2 ? 0.2 : fast ? 0.12 : 0.07);
    if (beat === 0 || beat === 8) sfx.tone(out, at, 'sine', 120, 45, 0.12, 0.55);
    if (beat === 4 || beat === 12) sfx.burst(out, at, 'bandpass', 2200, 1200, 0.08, 0.3);
  }
}

// ------------------------------------------------------------------ rendering

const SFX_VOLUME = 0.5; // audio.ts master gain
const MUSIC_VOLUME = 0.16; // audio.ts music bus
const RENDER_MUSIC_GAIN = 0.6; // music.ts renderMusic out gain (kept; level is normalized afterwards anyway)

async function renderSfx(name) {
  const ctx = new OfflineAudioContext(1, Math.ceil(2.0 * RATE), RATE);
  const out = ctx.createGain();
  out.gain.value = SFX_VOLUME;
  out.connect(ctx.destination);
  RECIPES[name](sfx, out, 0.0);
  const buf = await ctx.startRendering();
  return Float32Array.from(buf.getChannelData(0));
}

/**
 * Renders two loops plus a tail and keeps the second loop: notes from loop 1 that ring past the loop
 * boundary are already in its start, exactly as when music.ts wraps around, so the file loops seamlessly.
 */
async function renderSong(song) {
  plucks.clear();
  const stepSeconds = 60 / song.bpm / 4;
  const steps = song.bars.length * 16;
  const loopSeconds = steps * stepSeconds;
  const total = loopSeconds * 2 + 1.5;
  const ctx = new OfflineAudioContext(1, Math.ceil(total * RATE), RATE);
  const out = ctx.createGain();
  out.gain.value = MUSIC_VOLUME * RENDER_MUSIC_GAIN;
  out.connect(ctx.destination);
  const melodyAt = new Map(song.melody.map(([step, note, length]) => [step, { note, length }]));
  // Same scheduling as renderInto: t advances by stepSeconds (index-based to avoid float drift).
  for (let i = 0; i * stepSeconds < loopSeconds * 2; i++) playStep(song, melodyAt, stepSeconds, out, i % steps, i * stepSeconds);
  const buf = await ctx.startRendering();
  const data = buf.getChannelData(0);
  const start = Math.round(loopSeconds * RATE);
  const end = Math.round(loopSeconds * 2 * RATE);
  return { samples: Float32Array.from(data.subarray(start, end)), loopSeconds };
}

const peakOf = (x) => x.reduce((m, v) => Math.max(m, Math.abs(v)), 0);

function trimTail(x, threshold) {
  let last = x.length - 1;
  while (last > 0 && Math.abs(x[last]) < threshold) last--;
  const keep = Math.min(x.length, last + 1 + Math.round(0.01 * RATE));
  const y = x.slice(0, keep);
  const fade = Math.min(y.length, Math.round(0.005 * RATE));
  for (let i = 0; i < fade; i++) y[y.length - 1 - i] *= i / fade;
  return y;
}

function writeWav(path, x) {
  const n = x.length;
  const b = Buffer.alloc(44 + n * 2);
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * 2, 4); b.write('WAVE', 8);
  b.write('fmt ', 12); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34);
  b.write('data', 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, x[i])) * 32767), 44 + i * 2);
  writeFileSync(path, b);
}

function toOgg(wav) {
  const ogg = wav.replace(/\.wav$/, '.ogg');
  execFileSync(FFMPEG, ['-hide_banner', '-loglevel', 'error', '-y', '-i', wav, '-c:a', 'libvorbis', '-b:a', '112k', ogg]);
  return ogg;
}

mkdirSync(OUT, { recursive: true });
const haveFfmpeg = existsSync(FFMPEG);
const manifest = [];

// Every file is normalized on its own to -1 dBFS (best resolution). `volume` in the manifest restores the
// web game's mix: each sound's peak level in the web mix, relative to the loudest effect (big-boom = 1).
// Use it as (a factor of) Roblox Sound.Volume to keep effects and music balanced as on the web.
const rendered = {};
for (const name of Object.keys(RECIPES)) rendered[name] = await renderSfx(name);
const loudest = Math.max(...Object.values(rendered).map(peakOf));
for (const [name, raw] of Object.entries(rendered)) {
  const p = peakOf(raw);
  const x = trimTail(raw.map((v) => (v * PEAK) / p), 10 ** (-70 / 20));
  const wav = join(OUT, `sfx-${name}.wav`);
  writeWav(wav, x);
  const file = haveFfmpeg ? toOgg(wav) : wav;
  manifest.push({ name, kind: 'sfx', file: `out/${basename(file)}`, seconds: +(x.length / RATE).toFixed(3), volume: +(p / loudest).toFixed(3) });
}

for (const song of SONGS) {
  const { samples } = await renderSong(song);
  const p = peakOf(samples);
  const x = samples.map((v) => (v * PEAK) / p);
  const wav = join(OUT, `music-${song.id}.wav`);
  writeWav(wav, x);
  const file = haveFfmpeg ? toOgg(wav) : wav;
  // In the game music goes through the music bus only (no renderMusic 0.6), so undo that for `volume`.
  const webPeak = p / RENDER_MUSIC_GAIN;
  manifest.push({ name: song.id, title: song.name, kind: 'music', file: `out/${basename(file)}`, seconds: +(x.length / RATE).toFixed(3), volume: +(webPeak / loudest).toFixed(3), bpm: song.bpm, loop: true });
}

writeFileSync(join(HERE, 'manifest.json'), JSON.stringify(manifest, null, 2) + '\n');
console.log(`ffmpeg: ${haveFfmpeg ? 'ogg written' : 'not found, wav only'}`);
for (const m of manifest) console.log(`${m.kind.padEnd(5)} ${m.name.padEnd(12)} ${m.seconds.toFixed(3)} s  volume ${m.volume}  ${m.file}`);
