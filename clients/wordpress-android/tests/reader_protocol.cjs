'use strict';
const {rcpBoundary,utilBoundary}=require('./rcp_test_boundary.cjs');
// Execute the production authentication/HTTP/Reader modules. Only OS HTTP and
// encrypted storage are substituted; requests reach the independent TCP service.
const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),assert=require('node:assert/strict');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const [origin,outFolder]=process.argv.slice(2),out=path.resolve(outFolder),base=path.resolve(__dirname,'../harmony/entry/src/main/ets');
const calls=[],cache=new Map();
function exchange(url,options){return new Promise((resolve,reject)=>{
 const body=options.extraData;calls.push({path:new URL(url).pathname,method:options.method});
 const request=http.request(url,{method:options.method,headers:{...options.header,...(body!==undefined?{'Content-Length':Buffer.byteLength(body)}:{})}},response=>{
  const parts=[];response.on('data',chunk=>parts.push(chunk));response.on('end',()=>resolve({responseCode:response.statusCode,header:response.headers,result:Buffer.concat(parts).toString('utf8')}));
 });request.on('error',reject);request.setTimeout(10000,()=>request.destroy(new Error('Reader service timeout')));if(body!==undefined)request.write(body);request.end();
});}
const native={RequestMethod:Object.fromEntries(['GET','HEAD','POST','PUT','DELETE'].map(value=>[value,value])),HttpDataType:{STRING:0},createHttp:()=>({request:exchange,destroy(){}})};
function load(filename){if(cache.has(filename))return cache.get(filename);const exports={};cache.set(filename,exports);
 new Function('exports','require',ts.transpileModule(fs.readFileSync(filename,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>{
  if(name==='@kit.RemoteCommunicationKit')return rcpBoundary(native);if(name==='@ohos.util')return utilBoundary;
  if(name==='@ohos.net.http')return{default:native};if(name==='@ohos.base')return{};
  const imported=path.resolve(path.dirname(filename),name);return load(fs.existsSync(imported+'.ts')?imported+'.ts':imported+'.ets');
 });return exports;}
const {CloudAuthentication}=load(path.join(base,'core/CloudAuthentication.ts')),{CloudRest}=load(path.join(base,'core/CloudRest.ts'));
const {ReaderPostRepository}=load(path.join(base,'core/ReaderPost.ts')),{ReaderActions}=load(path.join(base,'core/ReaderActions.ts'));
const {ReaderCommentsRepository,readerCommentLevels}=load(path.join(base,'core/ReaderComments.ts'));
const {latestPostListPath}=load(path.join(base,'core/StatsLatestPost.ts'));
const full=process.argv[4]==='full';const cacheRows=new Map();
const readerStorage={read:async(kind,account,address)=>cacheRows.get(kind+'|'+account+'|'+address.siteId+'|'+address.postId)||'',write:async(kind,account,address,value)=>{cacheRows.set(kind+'|'+account+'|'+address.siteId+'|'+address.postId,value);},clear:async()=>cacheRows.clear()};
const {WordPressHttp}=load(path.join(base,'platform/WordPressHttp.ets'));
let stored='';const transport=new WordPressHttp();
const auth=new CloudAuthentication(transport,{read:async()=>stored,write:async value=>{stored=value;}},{loginEndpoint:origin+'/wp-login.php?action=login-endpoint',tokenEndpoint:origin+'/oauth2/token',clientId:'public-fixture-client',clientSecret:'public-fixture-secret'});
const api=new CloudRest(auth,transport,origin),reader=new ReaderPostRepository(api,full?readerStorage:undefined),actions=new ReaderActions(api);
const report={passed:false,agentResult:false,nativeClientPassed:false,steps:[]};
function step(name){report.steps.push(name);}
(async()=>{try{
 assert.equal((await auth.authenticate('fixture-owner','fixture-password')).phase,'authenticated');
 const identity=JSON.parse((await api.get('/rest/v1.1/me')).body);api.bindAccountIdentity(String(identity.ID));const account=api.accountKey();
 const address={siteId:'701',postId:'91'};
 await assert.rejects(reader.fetch(account,address),/Could not load/);step('actual-reader503-no-automatic-retry');
 const document=await reader.fetch(account,address);assert.equal(document.likes,3);assert.equal(document.liked,false);
 assert.equal(document.rawTitle,'A &amp;amp; <b>story</b>');assert(document.content.includes('<iframe')&&document.content.includes('Full body'));step('explicit-retry-preserves-full-reader-body-and-raw-title');
 actions.select(account,document);const failed=actions.like(true);assert.equal(actions.snapshot().likes,4);await assert.rejects(failed,/Could not update/);
 assert.equal(actions.snapshot().likes,3);assert.equal(actions.snapshot().liked,false);step('actual-like503-reverts-optimistic-count');
 await actions.like(true);assert.equal(actions.snapshot().likes,4);assert.equal((await reader.fetch(account,address)).liked,true);
 if(full){assert.equal(JSON.parse((await api.get(latestPostListPath('701'))).body).posts[0].like_count,4);assert.equal(JSON.parse((await api.get('/rest/v1.1/sites/701/stats/summary')).body).likes,43);}
 step('explicit-like-retry-persists-in-external-service');
 await actions.follow(true);assert.equal((await reader.fetch(account,address)).following,true);step('actual-follow-persists-in-external-service');
 await actions.follow(false);assert.equal(actions.snapshot().following,false);assert.equal((await reader.fetch(account,address)).following,false);step('actual-unfollow403-fallback-by-original-url');
 await actions.like(false);assert.equal((await reader.fetch(account,address)).likes,3);step('actual-unlike-restores-count');
 if(full){
  const cold=new ReaderPostRepository(api,readerStorage);assert.equal((await cold.cached(account,address)).content,document.content);
  const updated=await cold.fetch(account,address);assert.equal(updated.likes,3);step('cached-reader-v1.2-source-refresh-retains-full-content');
  const comments=new ReaderCommentsRepository(api,readerStorage,(account,address)=>reader.incrementComments(account,address));
  await comments.select(account,address);await assert.rejects(comments.fetch(1,true));assert.equal(comments.snapshot().length,0);
  await comments.fetch(1,true);assert.equal(comments.snapshot().length,1);await comments.fetch(1);assert.equal(comments.snapshot().length,2);
  assert.equal(comments.snapshot()[0].content,'<p>First comment</p>');step('actual-comments503-retry-source-snippet1-and-full20');
  await assert.rejects(comments.submit('Public fixture comment'));assert.equal(comments.snapshot().length,2);
  await comments.submit('Public fixture comment');assert.equal(comments.snapshot().length,3);assert.equal((await reader.cached(account,address)).comments,3);step('comment503-rollback-explicit-retry-server-ack-and-cache-count');
  const latest=JSON.parse((await api.get(latestPostListPath('701'))).body).posts[0],summary=JSON.parse((await api.get('/rest/v1.1/sites/701/stats/summary')).body);
  assert.equal(latest.like_count,3);assert.equal(latest.discussion.comment_count,3);assert.equal(summary.likes,42);assert.equal(summary.comments,32);
  await assert.rejects(comments.like('1',true));assert.equal(comments.snapshot()[0].likes,1);
  await comments.like('1',true);assert.equal(comments.snapshot()[0].likes,2);step('comment-like503-durable-rollback-and-explicit-real-retry');
  const restored=new ReaderCommentsRepository(api,readerStorage);await restored.select(account,address);
  const levels=readerCommentLevels(restored.snapshot());assert.deepEqual(levels.map(row=>row.level),[0,1,0]);assert.equal(restored.snapshot().length,3);step('cold-cache-complete-comments-and-original-parent-leveling');
  await reader.clearCache();assert.equal(cacheRows.size,0);step('logout-drains-and-clears-native-cache-interface');
 }
 await auth.logout();const before=calls.length;await assert.rejects(actions.like(true));await assert.rejects(reader.fetch(account,address));assert.equal(calls.length,before);step('logout-blocks-reader-and-action-before-dispatch');
 report.passed=true;
}catch(error){report.error=String(error.message||error);process.exitCode=1;}
finally{try{await auth.logout();}catch(error){report.passed=false;report.cleanupError=String(error);process.exitCode=1;}report.tokenStorageCleared=stored==='null';if(!report.tokenStorageCleared){report.passed=false;process.exitCode=1;}report.requests=calls;fs.writeFileSync(path.join(out,'protocol-report.json'),JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify({passed:report.passed,steps:report.steps.length,tokenStorageCleared:report.tokenStorageCleared}));}})();
