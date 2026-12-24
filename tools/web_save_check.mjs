// Plays the browser build by touch and checks that a run ending in the middle of a save doesn't trip the browser's copy.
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
  // Dying is where the file goes and nothing takes its place. (NEW GAME saves the new run in the same moment: tried at
  // seven moments from 60 to 1300 ms after the tap on the old code, CI run 51480190654, and every copy finished.)
  await tap(65, 33, 3000);                     // PAUSE
  await p.evaluate((file) => new Promise((done, no) => {      // the same run with 1 HP and Vesper after him, so it ends soon
    window.hold = true;
    const o = indexedDB.open('/userfs');
    o.onsuccess = () => {
      const t = o.result.transaction('FILE_DATA', 'readwrite'), st = t.objectStore('FILE_DATA'), q = st.get(file);
      q.onsuccess = () => {
        const e = q.result, d = JSON.parse(new TextDecoder().decode(e.contents));
        d.hp = 1; d.realm.engaged = true;
        e.contents = new TextEncoder().encode(JSON.stringify(d));
        st.put(e, file);
      };
      t.oncomplete = () => { o.result.close(); done(); };
      t.onerror = no;
    };
  }), FILE);
  errors.length = 0;
  await p.goto(url);
  await nap(12000);
  await shot('title');
  await p.evaluate(() => { window.hold = true; });
  for (let i = 0; i < 20 && !(await p.evaluate(() => window.held.length)); i++) await tap(481, 78, 2000);      // CONTINUE
  await until(() => p.evaluate(() => window.held.length), 5000, 'the browser to start copying the save');
  await shot('fight');
  await nap(Number(process.env.DIE_MS || 75000));             // he stands still and dies while the copy waits
  await shot('game_over');
  await p.evaluate(() => window.letGo());
  await nap(100);
  const at_once = await kept();
  await nap(3000);
  const later = await kept();
  const say = (k) => (k ? `a run with ${k.hp} HP` : 'no run');
  console.log(`kept as the copy ends: ${say(at_once)}, 3 s later: ${say(later)}`);
  if (later) fail = 'a run is still kept: he never died, or his run came back';
  if (errors.length) fail = [fail, ...new Set(errors), at_once ? 'the ended run was still kept when the copy failed' : ''].filter(Boolean).join('\n  ');
} catch (e) { fail = String(e); }
await c.close();
server.close();
fs.rmSync(profile, { recursive: true, force: true });
console.log(fail ? `WEB SAVE FAILED\n  ${fail}` : 'WEB SAVE PASS (dying in the middle of a save: the copy finishes, and the run is gone)');
process.exit(fail ? 1 : 0);
