'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const base=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const out={};cache.set(name,out);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(base,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out,name=>load(name.replace('./','')));return out;}
const {ReaderActions,readerLikePath,readerFollowPath,readerFollowSucceeded}=load('ReaderActions');
const address={siteId:'1234',postId:'91'},document={address,liked:false,likes:3,following:false,siteUrl:"https://site.example/a?x=space here&title='中文~!'"};
const reply=(body={},status=200)=>({status,body:JSON.stringify(body)});
function controlled(){let resolve;const promise=new Promise(done=>resolve=done);return{promise,resolve};}

test('external feeds and Discover preserve original like prohibition without issuing a write',async()=>{
 const calls=[],model=new ReaderActions({request:async(...args)=>{calls.push(args);return reply();},checkContext(){}});
 for(const flags of [{external:true},{discover:true}]){model.select('id:5',{...document,...flags});await assert.rejects(model.like(true),/Likes are unavailable/);}
 assert.equal(calls.length,0);
});
test('external follow resolves actual feed metadata and uses source URL subscription endpoints',async()=>{
 const calls=[],feedUrl='https://example.org/rss.xml?title=one two&lang=中文';
 const model=new ReaderActions({request:async(...args)=>{calls.push(args);return args[1]==='GET'?reply({feed_ID:71,feed_URL:feedUrl}):reply({subscribed:args[0].includes('/new?')});},checkContext(){}});
 model.select('id:5',{...document,address:{siteId:'0',postId:'91',feedId:'71',feedItemId:'92'},external:true,feedId:'71'});
 assert.equal(await model.follow(true),true);assert.equal(await model.follow(false),true);
 const escaped='https%3A%2F%2Fexample.org%2Frss.xml%3Ftitle%3Done+two%26lang%3D%E4%B8%AD%E6%96%87';
 assert.deepEqual(calls,[['/rest/v1.1/read/feed/71','GET'],['/rest/v1.1/read/following/mine/new?source=android&url='+escaped,'POST'],['/rest/v1.1/read/following/mine/delete?url='+escaped,'POST']]);
});
test('like has immediate original optimistic counts, one real write, no-op and explicit error rollback',async()=>{
 const pending=controlled(),calls=[];
 const model=new ReaderActions({request(...args){calls.push(args);return pending.promise;},checkContext(){}});
 model.select('id:5',document);const action=model.like(true);
 assert.deepEqual(model.snapshot(),{liked:true,likes:4,following:false,busyLike:true,busyFollow:false});
 pending.resolve(reply({},503));await assert.rejects(action,/Could not update/);
 assert.deepEqual(model.snapshot(),{liked:false,likes:3,following:false,busyLike:false,busyFollow:false});
 assert.deepEqual(calls,[[readerLikePath(address,true),'POST']]);
 assert.equal(await model.like(false),false);assert.equal(calls.length,1);
});
test('successful unlike clamps count and preserves independent follow state',async()=>{
 const calls=[],model=new ReaderActions({request:async(...args)=>{calls.push(args);return reply();},checkContext(){}});
 model.select('id:5',{...document,liked:true,likes:0,following:true});
 assert.equal(await model.like(false),true);assert.equal(model.snapshot().likes,0);assert.equal(model.snapshot().following,true);
 assert.deepEqual(calls,[[readerLikePath(address,false),'POST']]);
});
test('follow payload predicate matches original subscribed precedence and rolls back false success',async()=>{
 assert.equal(readerFollowPath('1234',true),'/rest/v1.1/sites/1234/follows/new?source=android');
 assert.equal(readerFollowSucceeded(reply({subscribed:'TRUE',is_following:false}),true),true);
 assert.equal(readerFollowSucceeded(reply({}),false),true);
 assert.equal(readerFollowSucceeded(reply({subscribed:false,is_following:true}),true),false);
 const model=new ReaderActions({request:async()=>reply({is_following:false}),checkContext(){}});model.select('id:5',document);
 await assert.rejects(model.follow(true),/Could not change/);assert.equal(model.snapshot().following,false);assert.equal(model.snapshot().busyFollow,false);
});
test('source unfollow403 falls back by URL once with original form escaping and verifies response',async()=>{
 const calls=[],model=new ReaderActions({request:async(...args)=>{calls.push(args);return calls.length===1?reply({error:'forbidden'},403):reply({subscribed:false});},checkContext(){}});
 model.select('id:5',{...document,following:true});assert.equal(await model.follow(false),true);
 assert.deepEqual(calls,[['/rest/v1.1/sites/1234/follows/mine/delete','POST'],['/rest/v1.1/read/following/mine/delete?url=https%3A%2F%2Fsite.example%2Fa%3Fx%3Dspace+here%26title%3D%27%E4%B8%AD%E6%96%87%7E%21%27','POST']]);
 assert.equal(model.snapshot().following,false);
});
test('account/post replacement cancels stale writes and prevents rollback into another document',async()=>{
 const pending=controlled(),calls=[];let current='id:5';
 const model=new ReaderActions({request(...args){calls.push(args);return pending.promise;},checkContext(account){if(account!==current)throw Error('account changed');}});
 model.select('id:5',document);const old=model.follow(true);current='id:6';
 model.select('id:6',{...document,address:{siteId:'5678',postId:'92'},likes:44,following:true});pending.resolve(reply({is_following:true}));
 await assert.rejects(old,/account or post changed/);assert.equal(model.snapshot().likes,44);assert.equal(model.snapshot().following,true);assert.equal(calls.length,1);
 model.cancel();await assert.rejects(model.like(true),/Sign in/);assert.equal(calls.length,1);
});
