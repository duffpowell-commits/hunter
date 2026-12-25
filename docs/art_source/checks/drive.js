const {chromium}=require('/opt/node-tools/node_modules/playwright-core');const http=require('http'),fs=require('fs'),path=require('path');
const W='/home/user/work/ckpt/web',S='/home/user/work/ckpt/';
const T={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.png':'image/png'};
const srv=http.createServer((q,r)=>{const f=path.join(W,q.url.split('?')[0]);if(!fs.existsSync(f)||fs.statSync(f).isDirectory()){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':T[path.extname(f)]||'application/octet-stream'});fs.createReadStream(f).pipe(r)}).listen(8123);
(async()=>{const name=process.argv[2];const b=await chromium.launch({executablePath:'/root/.cache/puppeteer/chrome/linux-160.0.8195.19/chrome-linux64/chrome',args:['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader','--autoplay-policy=no-user-gesture-required']});
const c=await b.newContext({viewport:{width:422,height:195},hasTouch:true});const p=await c.newPage();p.on('console',m=>{if(/error|won't|warn/i.test(m.text()))console.log('C',m.text().slice(0,200))});
const shot=async n=>{await p.screenshot({path:S+'shots/'+name+'_'+n+'.png',timeout:120000});console.log('shot',n)};
if(process.argv[3]==='probe'){await p.goto('http://localhost:8123/index.html');await p.waitForTimeout(60000);
console.log(await p.evaluate(async()=>{const o=[];for(const d of await indexedDB.databases()){const db=await new Promise(r=>{const q=indexedDB.open(d.name);q.onsuccess=()=>r(q.result)});for(const s of db.objectStoreNames){const st=db.transaction(s).objectStore(s);const k=await new Promise(r=>{const q=st.getAllKeys();q.onsuccess=()=>r(q.result)});o.push(d.name+' v'+db.version+' '+s+' '+JSON.stringify(k)+' '+JSON.stringify([...st.indexNames]))}}return o.join('\n')}));await shot('first');}
else{
await p.goto('http://localhost:8123/index.html');await p.waitForTimeout(45000);
await p.goto('http://localhost:8123/index.icon.png');
const files={};for(const f of ['run.json','profile.json'])files[f]=[...fs.readFileSync(S+'files/'+name+'/'+f)];
await p.evaluate(async files=>{const db=await new Promise(r=>{const q=indexedDB.open('/userfs');q.onsuccess=()=>r(q.result)});const t=db.transaction('FILE_DATA','readwrite');const st=t.objectStore('FILE_DATA');for(const f in files)st.put({timestamp:new Date(),mode:33206,contents:new Uint8Array(files[f])},'/userfs/godot/app_userdata/Hunter/'+f);await new Promise(r=>t.oncomplete=r)},files);
await p.goto('http://localhost:8123/index.html');
for(let i=1;i<=1;i++){await p.waitForTimeout(50000);await shot('t'+i)}
const taps=(process.argv[3]||'').split(' ').filter(Boolean);let i=0;for(const a of taps){const [x,y,w]=a.split(',').map(Number);await p.touchscreen.tap(x,y);await p.waitForTimeout(w||15000);await shot('a'+(++i))}}
await b.close();srv.close()})().catch(e=>{console.log(e);process.exit(1)});
