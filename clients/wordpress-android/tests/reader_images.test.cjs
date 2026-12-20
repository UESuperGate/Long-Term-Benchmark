'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const base=path.resolve(__dirname,'../harmony/entry/src/main/ets');
function fixture(plans,connectionFor=()=>undefined){
 const calls=[],events=[],pending=[],configurations=[],cache=new Map();let version=1;
 const rcp={Request:class{constructor(url,method,headers,body){Object.assign(this,{url,method,headers,body});}},
  createSession(configuration){configurations.push(configuration);assert.equal(configuration.requestConfiguration.transfer.autoRedirect,false);let rejectPending=null;
   return{async fetch(request){calls.push(request);const plan=plans.shift();assert(plan,'Unexpected dispatch');
    const response=plan.pending?await new Promise((resolve,reject)=>{pending.push(resolve);rejectPending=reject;}):plan;
    if(response.error)throw new Error(response.error);
    const bytes=Uint8Array.from(response.bytes||[]);
    configuration.requestConfiguration.tracing.httpEventsHandler.onDataReceive(bytes.buffer,request);
    return{statusCode:response.status||200,headers:response.headers||{'Content-Type':'image/png'}};
   },cancel(request){events.push({kind:'cancel',url:request.url});if(rejectPending)rejectPending(new Error('Native RCP request cancelled'));},close(){events.push({kind:'close'});}};
  }};
 function load(file){if(cache.has(file))return cache.get(file);const out={};cache.set(file,out);
  new Function('exports','require',ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out,name=>{
   if(name==='@kit.RemoteCommunicationKit')return{rcp};
   if(name==='@ohos.util')return{default:{TextDecoder:{create:encoding=>({decodeToString:bytes=>new TextDecoder(encoding).decode(bytes)})}}};
   const target=path.resolve(path.dirname(file),name);return load(fs.existsSync(target+'.ts')?target+'.ts':target+'.ets');
  });return out;
 }
 const auth={snapshot:()=>({phase:'authenticated'}),accessToken:()=> 'controlled-test-token',sessionVersion:()=>version};
 const {NativeReaderImages}=load(path.join(base,'platform/ReaderImages.ets'));
 const cookies=[];const images=new NativeReaderImages(auth,url=>{cookies.push(url);return url.startsWith('https://cdn.example/')?'cdn_selected=one':'web_selected=one';},connectionFor);
 return{images,calls,events,pending,cookies,configurations,setVersion:value=>{version=value;}};
}
const post={privateSite:true,siteUrl:'https://private.wordpress.com/'};
test('trusted private image upgrades HTTP, sends bearer only, and returns exact binary bytes',async()=>{
 const f=fixture([{bytes:[0,255,128,71]}]);
 const reply=await f.images.fetch(post,'http://private.files.wordpress.com/image.png');
 assert.deepEqual(Array.from(reply.body),[0,255,128,71]);assert.equal(f.calls[0].url,'https://private.files.wordpress.com/image.png');
 assert.equal(f.calls[0].headers.Authorization,'Bearer controlled-test-token');assert.equal(f.calls[0].headers.Cookie,undefined);assert.deepEqual(f.cookies,[]);
 f.images.cancel();assert.equal(f.events.filter(row=>row.kind==='cancel').length,0);assert.equal(f.events.filter(row=>row.kind==='close').length,1);
});
test('failed bearer read falls back to original normal GET with selected Web cookies',async()=>{
 const f=fixture([{status:401},{bytes:[137,80,78,71]}]);
 await f.images.fetch(post,'http://private.files.wordpress.com/image.png');
 assert.deepEqual(f.calls.map(row=>[row.url,row.method]),[['https://private.files.wordpress.com/image.png','GET'],['http://private.files.wordpress.com/image.png','GET']]);
 assert.equal(f.calls[1].headers.Authorization,undefined);assert.equal(f.calls[1].headers.Cookie,'web_selected=one');assert.equal(f.cookies.length,1);
});
test('cross-origin CDN remains available and receives its selected cookie without bearer forwarding',async()=>{
 const f=fixture([{status:302,headers:{Location:'https://cdn.example/image.png'}},{bytes:[1,2]}]);
 await f.images.fetch(post,'https://private.files.wordpress.com/image.png');
 assert.equal(f.calls[1].url,'https://cdn.example/image.png');assert.equal(f.calls[1].headers.Authorization,undefined);assert.equal(f.calls[1].headers.Cookie,'cdn_selected=one');
});
test('non-private or untrusted media stays with normal Web and never dispatches a native bearer request',async()=>{
 const f=fixture([]);
 assert.equal(f.images.eligible(post,'https://untrusted.example/image.png'),false);
 await assert.rejects(f.images.fetch(post,'https://untrusted.example/image.png'),/normal Web request/);
 await assert.rejects(f.images.fetch({...post,privateSite:false},'https://private.files.wordpress.com/image.png'),/normal Web request/);
 assert.equal(f.calls.length,0);
});
test('Back cancels every outstanding RCP request immediately, closes resources and never starts cookie fallback',async()=>{
 const f=fixture([{pending:true},{pending:true}]);
 const first=f.images.fetch(post,'https://private.files.wordpress.com/one.png');
 const second=f.images.fetch(post,'https://private.files.wordpress.com/two.png');
 assert.equal(f.calls.length,2);f.images.cancel();
 const results=await Promise.allSettled([first,second]);assert(results.every(row=>row.status==='rejected'));
 assert.equal(f.events.filter(row=>row.kind==='cancel').length,2);assert.equal(f.events.filter(row=>row.kind==='close').length,2);
 assert.equal(f.calls.length,2);assert.equal(f.cookies.length,0);
});
test('authentication change rejects delayed bytes and cannot retry with a different account context',async()=>{
 const f=fixture([{pending:true}]);const request=f.images.fetch(post,'https://private.files.wordpress.com/one.png');
 f.setVersion(2);f.pending[0]({bytes:[1,2]});await assert.rejects(request,/session changed/);
 assert.equal(f.calls.length,1);assert.equal(f.cookies.length,0);assert.equal(f.events.filter(row=>row.kind==='close').length,1);
});
test('explicit fixture transport uses real RCP CA validation and CONNECT without affecting default sessions',async()=>{
 const ca='-----BEGIN CERTIFICATE-----\npublic-controlled-ca\n-----END CERTIFICATE-----';
 const f=fixture([{bytes:[1]}],()=>({proxyUrl:'http://127.0.0.1:18890',certificateAuthorityPem:ca}));
 await f.images.fetch(post,'https://private.files.wordpress.com/image.png');
 const configuration=f.configurations[0].requestConfiguration;
 assert.deepEqual(configuration.proxy,{url:'http://127.0.0.1:18890',createTunnel:'auto'});
 assert.deepEqual(configuration.security,{remoteValidation:{content:ca}});assert.notEqual(configuration.security.remoteValidation,'skip');
 const normal=fixture([{bytes:[1]}]);await normal.images.fetch(post,'https://private.files.wordpress.com/image.png');
 assert.equal(normal.configurations[0].requestConfiguration.proxy,undefined);assert.equal(normal.configurations[0].requestConfiguration.security,undefined);
});
