#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SR = 48000;
const DUR = 16.0;
const N = Math.round(SR * DUR);
const L = new Float32Array(N);
const R = new Float32Array(N);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const smooth = (x) => { x = clamp(x, 0, 1); return x * x * (3 - 2 * x); };
let seed = 0xADBE1234;
function rnd() { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }

const BPM = 96;
const BEAT = 60 / BPM;
// C — G — Am — F — C. Clean major / relative-minor pop progression.
const chords = [
  { t0: -0.4, t1: 4.25, bass: 65.41, pad: [261.63, 329.63, 392.0], arp: [261.63, 329.63, 392.0, 523.25] }, // C
  { t0: 3.85, t1: 8.25, bass: 49.0, pad: [196.0, 246.94, 293.66], arp: [196.0, 246.94, 293.66, 392.0] }, // G
  { t0: 7.85, t1: 12.25, bass: 55.0, pad: [220.0, 261.63, 329.63], arp: [220.0, 261.63, 329.63, 440.0] }, // Am
  { t0: 11.85, t1: 15.25, bass: 43.65, pad: [174.61, 220.0, 261.63], arp: [174.61, 220.0, 261.63, 349.23] }, // F
  { t0: 14.85, t1: 16.7, bass: 65.41, pad: [261.63, 329.63, 392.0], arp: [261.63, 329.63, 392.0, 523.25] } // C resolve
];
function chordEnv(t, c) {
  const a = smooth((t - c.t0) / 0.45);
  const b = smooth((c.t1 - t) / 0.45);
  return a * b;
}

// warm pad: clean three-note major/relative-minor triads, no detuned low drone
for (const c of chords) {
  const start = Math.max(0, Math.floor(c.t0 * SR));
  const end = Math.min(N, Math.ceil(c.t1 * SR));
  for (let i = start; i < end; i++) {
    const t = i / SR;
    const e = chordEnv(t, c);
    if (e <= 0) continue;
    let l = 0, r = 0;
    for (let n = 0; n < c.pad.length; n++) {
      const f = c.pad[n];
      const phase = 0.4 + n * 0.5;
      const a = 0.024 * (1 - n * 0.05);
      l += (Math.sin(2 * Math.PI * f * t + phase) + 0.28 * Math.sin(2 * Math.PI * f * 2 * t + phase)) * a;
      r += (Math.sin(2 * Math.PI * f * t + phase + 0.18) + 0.28 * Math.sin(2 * Math.PI * f * 2 * t + phase + 0.25)) * a;
    }
    L[i] += l * e; R[i] += r * e;
  }
}

// clean pluck arpeggio on 8th notes from 0.3s; ping-pong stereo
const arpPattern = [0, 2, 1, 3, 2, 1, 3, 2];
const arpStart = 0.28;
const eighth = BEAT / 2;
for (let step = 0; Math.floor(arpStart / eighth) + step < Math.ceil(DUR / eighth); step++) {
  const t0 = arpStart + step * eighth;
  if (t0 > DUR - 0.15) break;
  let c = chords[0];
  for (const x of chords) if (t0 >= x.t0 && t0 <= x.t1) c = x;
  const f = c.arp[arpPattern[step % arpPattern.length]];
  const amp = 0.040 * (step < 3 ? 0.65 : 1) * (1 - 0.2 * Math.max(0, (t0 - 14.4) / 1.6));
  const pan = step % 2 === 0 ? -0.28 : 0.28;
  const gl = Math.sqrt((1 - pan) / 2), gr = Math.sqrt((1 + pan) / 2);
  const s0 = Math.max(0, Math.floor(t0 * SR)), s1 = Math.min(N, Math.ceil((t0 + 0.55) * SR));
  for (let i = s0; i < s1; i++) {
    const dt = i / SR - t0;
    const e = Math.exp(-dt / 0.22) * smooth(dt / 0.004) * 0.94;
    const s = (Math.sin(2 * Math.PI * f * dt) + 0.32 * Math.sin(2 * Math.PI * f * 2 * dt + 0.15) + 0.14 * Math.sin(2 * Math.PI * f * 3 * dt + 0.3)) * amp * e;
    L[i] += s * gl; R[i] += s * gr;
    // soft echo 0.25 s later, opposite side
    const j = i + Math.round(0.25 * SR);
    if (j < N) { L[j] += s * 0.22 * gr; R[j] += s * 0.22 * gl; }
  }
}

// soft bass on beats
for (let b = 0; b * BEAT < DUR - 0.2; b++) {
  const t0 = b * BEAT;
  if (t0 < 1.55) continue;
  let c = chords[0]; for (const x of chords) if (t0 >= x.t0 && t0 <= x.t1) c = x;
  const f = c.bass;
  const s0 = Math.max(0, Math.floor(t0 * SR)), s1 = Math.min(N, Math.ceil((t0 + 0.48) * SR));
  for (let i = s0; i < s1; i++) {
    const dt = i / SR - t0;
    const e = smooth(dt / 0.015) * Math.exp(-dt / 0.26);
    const s = (Math.sin(2 * Math.PI * f * dt) + 0.18 * Math.sin(2 * Math.PI * f * 2 * dt)) * 0.058 * e;
    L[i] += s; R[i] += s;
  }
}

// gentle kick (soft, no huge sub punch)
for (let b = 0; b * BEAT < DUR - 0.15; b++) {
  const t0 = b * BEAT;
  if (t0 < 1.55 || t0 > 15.4) continue;
  const s0 = Math.max(0, Math.floor(t0 * SR)), s1 = Math.min(N, Math.ceil((t0 + 0.26) * SR));
  for (let i = s0; i < s1; i++) {
    const dt = i / SR - t0;
    const e = smooth(dt / 0.006) * Math.exp(-dt / 0.10);
    const s = (Math.sin(2 * Math.PI * 68 * dt) * 0.95 + Math.sin(2 * Math.PI * 136 * dt) * 0.18) * 0.085 * e;
    L[i] += s; R[i] += s;
  }
}

// light shaker on offbeats
for (let b = 0; b * BEAT < DUR - 0.2; b++) {
  const t0 = b * BEAT + BEAT / 2;
  if (t0 < 1.8 || t0 > 15.4) continue;
  const s0 = Math.max(0, Math.floor(t0 * SR)), s1 = Math.min(N, Math.ceil((t0 + 0.09) * SR));
  for (let i = s0; i < s1; i++) {
    const dt = i / SR - t0;
    const e = smooth(dt / 0.003) * Math.exp(-dt / 0.028);
    const s = (rnd() * 2 - 1) * 0.011 * e;
    L[i] += s * 0.9; R[i] += s * 1.1;
  }
}

function panGains(pan) { const p = clamp(pan, -1, 1); return [Math.sqrt((1 - p) / 2), Math.sqrt((1 + p) / 2)]; }
function whoosh(t0, dur, amp, pan) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil((t0 + dur) * SR));
  const [gl, gr] = panGains(pan);
  let lp = 0;
  for (let i = start; i < end; i++) {
    const t = i / SR, u = (t - t0) / dur;
    const e = Math.pow(Math.sin(Math.PI * clamp(u, 0, 1)), 2.0);
    lp += ((rnd() * 2 - 1) - lp) * 0.18;
    const tone = Math.sin(2 * Math.PI * (420 + 420 * u) * (t - t0)) * 0.35;
    const s = (lp * 0.75 + tone) * amp * e;
    L[i] += s * gl; R[i] += s * gr;
  }
}
function impact(t0, amp) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil((t0 + 0.5) * SR));
  for (let i = start; i < end; i++) {
    const dt = i / SR - t0;
    const e = smooth(dt / 0.004);
    const low = Math.sin(2 * Math.PI * 82 * dt) * Math.exp(-dt / 0.13) * 0.8 + Math.sin(2 * Math.PI * 164 * dt) * Math.exp(-dt / 0.07) * 0.16;
    const s = low * amp * e;
    L[i] += s; R[i] += s;
  }
}
function chime(t0, f, amp, pan) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil((t0 + 1.1) * SR));
  const [gl, gr] = panGains(pan);
  for (let i = start; i < end; i++) {
    const dt = i / SR - t0;
    const e = smooth(dt / 0.004) * Math.exp(-dt / 0.25);
    const s = (Math.sin(2 * Math.PI * f * dt) + 0.25 * Math.sin(2 * Math.PI * f * 2 * dt + 0.3)) * amp * e;
    L[i] += s * gl; R[i] += s * gr;
  }
}
function riser(t0, t1, amp) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil(t1 * SR));
  for (let i = start; i < end; i++) {
    const t = i / SR, u = (t - t0) / (t1 - t0);
    const e = Math.pow(u, 2) * (1 - Math.pow(u, 6) * 0.25);
    const f = 330 * Math.pow(2.4, u);
    const s = Math.sin(2 * Math.PI * f * (t - t0)) * 0.28 * amp * e;
    L[i] += s * 0.8; R[i] += s * 1.0;
  }
}

// transition sound design (short, bright, no eerie sweeps)
whoosh(1.52, 0.42, 0.040, -0.38);
whoosh(4.92, 0.42, 0.045, 0.42);
whoosh(8.02, 0.42, 0.045, 0.36);
whoosh(10.88, 0.46, 0.040, -0.36);
whoosh(13.61, 0.46, 0.040, 0.28);
impact(2.05, 0.075); impact(5.35, 0.080); impact(8.43, 0.080); impact(11.43, 0.075); impact(14.20, 0.090);
chime(12.06, 659.25, 0.026, 0.34); chime(12.82, 783.99, 0.026, -0.30); chime(13.40, 880.0, 0.026, 0.18);
riser(13.45, 14.12, 0.040);

// master fades and normalize to -1.5 dBFS; keep stereo texture but center-safe
let peak = 0;
for (let i = 0; i < N; i++) {
  const t = i / SR;
  const f = smooth(t / 0.30) * smooth((DUR - t) / 0.65);
  L[i] *= f; R[i] *= f;
  peak = Math.max(peak, Math.abs(L[i]), Math.abs(R[i]));
}
const gain = 0.84 / peak;
let peakAfter = 0;
for (let i = 0; i < N; i++) { L[i] *= gain; R[i] *= gain; peakAfter = Math.max(peakAfter, Math.abs(L[i]), Math.abs(R[i])); }

const data = Buffer.alloc(N * 4);
for (let i = 0; i < N; i++) {
  data.writeInt16LE(Math.round(clamp(L[i], -1, 1) * 32767), i * 4);
  data.writeInt16LE(Math.round(clamp(R[i], -1, 1) * 32767), i * 4 + 2);
}
const header = Buffer.alloc(44);
header.write('RIFF', 0); header.writeUInt32LE(36 + data.length, 4); header.write('WAVE', 8); header.write('fmt ', 12);
header.writeUInt32LE(16, 16); header.writeUInt16LE(1, 20); header.writeUInt16LE(2, 22);
header.writeUInt32LE(SR, 24); header.writeUInt32LE(SR * 4, 28); header.writeUInt16LE(4, 32); header.writeUInt16LE(16, 34);
header.write('data', 36); header.writeUInt32LE(data.length, 40);
fs.writeFileSync(path.join(__dirname, 'soundtrack.wav'), Buffer.concat([header, data]));
console.log('wrote soundtrack.wav', (0.4 + data.length / 1e6).toFixed(2) + ' MB', 'peak', peakAfter.toFixed(3), 'gain', gain.toFixed(3));
