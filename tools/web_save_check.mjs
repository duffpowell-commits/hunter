// Plays the browser build by touch and checks that starting over in the middle of a save doesn't trip the browser's copy.
// A browser keeps files in memory and copies the changed ones to its own storage a moment later. If a file it is about to
// copy has been removed meanwhile, the copy fails ("Failed to save IDB file system") and the run you ended is still kept.
// Found in Wildmade (pocket-fight 04a8858). CI runs this on the exported build, with the runner's own Chrome:
//   npm i --no-save playwright-core@1.66.1 && node tools/web_save_check.mjs build/web     -> WEB SAVE PASS
import { chromium } from 'playwright-core';
import fs from 'fs';
import http from 'http';
import os from 'os';
import path from 'path';

const root = path.resolve(process.argv[2] || 'build/web');
const shots = process.argv[3] || '';
const FILE = '/userfs/godot/app_userdata/Hunter/run.json';
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((q, r) => {
  const f = path.join(root, path.normalize(decodeURIComponent(q.url.split('?')[0])));
  if (!f.startsWith(root) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); }
  r.writeHead(200, { 'Content-Type': TYPES[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(r);
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const url = `http://127.0.0.1:${server.address().port}/index.html`;
const nap = (ms) => new Promise((r) => setTimeout(r, ms));
const errors = [];
const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'websave-'));
const c = await chromium.launchPersistentContext(profile, { executablePath: process.env.CHROME || '/usr/bin/google-chrome',
  viewport: { width: 640, height: 360 }, hasTouch: true, isMobile: true,
  args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const p = c.pages()[0];
p.on('console', (m) => { if (/SCRIPT ERROR|Failed to save/.test(m.text())) errors.push(m.text().slice(0, 200)); });
// While window.hold is on, the browser lists its files and then waits before it copies the changed ones: a slow phone's storage.
await p.addInitScript(() => {
  window.held = [];
  window.letGo = () => { window.hold = false; window.held.splice(0).forEach((f) => f()); };
  const real = IDBIndex.prototype.openKeyCursor;
  IDBIndex.prototype.openKeyCursor = function (...a) {
    const q = real.apply(this, a), out = {};
    q.onsuccess = (e) => {
      if (e.target.result) return out.onsuccess(e);
      const go = () => out.onsuccess({ target: { result: null } });
      return window.hold ? window.held.push(go) : go();
    };
    q.onerror = (e) => out.onerror && out.onerror(e);
    return out;
  };
});
// What the browser itself keeps, not what the game thinks: null = no run, else the saved run.
const kept = () => p.evaluate((file) => new Promise((r) => {
  const o = indexedDB.open('/userfs');
  o.onerror = () => r('');
  o.onsuccess = () => {
    const db = o.result;
    if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); return r(''); }
    const q = db.transaction('FILE_DATA').objectStore('FILE_DATA').get(file);
    q.onsuccess = () => { db.close(); r(q.result ? new TextDecoder().decode(q.result.contents) : ''); };
    q.onerror = () => { db.close(); r(''); };
  };
}), FILE).then((t) => (t === '' ? null : JSON.parse(t)));
const tap = async (x, y, ms) => { await p.touchscreen.tap(x, y); await nap(ms); };
const shot = async (n) => { if (shots) { fs.mkdirSync(shots, { recursive: true }); await p.screenshot({ path: `${shots}/web_save_${n}.png`, timeout: 60000 }).catch(() => {}); } };
const until = async (test, ms, name) => {
  for (const t = Date.now(); Date.now() - t < ms; await nap(200)) { const v = await test(); if (v) return v; }
  await shot('stuck');
  throw new Error('waited too long for ' + name);
};

let fail = '';
try {
  await p.goto(url);
  const t0 = Date.now();
  while (!(await kept())) {                    // SKIP the cold open, then NEW GAME, until the first save is kept
    if (Date.now() - t0 > 240000) { await shot('stuck'); throw new Error('no first save in 4 minutes'); }
    await tap(575, 43, 1500);
    if (await kept()) break;
    await tap(481, 108, 2500);
  }
  // The new run saves soon after it starts, which hides the gap, so let the copy go on at several moments after NEW GAME.
  for (const gap of [60, 150, 250, 400, 600, 900, 1300]) {
    await tap(65, 33, 2500);                   // PAUSE
    const before = await until(kept, 20000, 'a saved run');
    await shot(`paused_${gap}`);
    await p.evaluate(() => { window.hold = true; });
    await tap(320, 265, 300);                  // QUIT TO TITLE saves the run
    await until(() => p.evaluate(() => window.held.length), 30000, 'the browser to start copying the save');
    await nap(5000);
    await shot(`title_${gap}`);
    const ended = Date.now() / 1000;
    await tap(481, 143, gap);                  // NEW GAME ends the old run while the copy is still waiting
    await p.evaluate(() => window.letGo());
    await nap(150);
    const now = await kept();
    const said = [...new Set(errors)].join(' | ');
    console.log(`let go ${gap} ms after NEW GAME: ended run saved ${(ended - before._saved_at).toFixed(1)} s before, kept now: ${now ? (now._saved_at < ended ? 'THE ENDED RUN' : 'the new run') : 'no run'}${said ? ', the browser said: ' + said : ''}`);
    if (errors.length) { fail = said + (now && now._saved_at < ended ? '\n  the run you ended is still kept' : ''); break; }
    await until(async () => { const k = await kept(); return k && k._saved_at > ended; }, 60000, 'the new run to save');
    await nap(1500);
  }
} catch (e) { fail = String(e); }
await c.close();
server.close();
fs.rmSync(profile, { recursive: true, force: true });
console.log(fail ? `WEB SAVE FAILED\n  ${fail}` : 'WEB SAVE PASS (NEW GAME in the middle of a save, seven times: every copy finishes)');
process.exit(fail ? 1 : 0);
