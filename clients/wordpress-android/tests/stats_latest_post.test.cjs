'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const base=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(base,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,n=>load(n.replace('./','')));return exports;}
const {StatsLatestPostRepository,decodeLatestPostList,decodeLatestPostStatistics}=load('StatsLatestPost');
const reply=body=>({status:200,body:JSON.stringify(body)});
const posts={found:1,posts:[{ID:91,title:'A &amp; <b>story</b>',URL:'https://example.test/a',date:'2026-12-15T13:00:00Z',like_count:3,discussion:{comment_count:2},featured_image:'https://example.test/image.png'}]};
const stats={views:49,fields:['period','views'],data:[['2026-12-15','17'],['2026-12-16','32']]};
function memory(){let text='';return {read:async()=>text,write:async value=>{text=value;},text:()=>text};}
function deferred(){let resolve;const promise=new Promise(r=>resolve=r);return {promise,resolve};}

test('latest-post source fields preserve title HTML and named series semantics',()=>{
 const post=decodeLatestPostList(reply(posts));assert.equal(post.title,'A &amp; <b>story</b>');assert.equal(post.id,'91');
 const result=decodeLatestPostStatistics(post,reply(stats));assert.deepEqual([result.views,result.likes,result.comments],[49,3,2]);
 assert.deepEqual(result.dayViews,[{period:'2026-12-15',views:17},{period:'2026-12-16',views:32}]);
 assert.deepEqual(decodeLatestPostStatistics(post,reply({...stats,fields:['views','period']})).dayViews,[]);
 assert.equal(decodeLatestPostList(reply({found:0,posts:posts.posts})),null);
 assert.throws(()=>decodeLatestPostList(reply({found:1,posts:[{ID:0}]})),/Invalid latest post/);
});

test('two requests commit together, cache is immutable, forced refresh and cold reopen preserve source data',async()=>{
 const storage=memory(),calls=[];let now=1000;
 const transport={get:async(url,forced)=>{calls.push({url,forced});return reply(url.includes('/stats/post/')?stats:posts);}};
 let repo=new StatsLatestPostRepository(storage,transport,()=>now);repo.select({account:'id:1',siteId:'701'});
 const result=await repo.fetch();assert.equal(calls.length,2);
 const query=new URL('https://example.test'+calls[0].url);assert.deepEqual(Object.fromEntries(query.searchParams),{order_by:'date',number:'1',type:'post',fields:'ID,title,URL,discussion,like_count,date,featured_image'});
 assert.equal(calls[1].url,'/rest/v1.1/sites/701/stats/post/91');
 result.views=900;result.dayViews[0].views=900;assert.equal((await repo.fetch()).views,49);assert.equal(repo.cached().dayViews[0].views,17);assert.equal(calls.length,2);
 await repo.fetch(true);assert.equal(calls.length,4);assert.equal(calls[3].forced,true);
 repo=new StatsLatestPostRepository(storage,transport,()=>now);await repo.open();repo.select({account:'id:1',siteId:'701'});assert.equal((await repo.fetch()).views,49);assert.equal(calls.length,4);
 now+=300001;await repo.fetch();assert.equal(calls.length,6);
});

test('empty and failed detail results never create a partial or negative cache',async()=>{
 const storage=memory();let mode='empty',calls=0;
 const repo=new StatsLatestPostRepository(storage,{get:async url=>{calls++;if(url.includes('/stats/post/'))return {status:503,body:'{}'};return reply(mode==='empty'?{found:0,posts:[]}:posts);}});
 repo.select({account:'id:1',siteId:'701'});assert.equal(await repo.fetch(),null);assert.equal(calls,1);assert.equal(storage.text(),'');
 await repo.fetch();assert.equal(calls,2);mode='details-error';await assert.rejects(repo.fetch(),/HTTP 503/);assert.equal(storage.text(),'');assert.equal(repo.cached(),null);
});

test('account switch after list prevents the detail request and cache write',async()=>{
 const storage=memory(),gate=deferred();let calls=0;
 const repo=new StatsLatestPostRepository(storage,{get:async()=>{calls++;return gate.promise;}});repo.select({account:'id:1',siteId:'701'});
 const request=repo.fetch();repo.select({account:'id:2',siteId:'702'});gate.resolve(reply(posts));await assert.rejects(request,/account or site changed/);assert.equal(calls,1);assert.equal(storage.text(),'');
});

test('revocation during durable commit cannot return data or allow cached access',async()=>{
 const gate=deferred(),entered=deferred();let valid=true;
 const storage={read:async()=>'',write:async()=>{entered.resolve();await gate.promise;}};
 const transport={checkContext:()=>{if(!valid)throw new Error('session expired');},get:async url=>reply(url.includes('/stats/post/')?stats:posts)};
 const repo=new StatsLatestPostRepository(storage,transport);repo.select({account:'id:1',siteId:'701'});
 const request=repo.fetch();await entered.promise;valid=false;gate.resolve();await assert.rejects(request,/session expired/);assert.throws(()=>repo.cached(),/session expired/);
});
