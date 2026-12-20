'use strict';
const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path'), crypto = require('node:crypto');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const cache = new Map();
function load(name) {
  if (cache.has(name)) return cache.get(name);
  const exports = {}; cache.set(name, exports);
  const source = fs.readFileSync(path.join(__dirname, '../harmony/entry/src/main/ets/core', name + '.ts'), 'utf8');
  new Function('exports', 'require', ts.transpileModule(source, { compilerOptions: { target: ts.ScriptTarget.ES2020, module: ts.ModuleKind.CommonJS } }).outputText)(exports, name => load(name.replace('./', ''))); return exports;
}
const { Offline } = load('Offline'), { articleResources, cssResources, trustedResource, mobileSections, readerHtml } = load('Reader');
const { DownloadError } = load('Offline');
test('durable retries remain pending while continuous transfer only retains immediately runnable work',()=>{
  const {activeDownloadWork,immediateDownloadWork}=load('Offline');
  assert.equal(activeDownloadWork([{status:'failed',nextAttempt:91000}]),true);
  assert.equal(activeDownloadWork([{status:'queued'}]),true);
  assert.equal(activeDownloadWork([{status:'downloading'}]),true);
  for(const status of ['failed','cancelled','ready','waiting'])assert.equal(activeDownloadWork([{status,nextAttempt:status==='failed'?0:91000}]),false);
  assert.equal(immediateDownloadWork([{status:'failed',nextAttempt:91000}],1000),false);
  assert.equal(immediateDownloadWork([{status:'queued'}],1000,91000),false);
  assert.equal(immediateDownloadWork([{status:'queued'}],91000,91000),true);
  assert.equal(immediateDownloadWork([{status:'downloading'}],1000),true);
});
test('background scheduling submits one-shot pending work alongside periodic recovery and replaces stale requests',async()=>{
  const works=[],started=[],stopped=[];
  const native={NetworkType:{NETWORK_TYPE_WIFI:1,NETWORK_TYPE_ANY:0},obtainAllWorks:async()=>works.slice(),
    startWork:work=>{started.push(work);works.push(work);},stopWork:work=>{stopped.push(work.workId);works.splice(works.indexOf(work),1);}};
  const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/DownloadScheduler.ets'),'utf8');
  const exports={};new Function('exports','require',ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,()=>({default:native}));
  const scheduler=exports.DownloadScheduler;
  await scheduler.schedule('test.bundle',true,true);assert.deepEqual(started.map(x=>x.workId),[1041,1042]);
  assert.equal(works.find(x=>x.workId===1042).isRepeat,false);assert.equal(works.find(x=>x.workId===1042).networkType,1);
  await scheduler.schedule('test.bundle',true,true);assert.deepEqual(stopped,[1042]);assert.equal(started.filter(x=>x.workId===1041).length,1);
  await scheduler.schedule('test.bundle',false,true);assert.equal(works.length,2);assert.ok(works.every(x=>x.networkType===0));
  await scheduler.schedule('test.bundle',false,false);assert.deepEqual(works.map(x=>x.workId),[1041]);
});
const { mathScriptResources,isMathScript }=load('MathResources');
const mathUrl='https://meta.wikimedia.org/api/rest_v1/data/javascript/mobile/mathjax';
const mathRegistry='F.dynamicFiles=Base.defineDynamicFiles([["latin",{normal:[[192,214]]}],["script",{normal:[65]}],["calligraphic",{normal:[66]}]]);const cfg={fontName:"mathjax-newcm",DefaultFont:F};throw Error("must never execute downloaded code");';
const origin = 'https://en.wikipedia.org'; const image = 'https://upload.wikimedia.org/a.png';
const document = (title = 'Earth', html = `<img src="${image}">`) => ({ page: { title, language: 'en', revision: 7, pageId: 1, description: '', thumbnail: '' }, html, sections: [], format: 'mobile-html' });
class Disk { value = ''; fail = false; async read() { return this.value; } async write(v) { if (this.fail) throw Error('disk full'); this.value = v; } }
class Objects {
  data = new Map();
  async put(url, bytes, mime) { const key = crypto.createHash('sha256').update(Buffer.from(bytes)).digest('hex'); this.data.set(key, Buffer.from(bytes)); return { url, key, bytes: bytes.byteLength, mime }; }
  async verify(r) { const b = this.data.get(r.key); return !!b && b.length === r.bytes && crypto.createHash('sha256').update(b).digest('hex') === r.key; }
  async collect(keys) { for (const key of this.data.keys()) if (!keys.includes(key)) this.data.delete(key); }
}
class Network {
  calls = []; fail = ''; paused = null;
  async download(url) { this.calls.push(url); if (this.paused) await this.paused; if (this.fail === url) throw Error('connection lost'); const css = url.endsWith('.css'); const text = css ? '@import "nested.css";b{background:url(https://upload.wikimedia.org/a.png)}' : url; const bytes = new TextEncoder().encode(text).buffer; return { bytes, mime: css ? 'text/css' : 'image/png', text }; }
}
async function setup(quota) { const disk = new Disk(), objects = new Objects(), network = new Network(), offline = new Offline(disk, objects, network, () => {}, quota); await offline.open(); return { disk, objects, network, offline }; }
test('MathJax glyph dependencies are parsed without evaluating scripts or accepting external font URLs',()=>{
  const urls=mathScriptResources(mathRegistry,mathUrl);assert.equal(urls.length,3);assert(urls.every(url=>url.startsWith(mathUrl+'/fonts/mathjax-newcm-font/svg/dynamic/')));assert(urls.some(url=>url.endsWith('/calligraphic.js')));
  assert.equal(isMathScript('https://evil.example/mathjax'),false);assert.deepEqual(mathScriptResources(mathRegistry,'https://evil.example/mathjax'),[]);
  assert.throws(()=>mathScriptResources('unrecognized new bundle',mathUrl),/dependencies/);
  assert.throws(()=>mathScriptResources(mathRegistry.replace(']]);const',']);const'),mathUrl),/registry/);
});
test('offline math remains incomplete until every dynamic glyph script commits, then reopens without network',async()=>{
  const {offline,disk,objects,network}=await setup(),doc=document('Mathematics','<script src="'+mathUrl+'"></script><math><mi>A</mi></math>'),urls=mathScriptResources(mathRegistry,mathUrl);
  network.fail=urls[2];const original=network.download.bind(network);network.download=async url=>url===mathUrl?{text:mathRegistry,mime:'text/javascript',bytes:new TextEncoder().encode(mathRegistry).buffer}:original(url);
  await offline.enqueue(doc,origin);offline.start();await offline.idle();assert.equal(offline.status(doc.page),'failed');assert.equal(await offline.document(doc.page),null);
  network.fail='';await offline.retry('en:Mathematics');await offline.idle();assert.equal(offline.status(doc.page),'ready');assert(urls.every(url=>offline.record(url,doc.page,7)));
  const reopened=new Offline(disk,objects,{download:async()=>{throw Error('offline');}});await reopened.open();assert.equal((await reopened.document(doc.page)).page.title,'Mathematics');assert(urls.every(url=>reopened.record(url,doc.page,7)));
});
test('schema upgrade re-expands a cached math bundle at the same article revision',async()=>{
  const {offline,disk,objects,network}=await setup(),doc=document('Mathematics','<script src="'+mathUrl+'"></script>');
  const original=network.download.bind(network);network.download=async url=>url===mathUrl?{text:mathRegistry,mime:'text/javascript',bytes:new TextEncoder().encode(mathRegistry).buffer}:original(url);
  await offline.enqueue(doc,origin);offline.start();await offline.idle();let old=JSON.parse(disk.value);old.jobs[0].resourceSchema=4;old.jobs[0].resources=old.jobs[0].resources.filter(r=>r.url===mathUrl);disk.value=JSON.stringify(old);
  const reopened=new Offline(disk,objects,network);await reopened.open();assert.equal(reopened.status(doc.page),'queued');assert.equal((await reopened.document(doc.page)).page.title,'Mathematics');reopened.start();await reopened.idle();assert.equal(reopened.status(doc.page),'ready');assert(mathScriptResources(mathRegistry,mathUrl).every(url=>reopened.record(url,doc.page,7)));
});
const { mediaInfoUrl, parseMediaInfo } = load('MediaMetadata');
function mediaDocument() { const doc=document('Ada Lovelace');doc.media=[{title:'File:Ada_Lovelace.png',type:'image',showInGallery:true,sources:[]}];return doc; }
function metadataReply(info={url:image,thumburl:'https://upload.wikimedia.org/gallery.png',mime:'image/png',extmetadata:{Artist:{value:'<b>Ada</b>'},LicenseShortName:{value:'CC BY-SA 4.0'}}}) {
  const text=JSON.stringify({query:{pages:[{title:'File:Ada Lovelace.png',imageinfo:[info]}]}});
  return {text,bytes:new TextEncoder().encode(text).buffer,mime:'application/json; charset=utf-8'};
}
test('gallery attribution and its full display thumbnail are durable transitive resources without an earlier gallery visit',async()=>{
  const {offline,disk,objects,network}=await setup(),doc=mediaDocument(),url=mediaInfoUrl(doc.page,doc.media[0].title);
  const download=network.download.bind(network);network.download=async value=>value===url?metadataReply():download(value);
  await offline.enqueue(doc,origin);offline.start();await offline.idle();assert.equal(offline.status(doc.page),'ready');
  const record=offline.record(url,doc.page,doc.page.revision);assert.ok(record);assert.ok(offline.record('https://upload.wikimedia.org/gallery.png'));
  const details=parseMediaInfo(objects.data.get(record.key).toString());assert.equal(details.artist,'Ada');assert.equal(details.license,'CC BY-SA 4.0');
  const reopened=new Offline(disk,objects,{download:async()=>{throw Error('network unavailable');}});await reopened.open();
  assert.equal((await reopened.document(doc.page)).page.title,doc.page.title);assert.ok(reopened.record(url,doc.page,doc.page.revision));
  assert.equal(mediaInfoUrl(doc.page,'File:Ada Lovelace.png'),url);
});
test('old complete downloads upgrade at the same revision and remain readable when metadata is invalid',async()=>{
  const {offline,disk,objects,network}=await setup(),doc=mediaDocument();doc.media=[];
  await offline.enqueue(doc,origin);offline.start();await offline.idle();
  const legacy=JSON.parse(disk.value);delete legacy.jobs[0].resourceSchema;legacy.jobs[0].document=mediaDocument();disk.value=JSON.stringify(legacy);
  const reopened=new Offline(disk,objects,network);await reopened.open();assert.equal(reopened.status(doc.page),'queued');
  assert.equal((await reopened.document(doc.page)).page.revision,7);reopened.start();await reopened.idle();
  assert.equal(reopened.status(doc.page),'failed');assert.equal((await reopened.document(doc.page)).page.revision,7);
  const url=mediaInfoUrl(doc.page,'File:Ada Lovelace.png'),download=network.download.bind(network);
  network.download=async value=>value===url?metadataReply():download(value);await reopened.retry('en:Ada Lovelace');await reopened.idle();
  assert.equal(reopened.status(doc.page),'ready');assert.equal(reopened.snapshot()[0].committed,undefined);
});
test('video metadata without a thumbnail does not make the video stream a mandatory download',async()=>{
  const {offline,network}=await setup(),doc=mediaDocument();doc.media=[{title:'File:Movie.webm',type:'video',showInGallery:true,sources:[]}];
  const url=mediaInfoUrl(doc.page,'File:Movie.webm',true),download=network.download.bind(network);
  network.download=async value=>value===url?metadataReply({url:'https://upload.wikimedia.org/movie.webm',mime:'video/webm'}):download(value);
  await offline.enqueue(doc,origin);offline.start();await offline.idle();assert.equal(offline.status(doc.page),'ready');
  assert.ok(!offline.snapshot()[0].resources.some(item=>item.url.endsWith('movie.webm')));
});
test('API errors and missing media metadata cannot be recorded as a complete attribution',()=>{
  assert.throws(()=>parseMediaInfo('{"error":{"code":"badvalue"}}'),/badvalue/);
  assert.throws(()=>parseMediaInfo('{"query":{"pages":[{"missing":true}]}}'),/unavailable/);
});
test('PCS recommendations use its exact query encoding and download returned images for offline rendering',async()=>{
  const {relatedUrl,readerResources}=load('ReaderResources'),doc=document('Ada Lovelace', '<html><head><script src="https://meta.wikimedia.org/api/rest_v1/data/javascript/mobile/pcs"></script></head><body></body></html>');
  const params=new URLSearchParams({format:'json',formatversion:2,origin:'*',action:'query',prop:'pageimages|description|info',inprop:'varianttitles',piprop:'thumbnail',pithumbsize:250,pilimit:3,generator:'search',gsrsearch:'morelike:Ada Lovelace',gsrnamespace:0,gsrlimit:3,gsrqiprofile:'classic_noboostlinks',uselang:'content',smaxage:86400,maxage:86400});
  assert.equal(relatedUrl(doc.page),origin+'/w/api.php?'+params.toString());
  assert.equal(readerResources(doc)[0],origin+'/api/rest_v1/data/i18n/pcs');
  const {offline,network}=await setup(),download=network.download.bind(network);
  network.download=async url=>{if(url===relatedUrl(doc.page)){const text=JSON.stringify({query:{pages:[{thumbnail:{source:image}},{thumbnail:{source:'https://evil.example/no.png'}}]}});return {text,bytes:new TextEncoder().encode(text).buffer,mime:'application/json'};}return download(url);};
  await offline.enqueue(doc,origin);offline.start();await offline.idle();assert.equal(offline.status(doc.page),'ready');assert.ok(offline.record(image));assert.ok(!network.calls.includes('https://evil.example/no.png'));
});
test('resource graph includes PCS, lazy images, every srcset density, styles and CSS relatives, excluding links and hostile hosts', () => {
  const html = '<link rel="stylesheet" href="//meta.wikimedia.org/a.css"><script src="//meta.wikimedia.org/pcs.js"></script><span data-src="//upload.wikimedia.org/a.png" data-srcset="//upload.wikimedia.org/b.png 2x"></span><a href="/wiki/Moon">Moon</a><img src="https://evil.example/a"><style>.a{background:url(/a.svg)}</style>';
  assert.deepEqual(articleResources(html, origin + '/wiki/Earth'), ['https://meta.wikimedia.org/a.css', 'https://meta.wikimedia.org/pcs.js', image, 'https://upload.wikimedia.org/b.png', origin + '/a.svg']);
  assert.deepEqual(cssResources('@import "../base.css";a{src:url(./font.woff2)}', origin + '/styles/a.css'), [origin + '/base.css', origin + '/styles/font.woff2']);
  assert.equal(trustedResource('https://en.wikipedia.org.evil.com/a'), false);
  assert.equal(trustedResource('https://en.wikipedia.org@evil.com/a'), false);
});
test('streaming video and audio do not become mandatory offline objects; poster and picture sources still do', () => {
  assert.deepEqual(articleResources('<video src="https://upload.wikimedia.org/movie.webm" poster="https://upload.wikimedia.org/poster.jpg"><source src="https://upload.wikimedia.org/movie.mp4" type="video/mp4"></video><audio src="https://upload.wikimedia.org/voice.ogg"></audio><picture><source src="https://upload.wikimedia.org/picture.webp" type="image/webp"></picture>', origin), ['https://upload.wikimedia.org/poster.jpg', 'https://upload.wikimedia.org/picture.webp']);
});
test('Commons tracking parameters share the same offline object while image transformation parameters remain distinct',async()=>{
  const {canonicalResource}=load('Reader');
  assert.equal(canonicalResource(image+'?utm_source=en.wikipedia.org&utm_campaign=parser&utm_content=thumbnail_unscaled'),image);
  assert.equal(canonicalResource(image+'?width=600&utm_source=app&lang=zh'),image+'?width=600&lang=zh');
  assert.equal(canonicalResource(origin+'/w/api.php?utm_source=app'),origin+'/w/api.php?utm_source=app');
  const {offline,network}=await setup();await offline.enqueue(document('Earth','<img src="'+image+'?utm_source=article"><img src="'+image+'">'),origin);offline.start();await offline.idle();
  assert.deepEqual(network.calls,[image]);assert.ok(offline.record(image+'?utm_source=gallery'));assert.equal(offline.record(image+'?width=600'),null);
});
test('upgrading a failed old download reuses verified partial objects and preserves user cancellation until retry',async()=>{
  const {offline,disk,objects,network}=await setup();network.fail='https://upload.wikimedia.org/b.png';
  await offline.enqueue(document('Earth','<img src="'+image+'"><img src="'+network.fail+'">'),origin);offline.start();await offline.idle();
  const saved=JSON.parse(disk.value);saved.jobs[0].resourceSchema=2;disk.value=JSON.stringify(saved);network.fail='';
  const reopened=new Offline(disk,objects,network);await reopened.open();reopened.start();await reopened.idle();assert.equal(reopened.status(document().page),'ready');assert.equal(network.calls.filter(url=>url===image).length,1);
  saved.jobs[0].status='cancelled';disk.value=JSON.stringify(saved);const cancelled=new Offline(disk,objects,network);await cancelled.open();assert.equal(cancelled.status(document().page),'cancelled');
  await cancelled.retry('en:Earth');await cancelled.idle();assert.equal(cancelled.snapshot()[0].resourceSchema,5);assert.equal(cancelled.status(document().page),'ready');
});
test('complete graph including recursive CSS survives reopen and is readable without network', async () => {
  const { offline, disk, objects, network } = await setup();
  await offline.enqueue(document('Earth', '<link rel="stylesheet" href="https://en.wikipedia.org/root.css">'), origin); offline.start(); await offline.idle();
  assert.equal(offline.snapshot()[0].status, 'ready'); assert.equal(offline.snapshot()[0].resources.length, 3);
  const reopened = new Offline(disk, objects, { download: async () => { throw Error('offline'); } }); await reopened.open();
  assert.equal((await reopened.document({ language: 'en', title: 'Earth' })).page.revision, 7); assert.equal(network.calls.length, 3);
});
test('failure never marks ready and retry retains already committed resources', async () => {
  const { offline, network } = await setup(); network.fail = 'https://upload.wikimedia.org/b.png';
  await offline.enqueue(document('Earth', `<img src="${image}"><img src="${network.fail}">`), origin); offline.start(); await offline.idle();
  assert.equal(offline.snapshot()[0].status, 'failed'); assert.equal(await offline.document({ language: 'en', title: 'Earth' }), null);
  network.fail = ''; await offline.retry('en:Earth'); await offline.idle();
  assert.equal(offline.snapshot()[0].status, 'ready'); assert.equal(network.calls.filter(u => u === image).length, 1);
});
test('process interruption resumes only uncommitted work', async () => {
  const { offline, disk, objects, network } = await setup();
  await offline.enqueue(document(), origin); const saved = JSON.parse(disk.value); saved.jobs[0].status = 'downloading'; disk.value = JSON.stringify(saved);
  const reopened = new Offline(disk, objects, network); await reopened.open(); assert.equal(reopened.snapshot()[0].status, 'queued'); reopened.start(); await reopened.idle(); assert.equal(reopened.snapshot()[0].status, 'ready');
});
test('cancellation during an in-flight request does not publish an offline page', async () => {
  const { offline, network, objects } = await setup(); let resume; network.paused = new Promise(r => resume = r);
  await offline.enqueue(document(), origin); offline.start(); while (!network.calls.length) await new Promise(r => setImmediate(r));
  await offline.cancel('en:Earth'); resume(); await offline.idle(); assert.equal(offline.snapshot()[0].status, 'cancelled'); assert.equal(objects.data.size, 0);
});
test('background handoff pauses after the in-flight object commits and a new owner resumes the remaining objects', async () => {
  const { offline, disk, objects, network } = await setup(); let release;
  network.paused = new Promise(resolve => release = resolve);
  await offline.enqueue(document('Earth', `<img src="${image}"><img src="https://upload.wikimedia.org/b.png">`), origin);
  offline.start(); while (!network.calls.length) await new Promise(resolve => setImmediate(resolve));
  let released = false; const stopping = offline.pause().then(() => released = true);
  await new Promise(resolve => setImmediate(resolve)); assert.equal(released, false);
  release(); await stopping;
  assert.equal(offline.snapshot()[0].status, 'queued'); assert.equal(network.calls.length, 1);
  const reopened = new Offline(disk, objects, network); await reopened.open(); reopened.start(); await reopened.idle();
  assert.equal(reopened.snapshot()[0].status, 'ready'); assert.equal(network.calls.filter(u => u === image).length, 1);
});
test('transient errors persist retry deadlines across restart while permanent failures require an explicit retry', async () => {
  const disk = new Disk(), objects = new Objects(); let now = 1000, fail = true, calls = 0;
  const transport = { download: async url => { calls++; if (fail) throw new DownloadError('HTTP 503', true, 60000); return new Network().download(url); } };
  const queue = new Offline(disk, objects, transport, () => {}, undefined, () => now);
  await queue.open(); await queue.enqueue(document(), origin); queue.start(); await queue.idle(); await queue.pause();
  assert.equal(queue.snapshot()[0].nextAttempt, 61000);
  const reopened = new Offline(disk, objects, transport, () => {}, undefined, () => now);
  await reopened.open(); reopened.start(); await reopened.idle(); await reopened.pause(); assert.equal(calls, 1);
  now = 61000; fail = false; reopened.start(); await reopened.idle(); await reopened.pause(); assert.equal(reopened.status(document().page), 'ready');
  const permanent = new Offline(new Disk(), new Objects(), { download: async () => { throw new DownloadError('HTTP 404', false); } });
  await permanent.open(); await permanent.enqueue(document(), origin); permanent.start(); await permanent.idle(); await permanent.pause(); assert.equal(permanent.snapshot()[0].nextAttempt, 0);
});
test('network-condition deferral does not exhaust retries and a user cancellation survives restart', async () => {
  const disk = new Disk(), objects = new Objects(); let now = 0;
  const transport = { download: async () => { throw new DownloadError('Waiting for Wi-Fi', true, 60000, true); } };
  const queue = new Offline(disk, objects, transport, () => {}, undefined, () => now);
  await queue.open(); await queue.enqueue(document(), origin);
  for (let index = 0; index < 8; index++) { queue.start(); await queue.idle(); await queue.pause(); now += 60000; }
  assert.equal(queue.snapshot()[0].status, 'waiting'); assert.equal(queue.snapshot()[0].attempts, 0);
  await queue.cancel('en:Earth'); const reopened = new Offline(disk, objects, transport); await reopened.open();
  assert.equal(reopened.status(document().page), 'cancelled'); assert.equal(reopened.snapshot()[0].nextAttempt, 0);
});
test('server rate limits pause the whole queue across restart, including an explicit retry',async()=>{
  const disk=new Disk(),objects=new Objects();let now=1000,calls=0,limited=true;
  const network={download:async url=>{calls++;if(limited)throw new DownloadError('HTTP 429',true,90000,false,true);return new Network().download(url);}};
  const offline=new Offline(disk,objects,network,()=>{},undefined,()=>now);await offline.open();await offline.enqueue(document(),origin);await offline.enqueue(document('Moon'),origin);offline.start();await offline.idle();await offline.pause();
  assert.equal(calls,1);assert.equal(offline.status({language:'en',title:'Moon'}),'queued');
  assert.equal(offline.immediateWork(),false);
  assert.equal(load('Offline').activeDownloadWork(offline.snapshot()),true);
  const reopened=new Offline(disk,objects,network,()=>{},undefined,()=>now);await reopened.open();await reopened.retry('en:Earth');await reopened.idle();await reopened.pause();assert.equal(calls,1);
  assert.equal(reopened.immediateWork(),false);
  assert.equal(JSON.parse(disk.value).nextDownloadAt,91000);
  now=91000;limited=false;reopened.start();await reopened.idle();await reopened.pause();assert.ok(reopened.snapshot().every(job=>job.status==='ready'));
});
test('HTTP 429 without Retry-After uses a 90s queue-wide floor aligned with the job deadline',async()=>{
  const disk=new Disk(),objects=new Objects();let now=1000;
  const network={download:async()=>{throw new DownloadError('HTTP 429',true,0,false,true);}};
  const offline=new Offline(disk,objects,network,()=>{},undefined,()=>now);
  await offline.open();await offline.enqueue(document(),origin);offline.start();await offline.idle();await offline.pause();
  const job=offline.snapshot()[0];
  assert.equal(job.status,'failed');
  assert.equal(job.nextAttempt,91000);
  assert.equal(JSON.parse(disk.value).nextDownloadAt,91000);
});
test('shared object stays until last article owner is removed', async () => {
  const { offline, objects, network } = await setup();
  await offline.enqueue(document(), origin); await offline.enqueue(document('Moon'), origin); offline.start(); await offline.idle();
  assert.equal(objects.data.size, 1); assert.equal(network.calls.length, 1);
  await offline.retain(['en:Moon']); assert.equal(objects.data.size, 1); await offline.retain([]); assert.equal(objects.data.size, 0);
});
test('successful progress resets rate-limit retries, while cached files cannot reset a persistently failing resource',async()=>{
  const disk=new Disk(),objects=new Objects(),seen=new Map();let now=1000;
  const urls=Array.from({length:7},(_,i)=>'https://upload.wikimedia.org/'+i+'.png');
  const doc=document('Large article',urls.map(url=>'<img src="'+url+'">').join(''));
  const transport={download:async url=>{const count=(seen.get(url)||0)+1;seen.set(url,count);if(count===1)throw new DownloadError('HTTP 429',true,60000,false,true);return new Network().download(url);}};
  let queue=new Offline(disk,objects,transport,()=>{},undefined,()=>now);await queue.open();await queue.enqueue(doc,origin);
  for(let attempt=0;attempt<8;attempt++){
    queue.start();await queue.idle();await queue.pause();
    if(queue.status(doc.page)==='ready')break;
    assert.equal(queue.snapshot()[0].attempts,1);now=queue.snapshot()[0].nextAttempt;
    queue=new Offline(disk,objects,transport,()=>{},undefined,()=>now);await queue.open();
  }
  assert.equal(queue.status(doc.page),'ready');assert.equal(queue.snapshot()[0].attempts,0);assert.equal(objects.data.size,7);
  const broken=document('Persistent failure','<img src="'+urls[0]+'"><img src="https://upload.wikimedia.org/broken.png">');
  const failing=new Offline(disk,objects,{download:async()=>{throw new DownloadError('HTTP 503',true);}},()=>{},undefined,()=>now);await failing.open();await failing.enqueue(broken,origin);
  for(let i=0;i<5;i++){failing.start();await failing.idle();await failing.pause();now+=1000000;}
  const job=failing.snapshot().find(j=>j.key==='en:Persistent failure');assert.equal(job.attempts,5);assert.equal(job.nextAttempt,0);assert.equal(job.status,'failed');
});
test('same-sized disk corruption invalidates the ready marker and schedules repair on restart', async () => {
  const { offline, disk, objects, network } = await setup(); await offline.enqueue(document(), origin); offline.start(); await offline.idle();
  const [key, data] = [...objects.data][0]; objects.data.set(key, Buffer.alloc(data.length));
  const reopened = new Offline(disk, objects, network); await reopened.open(); assert.equal(reopened.snapshot()[0].status, 'queued'); assert.equal(await reopened.document(document().page), null);
  reopened.start(); await reopened.idle(); assert.equal(reopened.snapshot()[0].status, 'ready');
});
test('quota error preserves saved membership separately and leaves incomplete download retryable', async () => {
  const { offline, objects } = await setup(2); await offline.enqueue(document(), origin); offline.start(); await offline.idle();
  assert.equal(offline.snapshot()[0].status, 'failed'); assert.match(offline.snapshot()[0].error, /storage limit/); assert.equal(objects.data.size, 0);
});
test('manifest write failure rejects scheduling instead of reporting success', async () => {
  const { offline, disk } = await setup(); disk.fail = true; await assert.rejects(offline.enqueue(document(), origin), /disk full/); assert.equal(offline.snapshot().length, 0);
});
test('failed revision replacement retains the previous committed offline article', async () => {
  const { offline, disk } = await setup(); await offline.enqueue(document(), origin); offline.start(); await offline.idle();
  const updated = document(); updated.page.revision = 8; disk.fail = true;
  await assert.rejects(offline.enqueue(updated, origin), /disk full/);
  assert.equal(offline.snapshot()[0].status, 'ready'); assert.equal((await offline.document(document().page)).page.revision, 7);
});
test('failed update keeps old article and its resource version readable across restart', async () => {
  const { offline, disk, objects, network } = await setup(); await offline.enqueue(document(), origin); offline.start(); await offline.idle();
  const first = offline.record(image); const update = document(); update.page.revision = 8; network.fail = image;
  await offline.enqueue(update, origin); offline.start(); await offline.idle();
  assert.equal(offline.status(update.page), 'failed'); assert.equal(offline.available(update.page), true); assert.equal((await offline.document(update.page)).page.revision, 7);
  const reopened = new Offline(disk, objects, network); await reopened.open(); assert.equal((await reopened.document(update.page)).page.revision, 7); assert.equal(reopened.record(image, update.page, 7).key, first.key);
  network.fail = ''; await reopened.retry('en:Earth'); await reopened.idle(); assert.equal((await reopened.document(update.page)).page.revision, 8); assert.equal(reopened.snapshot()[0].committed, undefined);
});
test('update preserves old objects until successful commit and then collects unreferenced objects', async () => {
  const { offline, objects, network } = await setup(); await offline.enqueue(document(), origin); offline.start(); await offline.idle();
  const updated = document('Earth', '<img src="https://upload.wikimedia.org/new.png">'); updated.page.revision = 8;
  let resume; network.paused = new Promise(r => resume = r);
  await offline.enqueue(updated, origin); offline.start(); assert.equal((await offline.document(updated.page)).page.revision, 7);
  assert.equal(objects.data.size, 1); resume(); await offline.idle(); assert.equal((await offline.document(updated.page)).page.revision, 8); assert.equal(objects.data.size, 1);
});
test('late cancel cannot turn a completed offline article into an unavailable one', async () => {
  const { offline } = await setup(); await offline.enqueue(document(), origin); offline.start(); await offline.idle(); await offline.cancel('en:Earth'); assert.equal(offline.status(document().page), 'ready');
});
test('summary lead image and gallery image candidates are included in the download graph', async () => {
  const { offline } = await setup(); const doc = document('Earth', '<p>Text</p>');
  doc.summary = { thumbnail: { source: image, width: 320, height: 320 } }; doc.media = [{ title:'File:a.png',type: 'image', showInGallery: true, sources: [{ src: '//upload.wikimedia.org/high.png', scale: '2x' }] }];
  await offline.enqueue(doc, origin); assert.deepEqual(offline.snapshot()[0].resources.filter(r=>!load('MediaMetadata').isMediaInfoUrl(r.url)).map(r=>r.url),[image,'https://upload.wikimedia.org/high.png']);assert.equal(offline.snapshot()[0].resources.filter(r=>load('MediaMetadata').isMediaInfoUrl(r.url)).length,1);
});
test('quoted and non-ASCII anchors remain data when dispatched to the reader', () => {
  const { scrollToAnchorScript } = load('Reader'); const vm = require('node:vm');
  const anchor = '引用\");throw Error("injected");//'; let received, scrolled = false;
  vm.runInNewContext(scrollToAnchorScript(anchor), { window: {}, document: { getElementById(value) { received = value; return { scrollIntoView() { scrolled = true; } }; } } });
  assert.equal(received, anchor); assert.equal(scrolled, true);
});
test('PCS owns backlink positioning, while returning to the citation note centers and highlights it', () => {
  const { scrollToAnchorScript, returnToCitationNoteScript } = load('Reader');
  const vm = require('node:vm');
  const operations = [];
  const context = {
    window: { pcs: { c1: { Page: {
      prepareForScrollToAnchor(id, options) { operations.push(['pcs', id, options.highlight]); }
    } } } },
    document: { getElementById(id) {
      return {
        scrollIntoView(options) { operations.push(['scroll', id, options.block]); },
        animate(frames, duration) { operations.push(['highlight', id, frames[0].backgroundColor, duration]); }
      };
    } }
  };
  vm.runInNewContext(scrollToAnchorScript('cite_ref-A'), context);
  vm.runInNewContext(returnToCitationNoteScript('cite_note-A'), context);
  context.window.pcs.c1.Page = {};
  vm.runInNewContext(scrollToAnchorScript('cite_ref-B'), context);
  assert.deepEqual(operations, [
    ['pcs', 'cite_ref-A', true],
    ['scroll', 'cite_note-A', 'center'],
    ['highlight', 'cite_note-A', '#fc3', 500],
    ['scroll', 'cite_ref-B', 'center']
  ]);
});
test('reader restores the bridge and document direction for a cached Action API fragment', () => {
  const { readerHtml } = load('Reader');
  const doc = document('عنوان', '<p>نص المقال</p>');
  doc.page.language = 'ar';
  doc.summary = { contentDirection: 'rtl' };
  const rendered = readerHtml(doc, 'http://127.0.0.1:18765', 'light', 100);
  assert.match(rendered, /<html lang="ar" dir="rtl">/);
  assert.match(rendered, /<head><meta http-equiv="Content-Security-Policy"/);
  assert.match(rendered, /window\.pcsClient=/);
  assert.match(rendered, /<body><h1>عنوان<\/h1><p>نص المقال<\/p><\/body>/);

  doc.html = '<html lang="ku-latn" dir="ltr"><head></head><body>Existing document</body></html>';
  const complete = readerHtml(doc, origin, 'light', 100);
  assert.match(complete, /<html lang="ku-latn" dir="ltr">/);
  assert.equal((complete.match(/<html\b/g) || []).length, 1);
});
test('mobile reader retains native PCS markup, sections and an isolated bootstrap', () => {
  const html = '<html><head><title>Earth</title></head><body><h2 id="History">History</h2><script src="//meta.wikimedia.org/pcs.js"></script></body></html>';
  assert.equal(mobileSections(html)[0].anchor, 'History'); const rendered = readerHtml(document('Earth', html), origin, 'dark', 120);
  assert.match(rendered, /getSetupSettings/); assert.match(rendered, /pcs.js/); assert.match(rendered, /Content-Security-Policy/);
  assert.match(rendered, /<html lang="en" dir="auto">/);
  assert.equal((rendered.match(/<html\b/g) || []).length, 1);
});


test('PCS section identifiers resolve through real heading anchors to server edit indices',()=>{
  const {editingSection,readerEvent}=load('ReaderActions');
  const html='<html><head></head><body><section data-mw-section-id="0"><p>Lead</p></section><section data-mw-section-id="7"><h2 id="Early_life">Early life</h2></section><section data-mw-section-id="9"><h3 id="Work">Work</h3></section></body></html>';
  const doc=document('Ada',html);doc.sections=mobileSections(html);
  assert.deepEqual(doc.sections.map(x=>x.index),['7','9']);
  assert.equal(editingSection(doc,7,[{index:'2',anchor:'Early_life'}]),'2');
  assert.equal(editingSection(doc,0,[]),'0');
  assert.throws(()=>editingSection(doc,9,[{index:'T-1',anchor:'Work'}]),/source page/);
  assert.throws(()=>editingSection(doc,42,[]),/source page/);
  const url=e=>'wikipedia-reader://event/'+encodeURIComponent(JSON.stringify(e));
  assert.deepEqual(readerEvent(url({action:'edit_section',sectionId:7})),{action:'edit_section',sectionId:7});
  assert.throws(()=>readerEvent(url({action:'edit_section',sectionId:'7'})),/Invalid section/);
  assert.throws(()=>readerEvent(url({action:'delete_everything'})),/Unsupported/);
});
test('PCS bridge routes native reader actions and installs the footer once',()=>{
  const vm=require('node:vm');const html=readerHtml(document('Ada','<html><head></head><body></body></html>'),origin,'light',100);
  const script=/<script>([\s\S]*?)<\/script>/.exec(html)[1];let footerCount=0;
  const context={window:{},location:{href:''},pcs:{c1:{Footer:{add(value){footerCount++;assert.ok(value.menu.items.includes('lastEdited'));assert.ok(value.menu.items.includes('pageIssues'));assert.ok(value.menu.items.includes('referenceList'));assert.ok(!value.menu.items.includes('coordinate'));assert.equal(value.readMore.itemCount,3);assert.equal(value.readMore.apiBaseURL,origin);}}}},document:{addEventListener(){}},innerHeight:900};context.window.pcs=context.pcs;
  vm.runInNewContext(script,context);context.wikiReaderEvent=context.window.wikiReaderEvent;
  const receive=(action,data)=>context.window.pcsClient.onReceiveMessage(JSON.stringify({action,data}));
  receive('edit_section',{sectionId:'7'});assert.equal(load('ReaderActions').readerEvent(context.location.href).sectionId,7);
  receive('edit_section',{sectionId:null});assert.throws(()=>load('ReaderActions').readerEvent(context.location.href),/Invalid section/);
  receive('add_title_description',{});assert.equal(load('ReaderActions').readerEvent(context.location.href).action,'add_title_description');
  receive('media',{title:'File:Example.webm',href:'https://en.wikipedia.org/wiki/File:Example.webm'});assert.equal(load('ReaderActions').readerEvent(context.location.href).title,'File:Example.webm');
  receive('footer_item',{itemType:'talkPage'});assert.equal(load('ReaderActions').readerEvent(context.location.href).itemType,'talkPage');
  receive('footer_item',{itemType:'pageIssues',payload:[{html:'<b>Issue</b>'}]});
  assert.equal(load('ReaderActions').readerEvent(context.location.href).itemType,'pageIssues');
  assert.equal(context.window.__wikiPageIssuesPayload[0].html,'<b>Issue</b>');
  receive('reference',{selectedIndex:1,referencesGroup:[{id:'cite_note-1',text:'[1]',html:'<a href="/wiki/Ada">Ada</a>'}]});
  assert.equal(load('ReaderActions').readerEvent(context.location.href).action,'reference');
  assert.equal(context.window.__wikiReferencePayload.selectedIndex,1);
  assert.match(html,/__wikiReferencePayload/);
  assert.doesNotMatch(html,/wiki-reference-dialog/);
  receive('final_setup',{});receive('final_setup',{});assert.equal(footerCount,1);
  assert.equal(JSON.parse(context.window.pcsClient.getSetupSettings()).isEditable,true);
  const geoDoc=document('Earth','<html><head></head><body></body></html>');geoDoc.page.coordinates=[{lat:0,lon:0}];
  const geoHtml=readerHtml(geoDoc,origin,'light',100);
  const geoScript=/<script>([\s\S]*?)<\/script>/.exec(geoHtml)[1];
  let geoItems=null;
  const geo={window:{},location:{href:''},pcs:{c1:{Footer:{add(value){geoItems=value.menu.items;}}}},document:{addEventListener(){}},innerHeight:900};geo.window.pcs=geo.pcs;
  vm.runInNewContext(geoScript,geo);geo.window.pcsClient.onReceiveMessage(JSON.stringify({action:'final_setup',data:{}}));
  assert.ok(geoItems.includes('coordinate'));
});
test('page issues parse mbox-text-span and PCS payloads',()=>{
  const {pageIssuesFromHtml,parsePageIssuesPayload,pageIssueBody}=load('PageIssues');
  const html='<table class="ambox"><tr><td><div class="mbox-text-span">This article <b>needs</b> citations.</div></td></tr></table>';
  const items=pageIssuesFromHtml(html);
  assert.equal(items.length,1);
  assert.match(pageIssueBody(items[0]),/needs citations/);
  assert.equal(pageIssuesFromHtml('<span class="mbox-text-span">Legacy span issue</span>').length,1);
  const payload=parsePageIssuesPayload(JSON.stringify([{html:'Protected <script>x()</script> page'}]));
  assert.equal(payload.length,1);
  assert.doesNotMatch(payload[0].html,/script/i);
  assert.match(pageIssueBody(payload[0]),/Protected/);
});

test('native reference sheet parses cite_note lists and PCS payloads',()=>{
  const {pageReferences,parseReferencePayload,referenceBody,referenceLabel}=load('ReaderReferences');
  const html='<ol class="mw-references"><li id="cite_note-Earth-1"><span class="mw-cite-backlink"><a href="#cite_ref-1">[1]</a></span> <span class="reference-text">Smith, <i>Earth</i>.</span></li><li id="cite_note-2"><span class="mw-cite-backlink"><a>[2]</a></span><span class="reference-text"><script>evil()</script><a href="/wiki/Moon">Moon</a></span></li></ol>';
  const items=pageReferences(html);
  assert.equal(items.length,2);
  assert.equal(items[0].id,'cite_note-Earth-1');
  assert.match(referenceBody(items[0]),/Smith/);
  assert.equal(referenceLabel(items[0],0),'1.');
  assert.doesNotMatch(items[1].html,/script/i);
  const payload=parseReferencePayload(JSON.stringify({selectedIndex:1,referencesGroup:[{id:'a',text:'[3]',html:'<b>OK</b><script>x</script>'}]}));
  assert.equal(payload.selectedIndex,0);
  assert.doesNotMatch(payload.referencesGroup[0].html,/script/i);
  assert.equal(parseReferencePayload('null'),null);
});

test('reader appearance preserves Android theme/font/image/table/focus settings and preview exceptions',()=>{
  const vm=require('node:vm'),{resolvedTheme,palette,readerAppearance}=load('Appearance');
  assert.equal(resolvedTheme('system',true),'dark');assert.equal(resolvedTheme('system',false),'light');assert.equal(resolvedTheme('sepia',true),'sepia');assert.equal(palette('black').paper,'#000000');
  const doc=document('Ada','<html><head></head><body></body></html>');doc.summary={thumbnail:{source:image}};
  const options=readerAppearance({fontFamily:'serif',dimImages:true,collapseTables:true,loadImages:false,readingFocus:true});
  function settings(theme,appearance){const html=readerHtml(doc,origin,theme,120,appearance),context={window:{},document:{addEventListener(){}}};vm.runInNewContext(/<script>([\s\S]*?)<\/script>/.exec(html)[1],context);return JSON.parse(context.window.pcsClient.getSetupSettings());}
  const dark=settings('dark',options);assert.equal(dark.textSizeAdjustmentPercentage,'100%');assert.equal(dark.bodyFont,"'Linux Libertine',Georgia,Times,serif");assert.equal(dark.dimImages,true);assert.equal(dark.isEditable,false);assert.equal(dark.loadImages,false);assert.equal(dark.leadImageHeight,'0px');assert.equal(dark.areTablesInitiallyExpanded,false);
  const sepia=settings('sepia',{...options,loadImages:true});assert.equal(sepia.dimImages,false);assert.equal(sepia.leadImageHeight,'180px');
  const preview=settings('black',{...options,loadImages:true,preview:true});assert.equal(preview.areTablesInitiallyExpanded,true);assert.equal(preview.leadImageHeight,'0px');assert.equal(settings('light',{}).bodyFont,'sans-serif');
});

test('verification failure during partial reuse preserves the old job and durable manifest',async()=>{
  const {offline,disk,objects,network}=await setup();network.fail='https://upload.wikimedia.org/b.png';
  const doc=document('Earth','<img src="'+image+'"><img src="https://upload.wikimedia.org/b.png">');
  await offline.enqueue(doc,origin);offline.start();await offline.idle();
  const before=disk.value;assert.equal(offline.status(doc.page),'failed');
  objects.verify=async()=>{throw new Error('storage temporarily unavailable');};
  await assert.rejects(offline.enqueue(doc,origin),/storage temporarily unavailable/);
  assert.equal(offline.status(doc.page),'failed');assert.equal(disk.value,before);
});
