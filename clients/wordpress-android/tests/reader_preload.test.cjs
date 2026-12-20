'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function load(relative,modules={}){
 const api={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,relative),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(api,name=>modules[name]||{});return api;
}
const {ReaderPreloadQueue}=load('../harmony/entry/src/main/ets/core/ReaderPreload.ts');
function document(post='91',feed=''){return{address:{siteId:feed?'0':'701',postId:post,...(feed?{feedId:feed,feedItemId:post}:{})},content:'<p>Existing complete post</p>',rawResponse:'{}'};}

test('offline and Saved-list actions never schedule an invented fetch; live duplicates collapse only until completion',()=>{
 const q=new ReaderPreloadQueue(),doc=document();assert.equal(q.enqueue('guest:1',doc,false,false),false);assert.equal(q.enqueue('guest:1',doc,true,true),false);
 assert.equal(q.enqueue('guest:1',doc,false,true),true);assert.equal(q.enqueue('guest:1',doc,false,true),false);
 const id=q.snapshot()[0].id;q.complete(id);assert.equal(q.enqueue('guest:1',doc,false,true),true);assert.notEqual(q.snapshot()[0].id,id);
});
test('existing body is snapshotted, account/RSS namespaces stay distinct and late completion cannot remove a new fragment',()=>{
 const q=new ReaderPreloadQueue(),doc=document();q.enqueue('guest:1',doc,false,true);doc.content='changed after enqueue';assert.equal(q.snapshot()[0].document.content,'<p>Existing complete post</p>');
 const first=q.snapshot()[0].id;q.enqueue('account:1',document(),false,true);q.enqueue('guest:1',document('91','17'),false,true);q.enqueue('guest:1',document('91','18'),false,true);assert.equal(q.snapshot().length,4);
 q.complete(first);q.enqueue('guest:1',document(),false,true);q.complete(first);assert.equal(q.snapshot().length,4);
});
test('logout cancels every bound real view despite one failure and detaches all subscribers explicitly',()=>{
 const q=new ReaderPreloadQueue();let changed=0,cancelled=0;const unsubscribe=q.subscribe(()=>changed++);
 q.enqueue('one',document('1'),false,true);q.enqueue('one',document('2'),false,true);const [a,b]=q.snapshot();
 q.bind(a.id,()=>{cancelled++;throw Error('one cancelled view');});q.bind(b.id,()=>{cancelled++;});q.clear();assert.equal(cancelled,2);assert.deepEqual(q.snapshot(),[]);
 const count=changed;unsubscribe();q.enqueue('two',document(),false,true);assert.equal(changed,count);
 let rejected=0;assert.equal(q.bind(a.id,()=>rejected++),false);assert.equal(rejected,1);
});
test('article and preload cookie leases restore the actual baseline only after the last overlapping Web closes',()=>{
 let allowed=false;const writes=[];const manager={isThirdPartyCookieAllowed:()=>allowed,putAcceptThirdPartyCookieEnabled:value=>{allowed=value;writes.push(value);}};
 const {NativeReaderCookieLease}=load('../harmony/entry/src/main/ets/platform/ReaderCookiePolicy.ets',{'@ohos.web.webview':{default:{WebCookieManager:manager}}});
 const article=new NativeReaderCookieLease(),preload=new NativeReaderCookieLease();assert.equal(allowed,true);article.close();assert.equal(allowed,true);preload.close();assert.equal(allowed,false);preload.close();assert.deepEqual(writes,[true,false]);
 allowed=true;const existingPolicy=new NativeReaderCookieLease();existingPolicy.close();assert.equal(allowed,true);
});
test('closed/account-changed Web callbacks cannot start a new private request or fall through to normal cookies',async()=>{
 const previous=global.WebResourceResponse;
 class Response{setResponseIsReady(value){this.ready=value;}setResponseCode(value){this.status=value;}setReasonMessage(value){}setResponseData(value){this.data=value;}setResponseMimeType(value){}setResponseEncoding(value){}}
 global.WebResourceResponse=Response;
 try{
  const {readerImageResponse}=load('../harmony/entry/src/main/ets/platform/ReaderImageResponse.ets');let calls=0,resolve;
  const images={eligible:()=>true,fetch:()=>{calls++;return new Promise(done=>resolve=done);}};
  const closed=readerImageResponse(images,{},'https://private.wordpress.com/a.png',()=>false);assert.equal(calls,0);assert.equal(closed.status,503);assert.equal(closed.ready,true);
  let active=true;const pending=readerImageResponse(images,{},'https://private.wordpress.com/a.png',()=>active);active=false;
  resolve({status:200,headers:{'Content-Type':'image/png'},body:new Uint8Array([1,2])});await Promise.resolve();await Promise.resolve();
  assert.equal(calls,1);assert.equal(pending.ready,false);assert.equal(pending.data,undefined);
 }finally{global.WebResourceResponse=previous;}
});
