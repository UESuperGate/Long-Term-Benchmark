'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function harness(){
 const requests=[],writes=[];const root=path.resolve(__dirname,'../harmony/entry/src/main/ets');const cache=new Map();
 class Secure {configure(){}async read(){return '[]';}async write(value){writes.push(value);}}
 const http={RequestMethod:{GET:'GET',POST:'POST',PUT:'PUT',DELETE:'DELETE'},HttpDataType:{ARRAY_BUFFER:1,STRING:2},createHttp(){const item={destroyed:0,request(url,options){item.url=url;item.options=options;return new Promise((resolve,reject)=>{item.resolve=resolve;item.reject=reject;});},destroy(){item.destroyed++;item.reject(Error('cancelled'));}};requests.push(item);return item;}};
 function load(file){if(cache.has(file))return cache.get(file);const exports={};cache.set(file,exports);const code=ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;new Function('exports','require',code)(exports,name=>{if(name==='@ohos.net.http')return{default:http};if(name==='./NativeStorage')return{SecureSessionStorage:Secure};if(name==='@ohos.util')return{default:{TextDecoder:class{decodeWithStream(b){return Buffer.from(b).toString();}}}};const dep=path.resolve(path.dirname(file),name);return load(fs.existsSync(dep+'.ts')?dep+'.ts':dep+'.ets');});return exports;}
 return{client:new(load(root+'/platform/WikiHttp.ets').WikiHttp)(),requests,writes};
}
test('cancel aborts all live API and resource requests, prevents future requests, and releases each once',async()=>{
 const h=harness();await h.client.initialize('/private');const api=h.client.request('https://en.wikipedia.org/w/api.php','GET',''),resource=h.client.download('https://upload.wikimedia.org/wikipedia/commons/a/aa/Example.png');assert.equal(h.requests.length,2);h.client.cancel();await assert.rejects(api,/cancelled/);await assert.rejects(resource,/cancelled/);assert.deepEqual(h.requests.map(r=>r.destroyed),[1,1]);await assert.rejects(h.client.request('https://en.wikipedia.org/w/api.php','GET',''),/stopped/);assert.equal(h.requests.length,2);
});
test('late response cannot restore cookies after logout clears the session',async()=>{
 const h=harness();await h.client.initialize('/private');const pending=h.client.request('https://en.wikipedia.org/w/api.php','GET','');await h.client.clearSession();h.requests[0].resolve({responseCode:200,header:{'set-cookie':'session=old; Path=/; Secure'},result:'{}'});await pending;assert.deepEqual(h.writes,['[]']);const next=h.client.request('https://en.wikipedia.org/w/api.php','GET','');assert.equal(h.requests[1].options.header.Cookie,undefined);h.requests[1].resolve({responseCode:200,header:{},result:'{}'});await next;
});
test('dictionary requests allow only read-only English definitions and do not send Wikipedia cookies',async()=>{
 const h=harness();await h.client.initialize('/private');
 const login=h.client.request('https://en.wikipedia.org/w/api.php','GET','');h.requests[0].resolve({responseCode:200,header:{'set-cookie':'session=secret; Domain=wikipedia.org; Path=/; Secure'},result:'{}'});await login;
 const word=h.client.request('https://en.wiktionary.org/api/rest_v1/page/definition/computer','GET','');assert.equal(h.requests[1].options.header.Cookie,undefined);h.requests[1].resolve({responseCode:200,header:{},result:'{}'});await word;
 await assert.rejects(h.client.request('https://en.wiktionary.org/w/api.php','POST','token=x'),/Untrusted/);
 await assert.rejects(h.client.request('https://en.wiktionary.org/api/rest_v1/page/definition/x','POST','x'),/Untrusted/);
 await assert.rejects(h.client.request('https://en.wiktionary.org.example.com/api/rest_v1/page/definition/x','GET',''),/Untrusted/);
});
test('native image downloads use the same canonical URL as the cache, retaining dimensions and language',async()=>{
 const h=harness(),pending=h.client.download('https://upload.wikimedia.org/x.png?utm_source=en.wikipedia.org&width=1280&lang=zh&amplitude=1');
 assert.equal(h.requests[0].url,'https://upload.wikimedia.org/x.png?width=1280&lang=zh&amplitude=1');
 h.requests[0].resolve({responseCode:200,header:{'content-type':'image/png'},result:new ArrayBuffer(2)});assert.equal((await pending).mime,'image/png');
});
