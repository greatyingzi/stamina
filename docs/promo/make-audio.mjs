#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SR = 48000;
const DUR = 18.0;
const N = Math.round(SR * DUR);
const L = new Float32Array(N);
const R = new Float32Array(N);
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const smooth = (x) => { x = clamp(x, 0, 1); return x * x * (3 - 2 * x); };
let seed = 0x5eed1234;
function rnd() { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }

// Chord map: [start, end, sub root, pad notes]
const chords = [
  { t0: -0.3, t1: 2.65, sub: 36.71, notes: [73.42, 110.0, 146.83, 174.61, 220.0, 261.63] }, // D minor
  { t0: 2.05, t1: 5.70, sub: 29.14, notes: [58.27, 87.31, 116.54, 146.83, 174.61, 220.0] }, // Bb major
  { t0: 5.10, t1: 9.30, sub: 43.65, notes: [43.65, 65.41, 87.31, 110.0, 130.81, 164.81] }, // F major
  { t0: 8.70, t1: 12.85, sub: 49.0, notes: [49.0, 73.42, 98.0, 116.54, 146.83, 196.0] }, // G minor
  { t0: 12.25, t1: 16.35, sub: 36.71, notes: [73.42, 110.0, 146.83, 174.61, 220.0, 261.63] }, // D minor
  { t0: 15.9, t1: 18.35, sub: 36.71, notes: [73.42, 110.0, 146.83, 185.0, 220.0, 293.66] } // D major
];
function chordEnv(t, c) {
  const a = smooth((t - c.t0) / 0.85);
  const b = smooth((c.t1 - t) / 0.85);
  return a * b;
}
for (const c of chords) {
  const start = Math.max(0, Math.floor(c.t0 * SR));
  const end = Math.min(N, Math.ceil(c.t1 * SR));
  for (let i = start; i < end; i++) {
    const t = i / SR;
    const ce = chordEnv(t, c);
    if (ce <= 0) continue;
    let l = 0, r = 0;
    for (let n = 0; n < c.notes.length; n++) {
      const f = c.notes[n];
      const p = 1.37 + n * 0.61;
      const a = 0.038 * (1.0 - n * 0.06);
      const left = Math.sin(2 * Math.PI * f * t + p) + 0.32 * Math.sin(2 * Math.PI * f * 1.003 * t + p + 0.8);
      const right = Math.sin(2 * Math.PI * f * t + p + 0.22) + 0.32 * Math.sin(2 * Math.PI * f * 0.997 * t + p + 1.1);
      l += left * a;
      r += right * a;
    }
    const subA = 0.13 * (1 - Math.exp(-t / 0.7)) * (1 + 0.14 * Math.sin(2 * Math.PI * 0.19 * t));
    const sub = Math.sin(2 * Math.PI * c.sub * t) + 0.22 * Math.sin(2 * Math.PI * c.sub * 2 * t + 0.35);
    L[i] += (l + sub * subA) * ce;
    R[i] += (r + sub * subA) * ce;
  }
}

// Airy noise bed
let lpL = 0, lpR = 0;
for (let i = 0; i < N; i++) {
  const t = i / SR;
  const nL = rnd() * 2 - 1, nR = rnd() * 2 - 1;
  lpL += (nL - lpL) * 0.055; lpR += (nR - lpR) * 0.055;
  const env = (0.5 + 0.5 * Math.sin(2 * Math.PI * 0.075 * t)) * smooth(t / 1.2) * smooth((DUR - t) / 1.3);
  L[i] += lpL * 0.022 * env;
  R[i] += lpR * 0.022 * env;
}

function panGains(pan) { const p = clamp(pan, -1, 1); return [Math.sqrt((1 - p) / 2), Math.sqrt((1 + p) / 2)]; }
function whoosh(t0, dur, amp, pan, f0, f1) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil((t0 + dur) * SR));
  const [gl, gr] = panGains(pan);
  for (let i = start; i < end; i++) {
    const t = i / SR, u = (t - t0) / dur;
    const e = Math.pow(Math.sin(Math.PI * clamp(u, 0, 1)), 2.2);
    const f = f0 * Math.pow(f1 / f0, u);
    const ph = 2 * Math.PI * (f0 * u + (f1 - f0) * u * u / 2) * dur;
    let s = Math.sin(ph) * 0.55 + Math.sin(ph * 1.47 + 0.6) * 0.18;
    s += (rnd() * 2 - 1) * 0.12 * (0.4 + 0.6 * u);
    L[i] += s * amp * e * gl;
    R[i] += s * amp * e * gr;
  }
}
function impact(t0, amp) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil((t0 + 0.85) * SR));
  for (let i = start; i < end; i++) {
    const t = i / SR, dt = t - t0;
    const low = Math.sin(2 * Math.PI * 55 * dt) * Math.exp(-dt / 0.20) * 0.8 + Math.sin(2 * Math.PI * 110 * dt) * Math.exp(-dt / 0.12) * 0.18;
    const click = (rnd() * 2 - 1) * Math.exp(-dt / 0.03) * 0.14;
    const s = (low + click) * amp;
    L[i] += s; R[i] += s;
  }
}
function chime(t0, f, amp, pan) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil((t0 + 1.4) * SR));
  const [gl, gr] = panGains(pan);
  for (let i = start; i < end; i++) {
    const dt = i / SR - t0;
    const s = (Math.sin(2 * Math.PI * f * dt) + 0.4 * Math.sin(2 * Math.PI * f * 1.5 * dt + 0.4)) * Math.exp(-dt / 0.32) * amp * smooth(dt / 0.015);
    L[i] += s * gl; R[i] += s * gr;
  }
}
function riser(t0, t1, amp) {
  const start = Math.max(0, Math.floor(t0 * SR)), end = Math.min(N, Math.ceil(t1 * SR));
  for (let i = start; i < end; i++) {
    const t = i / SR, u = (t - t0) / (t1 - t0);
    const f = 130 * Math.pow(9, u);
    const e = Math.pow(u, 2.1) * (1 - Math.pow(u, 7) * 0.3);
    const s = (Math.sin(2 * Math.PI * f * u * (t1 - t0)) * 0.35 + Math.sin(2 * Math.PI * f * 1.5 * u * (t1 - t0) + 0.4) * 0.14 + (rnd() * 2 - 1) * 0.05) * e * amp;
    L[i] += s * 0.6; R[i] += s * 0.9;
  }
}

// transition whooshes and impacts, aligned to the visual beats
whoosh(1.62, 0.78, 0.06, -0.35, 260, 1100);
whoosh(4.95, 0.78, 0.07, 0.42, 220, 950);
whoosh(8.25, 0.86, 0.075, 0.38, 240, 1200);
whoosh(11.78, 0.85, 0.07, -0.42, 300, 1000);
whoosh(15.62, 0.80, 0.065, 0.25, 220, 1200);
impact(2.42, 0.16); impact(5.92, 0.17); impact(9.20, 0.17); impact(12.73, 0.16); impact(16.50, 0.18);
chime(13.78, 880, 0.030, 0.35); chime(14.66, 1046.5, 0.030, -0.25);
riser(15.25, 16.45, 0.045);

// gentle rhythmic pulse (2 Hz) very low level
for (let i = 0; i < N; i++) {
  const t = i / SR;
  const ph = (t * 1.2) % 1;
  const pulse = Math.exp(-ph * 18) * Math.sin(2 * Math.PI * 47 * t) * 0.018 * smooth(t / 1.5) * smooth((DUR - t) / 1.0);
  L[i] += pulse; R[i] += pulse * 0.9;
}

// master fade + peak normalize to -1.5 dBFS
let peak = 0;
for (let i = 0; i < N; i++) { const t = i / SR; const f = smooth(t / 0.35) * smooth((DUR - t) / 0.9); L[i] *= f; R[i] *= f; peak = Math.max(peak, Math.abs(L[i]), Math.abs(R[i])); }
const gain = 0.84 / peak;
let peakAfter = 0;
for (let i = 0; i < N; i++) { L[i] *= gain; R[i] *= gain; peakAfter = Math.max(peakAfter, Math.abs(L[i]), Math.abs(R[i])); }

// 16-bit PCM WAV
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
