// Plays the browser build by touch and checks that a run ending in the middle of a save doesn't trip the browser's copy.
// A browser keeps files in memory and copies the changed ones to its own storage a moment later. If a file it is about to
// copy has been removed meanwhile, the copy fails ("Failed to save IDB file system") and the run you ended is still kept.
// Found in Wildmade (pocket-fight 04a8858). CI runs this on the exported build, with the runner's own Chrome:
//   npm i --no-save playwright-core@1.66.1 && node tools/web_save_check.mjs build/web     -> WEB SAVE PASS
// It proves each step (Codex on c052784): the copy was waiting before he died, that same copy then finished without an
// error, the browser keeps an EMPTY file (not a missing one, not a failed read), and after closing the browser and
// opening it again there's no run to continue.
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
let c, p;
const open = async () => {
  c = await chromium.launchPersistentContext(profile, { executablePath: process.env.CHROME || '/usr/bin/google-chrome',
    viewport: { width: 640, height: 360 }, hasTouch: true, isMobile: true,
    args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  p = c.pages()[0];
  p.on('console', (m) => { if (/SCRIPT ERROR|Failed to save/.test(m.text())) errors.push(m.text().slice(0, 200)); });
  // While window.hold is on, the browser lists its files and then waits before it copies the changed ones: a slow phone's
  // storage. Each copy gets a number, and the transaction it opens carries it, so window.wrote says which copy wrote what,
  // each once that transaction has committed.
  await p.addInitScript(() => {
    window.held = [];
    window.wrote = [];
    window.copies = 0;
    window.copy = 0;           // the copy running right now
    window.letGo = () => { window.hold = false; window.held.splice(0).forEach((f) => f()); };
    const real = IDBIndex.prototype.openKeyCursor;
    IDBIndex.prototype.openKeyCursor = function (...a) {
      const q = real.apply(this, a), out = {};
      q.onsuccess = (e) => {
        if (e.target.result) return out.onsuccess(e);
        const id = ++window.copies;
        const go = () => { window.copy = id; try { out.onsuccess({ target: { result: null } }); } finally { window.copy = 0; } };
        go.id = id;
        return window.hold ? window.held.push(go) : go();
      };
      q.onerror = (e) => out.onerror && out.onerror(e);
      return out;
    };
    const begin = IDBDatabase.prototype.transaction;
    IDBDatabase.prototype.transaction = function (...a) { const t = begin.apply(this, a); t.copy = window.copy; return t; };
    const put = IDBObjectStore.prototype.put;
    IDBObjectStore.prototype.put = function (v, k) {
      const size = v && v.contents ? v.contents.length : -1;
      this.transaction.addEventListener('complete', () => window.wrote.push([String(k), size, this.transaction.copy]));
      return put.call(this, v, k);
    };
  });
};
// What the browser itself keeps, not what the game thinks: { is: 'missing' | 'empty' | 'run', run }. A read that fails throws.
const kept = () => p.evaluate((file) => new Promise((ok, no) => {
  const o = indexedDB.open('/userfs');
  o.onerror = () => no(new Error('the browser storage would not open'));
  o.onsuccess = () => {
    const db = o.result;
    if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); return ok(null); }
    const q = db.transaction('FILE_DATA').objectStore('FILE_DATA').get(file);
    q.onsuccess = () => { db.close(); ok(q.result ? new TextDecoder().decode(q.result.contents) : null); };
    q.onerror = () => { db.close(); no(new Error('the browser storage would not read')); };
  };
}), FILE).then((t) => (t === null ? { is: 'missing' } : t === '' ? { is: 'empty' } : { is: 'run', run: JSON.parse(t) }));
const say = (k) => (k.is === 'run' ? `a run with ${k.run.hp} HP` : k.is === 'empty' ? 'an empty file' : 'no file');
const tap = async (x, y, ms) => { await p.touchscreen.tap(x, y); await nap(ms); };
const shot = async (n) => { if (shots) { fs.mkdirSync(shots, { recursive: true }); await p.screenshot({ path: `${shots}/web_save_${n}.png`, timeout: 60000 }).catch(() => {}); } };
const until = async (test, ms, name) => {
  for (const t = Date.now(); Date.now() - t < ms; await nap(200)) { const v = await test(); if (v) return v; }
  await shot('stuck');
  throw new Error('waited too long for ' + name);
};
const must = (ok, what) => { if (!ok) throw new Error(what); };
// SKIP the cold open, then the first button on the title, until a run is kept.
const firstRun = async () => {
  for (const t0 = Date.now(); (await kept()).is !== 'run';) {
    if (Date.now() - t0 > 240000) { await shot('stuck'); throw new Error('no save in 4 minutes'); }
    await tap(575, 43, 1500);
    if ((await kept()).is === 'run') break;
    await tap(481, 108, 2500);
  }
  return (await kept()).run;
};

let fail = '';
try {
  await open();
  await p.goto(url);
  await firstRun();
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
  await p.evaluate(() => { window.hold = true; window.wrote = []; });
  for (let i = 0; i < 20 && !(await p.evaluate(() => window.held.length)); i++) await tap(481, 78, 2000);      // CONTINUE
  await until(() => p.evaluate(() => window.held.length), 5000, 'the browser to start copying the save');
  await shot('fight');
  await nap(Number(process.env.DIE_MS || 75000));             // he stands still and dies while the copy waits
  await shot('game_over');
  const before = await kept();
  must(before.is === 'run' && before.run.hp === 1, `before the copy goes on, the 1 HP run should be kept, not ${say(before)}`);
  must((await p.evaluate((f) => [window.held.length, window.wrote.filter((w) => w[0] === f).length], FILE)).join() === '1,0', 'one copy should be waiting, and none should have written the run yet');
  const id = await p.evaluate(() => window.held[0].id);
  await p.evaluate(() => window.letGo());
  const wrote = await until(() => p.evaluate(([f, n]) => window.wrote.filter((w) => w[0] === f && w[2] === n)[0], [FILE, id]), 8000,
    'the waiting copy itself to write the run file' + (errors.length ? ` (${errors[0]})` : ''));
  must(!errors.length, errors.join('\n  '));
  must(wrote[1] === 0, `the copy wrote ${wrote[1]} bytes: he never died, or his run came back`);
  const after = await kept();
  must(after.is === 'empty', `the copy finished, and the browser keeps ${say(after)}`);
  await nap(3000);
  console.log(`dying: the copy that was waiting (number ${id}) wrote the run file and finished, and the browser keeps ${say(await kept())}`);
  // Close the browser for good and open it again: no run came back, and the first button starts a new one.
  await c.close();
  await open();
  await p.goto(url);
  await nap(12000);
  await shot('reopened');
  const again = await kept();
  must(again.is === 'empty', `after closing and opening the browser it keeps ${say(again)}`);
  const next = await firstRun();
  must(next.hp > 1, `after closing and opening the browser, the ended run came back with ${next.hp} HP`);
  must(!errors.length, errors.join('\n  '));
  console.log(`opened again: no run to continue, and a new one starts with ${next.hp} HP`);
} catch (e) { fail = [String(e), ...new Set(errors)].join('\n  '); }
await c.close();
server.close();
fs.rmSync(profile, { recursive: true, force: true });
console.log(fail ? `WEB SAVE FAILED\n  ${fail}` : 'WEB SAVE PASS (dying in the middle of a save: that copy finishes, the run is gone, and it stays gone after a restart)');
process.exit(fail ? 1 : 0);
