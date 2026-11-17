// Sanity check of the rendered files: reads the WAV samples back (and decodes the OGG with ffmpeg)
// and reports duration, peak, RMS, clipped samples and, for music, the jump across the loop seam.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const FFMPEG =
  process.env.FFMPEG ?? 'C:/Users/vitor/projects/mobish/repositories/mobishgames/node_modules/ffmpeg-static/ffmpeg.exe';
const manifest = JSON.parse(readFileSync(join(HERE, 'manifest.json'), 'utf8'));
const db = (v) => (v > 0 ? (20 * Math.log10(v)).toFixed(1) : '-inf');

function readWav(path) {
  const b = readFileSync(path);
  if (b.toString('ascii', 0, 4) !== 'RIFF' || b.readUInt16LE(22) !== 1 || b.readUInt32LE(24) !== 44100 || b.readUInt16LE(34) !== 16)
    throw new Error(`${path}: not mono 44.1 kHz 16-bit`);
  const n = b.readUInt32LE(40) / 2;
  const x = new Float32Array(n);
  for (let i = 0; i < n; i++) x[i] = b.readInt16LE(44 + i * 2) / 32768;
  return x;
}

function decodeOgg(path) {
  const raw = execFileSync(FFMPEG, ['-hide_banner', '-loglevel', 'error', '-i', path, '-f', 's16le', '-ac', '1', '-ar', '44100', '-'], { maxBuffer: 1 << 30 });
  const x = new Float32Array(raw.length / 2);
  for (let i = 0; i < x.length; i++) x[i] = raw.readInt16LE(i * 2) / 32768;
  return x;
}

let problems = 0;
for (const m of manifest) {
  const wavPath = join(HERE, m.file.replace(/\.ogg$/, '.wav'));
  const x = readWav(wavPath);
  let peak = 0, sum = 0, clipped = 0, maxStep = 0;
  for (let i = 0; i < x.length; i++) {
    const a = Math.abs(x[i]);
    peak = Math.max(peak, a);
    sum += x[i] * x[i];
    if (a >= 32767 / 32768) clipped++;
    if (i) maxStep = Math.max(maxStep, Math.abs(x[i] - x[i - 1]));
  }
  const rms = Math.sqrt(sum / x.length);
  const secs = x.length / 44100;
  let line = `${m.kind.padEnd(5)} ${m.name.padEnd(11)} ${secs.toFixed(3)}s peak ${db(peak)} dBFS rms ${db(rms)} dBFS clipped ${clipped}`;
  if (m.kind === 'music') {
    // The loop seam is a downbeat: its jump should look like the jump at any other bar onset (banjo
    // plucks start with a noise burst, so a step there is normal), not like a click on top of it.
    const bar = (16 * 60) / m.bpm / 4 * 44100;
    let barStep = 0;
    for (let k = 1; k < 8; k++) {
      const i = Math.round(k * bar);
      for (let j = i - 2; j <= i + 2; j++) barStep = Math.max(barStep, Math.abs(x[j] - x[j - 1]));
    }
    const seam = Math.abs(x[0] - x[x.length - 1]);
    line += ` seam-jump ${seam.toFixed(3)} (max at other bar onsets ${barStep.toFixed(3)})`;
    if (seam > barStep + 0.05) { line += ' SEAM CLICK'; problems++; }
  }
  if (m.file.endsWith('.ogg')) {
    const o = decodeOgg(join(HERE, m.file));
    let opeak = 0;
    for (const v of o) opeak = Math.max(opeak, Math.abs(v));
    line += ` | ogg ${(o.length / 44100).toFixed(3)}s peak ${db(opeak)}`;
    // libvorbis may drop up to ~128 samples of an sfx's (silent, padded) tail; music must match exactly.
    const slack = m.kind === 'music' ? 2 : 256;
    // An sfx ogg may also come out a few ms longer, padded with silence: fine as long as the extra is silent.
    let extraPeak = 0;
    for (let i = x.length; i < o.length; i++) extraPeak = Math.max(extraPeak, Math.abs(o[i]));
    const tooLong = m.kind === 'music' ? o.length > x.length + 2 : extraPeak > 1e-3;
    if (x.length - o.length > slack || tooLong) { line += ' LENGTH MISMATCH'; problems++; }
  }
  if (rms < 1e-3 || clipped > 0 || peak > 0.95 || peak < 0.8) { line += ' <-- CHECK'; problems++; }
  console.log(line);
}
console.log(problems ? `${problems} problem(s)` : 'all files OK');
