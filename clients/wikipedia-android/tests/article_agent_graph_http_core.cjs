'use strict';
// Actual MediaWiki/Offline parsers over real HTTP, with host storage boundaries.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const [origin,evidence]=process.argv.slice(2),root=path.join(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,value=>core(value.replace('./','')));cache.set(name,exports);return exports;}
(async()=>{
 const fixture=JSON.parse(fs.readFileSync(path.join(evidence,'service/fixture.json'),'utf8'));
 const http={async request(url,method,body){const response=await fetch(origin+'/fetch?url='+encodeURIComponent(url),{method,body:method==='GET'?undefined:body});return {status:response.status,body:await response.text(),date:response.headers.get('date')||''};}};
 const api=new (core('MediaWiki').MediaWiki)(http),page={language:'en',title:fixture.title,pageId:0,revision:0,description:'',thumbnail:''};
 const document=await api.article(page),records=new Map();assert.equal(document.page.pageId,127);assert.equal(document.page.revision,192);
 const other=await api.article({...page,title:fixture.sharedTitle});assert.equal(other.page.pageId,128);assert.equal(other.page.revision,193);assert.notEqual(other.page.title,document.page.title);
 const resourceStorage={async put(url,bytes,mime){const key=crypto.createHash('sha256').update(Buffer.from(bytes)).digest('hex');records.set(key,Buffer.from(bytes));return {url,key,bytes:bytes.byteLength,mime};},async verify(row){return records.has(row.key)&&crypto.createHash('sha256').update(records.get(row.key)).digest('hex')===row.key;},async collect(keys){for(const key of records.keys())if(!keys.includes(key))records.delete(key);}};
 const transport={async download(url){const response=await fetch(origin+'/fetch?url='+encodeURIComponent(url));assert.equal(response.status,200);const bytes=await response.arrayBuffer(),mime=(response.headers.get('content-type')||'').split(';')[0];return {bytes,mime,text:mime.includes('css')||mime.includes('json')||core('MathResources').isMathScript(url)?Buffer.from(bytes).toString('utf8'):''};}};
 let state='';const queue=new (core('Offline').Offline)({async read(){return state;},async write(value){state=value;}},resourceStorage,transport);
 await queue.open();await queue.enqueue(document,api.origin('en'));assert.equal(queue.snapshot()[0].resources.length,fixture.initialRoots.length);queue.start();await queue.idle();
 const job=queue.snapshot()[0];assert.equal(job.status,'ready');assert.equal(fixture.resourceCount,fixture.jpegRenderProbe?44:43);assert.equal(job.resources.length,fixture.resourceCount);
 const expected=new Map(fixture.resources.map(row=>[row.url,row.sha256]));for(const row of job.resources){assert.equal(row.record.key,expected.get(row.url));assert.ok(await resourceStorage.verify(row.record));}
 fs.writeFileSync(path.join(evidence,'actual-core-graph.json'),JSON.stringify(job,null,2));await queue.pause();
 console.log(JSON.stringify({passed:true,actualMediaWikiParser:true,actualOfflineGraphParser:true,resourceCount:fixture.resourceCount,allSourceHashesMatch:true,nativeClientPassed:false}));
})().catch(error=>{console.error(error.stack);process.exitCode=1;});
