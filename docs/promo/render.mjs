#!/usr/bin/env node
import { spawn } from 'node:child_process';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const HTML = path.join(__dirname, 'promo.html');
const PORT = Number(process.env.PROMO_PORT || 9333);
const QUALITY = Number(process.env.PROMO_QUALITY || 95);

function arg(name, fallback) {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : fallback;
}
const mode = arg('--mode', 'preview');
const outDir = path.resolve(arg('--outdir', path.join(__dirname, mode === 'full' ? 'frames' : 'preview')));
const fps = Number(arg('--fps', '30'));
const duration = Number(arg('--duration', '18'));
const quality = Number(arg('--quality', String(QUALITY)));

let times = [];
if (mode === 'preview') {
  const raw = arg('--times', '0,0.6,1.2,1.8,2.4,3,3.8,4.6,5.2,5.8,6.4,7.2,8,8.6,9.2,9.8,10.4,11.2,12,12.6,13.2,13.8,14.4,15,15.6,16.2,16.8,17.4,17.9');
  times = raw.split(',').map(Number);
} else if (mode === 'full') {
  const total = Math.round(duration * fps);
  const startFrame = Number(arg('--start', '0'));
  for (let i = startFrame; i < total; i++) times.push(i / fps);
} else if (mode === 'single') {
  times = [Number(arg('--time', '0'))];
}
await fs.mkdir(outDir, { recursive: true });

const userData = '/tmp/stamina-promo-chrome-' + process.pid;
const chrome = spawn(CHROME, [
  '--headless=new',
  '--remote-debugging-port=' + PORT,
  '--user-data-dir=' + userData,
  '--window-size=1920,1080',
  '--hide-scrollbars',
  '--force-device-scale-factor=1',
  '--allow-file-access-from-files',
  '--disable-background-timer-throttling',
  '--disable-renderer-backgrounding',
  '--disable-backgrounding-occluded-windows',
  '--no-first-run',
  '--no-default-browser-check',
  '--disable-dev-shm-usage',
  'about:blank'
], { stdio: 'ignore' });

const sleep = (ms) => new Promise(r => setTimeout(r, ms));
async function getJSON(url) {
  for (let i = 0; i < 80; i++) {
    try { const r = await fetch(url); if (r.ok) return await r.json(); } catch (e) {}
    await sleep(150);
  }
  throw new Error('Chrome DevTools endpoint not ready: ' + url);
}
const version = await getJSON('http://127.0.0.1:' + PORT + '/json/version');
const list = await getJSON('http://127.0.0.1:' + PORT + '/json/list');
const page = list.find(p => p.type === 'page');
if (!page) throw new Error('No page target');
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((resolve, reject) => { ws.onopen = resolve; ws.onerror = reject; });

let nextId = 1;
const pending = new Map();
ws.onmessage = (ev) => {
  const msg = JSON.parse(ev.data);
  if (msg.id && pending.has(msg.id)) {
    const { resolve, reject } = pending.get(msg.id);
    pending.delete(msg.id);
    if (msg.error) reject(new Error(JSON.stringify(msg.error)));
    else resolve(msg.result);
  }
};
function send(method, params = {}) {
  return new Promise((resolve, reject) => {
    const id = nextId++;
    pending.set(id, { resolve, reject });
    ws.send(JSON.stringify({ id, method, params }));
  });
}
async function evaluate(expression, awaitPromise = false) {
  const r = await send('Runtime.evaluate', { expression, awaitPromise, returnByValue: true });
  if (r.exceptionDetails) throw new Error('eval: ' + JSON.stringify(r.exceptionDetails));
  return r.result && r.result.value;
}

await send('Page.enable');
await send('Runtime.enable');
await send('Emulation.setDeviceMetricsOverride', { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false });
await send('Page.navigate', { url: 'file://' + HTML });
await sleep(500);
for (let i = 0; i < 50; i++) {
  const ready = await evaluate('document.readyState');
  if (ready === 'complete') break;
  await sleep(150);
}
await evaluate('document.fonts.ready.then(() => true)', true);
await evaluate('Promise.all(Array.from(document.images).map(img => img.complete ? (img.decode ? img.decode().catch(() => true) : true) : new Promise(r => { img.onload = r; img.onerror = r; }))).then(() => true)', true);
await sleep(200);
console.log('page ready; ' + times.length + ' frames -> ' + outDir);

let done = 0;
let fileIndex = mode === 'full' ? Number(arg('--start', '0')) : 0;
for (const t of times) {
  await evaluate('window.setTime(' + t + '); requestAnimationFrame(() => requestAnimationFrame(() => true))', true);
  const r = await send('Page.captureScreenshot', { format: 'jpeg', quality, fromSurface: true, captureBeyondViewport: false });
  const data = Buffer.from(r.data, 'base64');
  let name;
  if (mode === 'full') { name = 'frame_' + String(fileIndex).padStart(5, '0') + '.jpg'; fileIndex++; }
  else if (mode === 'single') name = 'frame.jpg';
  else name = 't_' + t.toFixed(2).replace('.', '_') + '.jpg';
  await fs.writeFile(path.join(outDir, name), data);
  done++;
  if (done % 30 === 0 || mode !== 'full') console.log('rendered ' + done + '/' + times.length + ' @ ' + t.toFixed(2) + 's');
  if (mode === 'full') await sleep(4);
}
console.log('done: ' + done + ' frames');
ws.close();
chrome.kill('SIGTERM');
await sleep(300);
await fs.rm(userData, { recursive: true, force: true }).catch(() => {});
