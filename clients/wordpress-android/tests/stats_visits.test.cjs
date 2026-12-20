'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(source,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,n=>load(n.replace('./','')));return exports;}
const {StatsVisitsRepository,decodeStatsVisits,statsVisitsPath}=load('StatsVisits');
const reply=(views=42,weekly=false)=>({status:200,body:JSON.stringify({date:'2026-12-16',unit:weekly?'week':'day',fields:['visitors','period','comments','views','likes'],data:[[8,weekly?'2026W12W07':'2026-12-15',1,12,2],null,[10,weekly?'2026W12W14':'2026-12-16',3,views,4],[1,'',1,1,1]]})});

test('statistics use original named fields and period rows rather than positional or local post counts',()=>{
  assert.equal(statsVisitsPath('42','MONTHS','2026-12-16'),'/rest/v1.1/sites/42/stats/visits?unit=month&quantity=15&date=2026-12-16');
  assert.deepEqual(decodeStatsVisits(reply()),{date:'2026-12-16',periods:[
    {period:'2026-12-15',views:12,visitors:8,likes:2,reblogs:0,comments:1,posts:0},
    {period:'2026-12-16',views:42,visitors:10,likes:4,reblogs:0,comments:3,posts:0},
  ]});
  assert.throws(()=>decodeStatsVisits({status:403,body:'{}'}),/HTTP 403/);
  assert.deepEqual(decodeStatsVisits({status:200,body:'{"date":"today","fields":[],"data":[]}'}),{date:'today',periods:[]});
});

test('statistics freshness is five minutes, forced refresh bypasses it and disk survives cold reopen',async()=>{
  let text='',now=1000,calls=0;
  const storage={read:async()=>text,write:async value=>{text=value;}};
  const transport={get:async(path,forced)=>{calls++;return reply(calls*42,path.includes('unit=week'));}};
  let repo=new StatsVisitsRepository(storage,transport,()=>now);await repo.open();repo.select({account:'owner',siteId:'42'});
  assert.equal((await repo.fetch('DAYS','2026-12-16')).periods[1].views,42);
  repo=new StatsVisitsRepository(storage,transport,()=>now);await repo.open();repo.select({account:'owner',siteId:'42'});
  const cached=await repo.fetch('DAYS','2026-12-16');cached.periods[1].views=999;
  assert.equal((await repo.fetch('DAYS','2026-12-16')).periods[1].views,42);assert.equal(calls,1);
  assert.equal((await repo.fetch('DAYS','2026-12-16',true)).periods[1].views,84);assert.equal(calls,2);
  now+=300000;await repo.fetch('DAYS','2026-12-16');assert.equal(calls,3);
  repo.select({account:'other-owner',siteId:'42'});await repo.fetch('DAYS','2026-12-16');assert.equal(calls,4);
  await repo.fetch('WEEKS','2026-12-16');assert.equal(calls,5);
});

test('a response after logout cannot populate a new account or write the old cache',async()=>{
  let finish,writes=0;
  const repo=new StatsVisitsRepository({read:async()=>'',write:async()=>{writes++;}}, {get:()=>new Promise(resolve=>{finish=resolve;})});
  repo.select({account:'old',siteId:'42'});const pending=repo.fetch('DAYS','2026-12-16');
  repo.select({account:'new',siteId:'99'});finish(reply());
  await assert.rejects(pending,/account or site changed/);assert.equal(writes,0);
});

test('a failed durable write leaves previous statistics available for retry',async()=>{
  let text='',fail=false,calls=0;
  const storage={read:async()=>text,write:async value=>{if(fail)throw new Error('disk full');text=value;}};
  const repo=new StatsVisitsRepository(storage,{get:async()=>reply(++calls*42)},()=>1000);
  repo.select({account:'owner',siteId:'42'});await repo.fetch('DAYS','2026-12-16');fail=true;
  await assert.rejects(repo.fetch('DAYS','2026-12-16',true),/disk full/);
  assert.equal((await repo.fetch('DAYS','2026-12-16')).periods[1].views,42);
  fail=false;assert.equal((await repo.fetch('DAYS','2026-12-16',true)).periods[1].views,126);
});

test('stale statistics stay available during a failed refresh and corrupt cache rows are rejected',async()=>{
 let text='',now=1000,fail=false;
 const storage={read:async()=>text,write:async value=>{text=value;}};
 const repo=new StatsVisitsRepository(storage,{get:async()=>fail?{status:503,body:'{}'}:reply()},()=>now);
 repo.select({account:'owner',siteId:'42'});await repo.fetch('DAYS','2026-12-16');now+=300001;fail=true;
 await assert.rejects(repo.fetch('DAYS','2026-12-16'),/HTTP 503/);
 assert.equal(repo.cached('DAYS','2026-12-16').periods[1].views,42);
 const corrupt=JSON.parse(text);corrupt.entries[0].visits.periods[0].views='not-a-count';text=JSON.stringify(corrupt);
 await assert.rejects(new StatsVisitsRepository(storage,{get:async()=>reply()}).open(),/Saved statistics/);
});

test('a legitimate empty visits result stays empty through durable cache and cold restore',async()=>{
 let text='',calls=0;
 const storage={read:async()=>text,write:async value=>{text=value;}};
 const transport={get:async()=>{calls++;return {status:200,body:JSON.stringify({date:'2026-12-16',fields:['period','views','visitors'],data:[]})};}};
 let repo=new StatsVisitsRepository(storage,transport,()=>1000);repo.select({account:'owner',siteId:'42'});
 assert.deepEqual((await repo.fetch('DAYS','2026-12-16')).periods,[]);
 repo=new StatsVisitsRepository(storage,transport,()=>1000);await repo.open();repo.select({account:'owner',siteId:'42'});
 assert.deepEqual(repo.cached('DAYS','2026-12-16').periods,[]);
 assert.deepEqual((await repo.fetch('DAYS','2026-12-16')).periods,[]);assert.equal(calls,1);
 repo.select({account:'other-owner',siteId:'42'});assert.equal(repo.cached('DAYS','2026-12-16'),null);
});
test('authentication revoked during a durable visits write cannot return its old account data',async()=>{
 let finish,valid=true;
 const repo=new StatsVisitsRepository({read:async()=>'',write:()=>new Promise(resolve=>{finish=resolve;})},{checkContext:()=>{if(!valid)throw new Error('session expired');},get:async()=>reply()});
 repo.select({account:'owner',siteId:'701'});const pending=repo.fetch('DAYS','2026-12-16');
 while(!finish)await new Promise(resolve=>setImmediate(resolve));
 valid=false;finish();await assert.rejects(pending,/session expired/);assert.throws(()=>repo.cached('DAYS','2026-12-16'),/session expired/);
});
