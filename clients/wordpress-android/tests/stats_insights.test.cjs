'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const base=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(base,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,n=>load(n.replace('./','')));return exports;}
const {StatsInsightsRepository,decodeStatsAllTime,decodeStatsSummary,decodeStatsPopular,statsPopularWeekday,hasStatsPopularActivity,statsInsightPath,hasStatsAllTimeData,hasStatsTodayData}=load('StatsInsights');
const reply=body=>({status:200,body:JSON.stringify(body)});
const allTime={date:'2026-12-16',stats:{visitors:1234,views:4321,posts:73,views_best_day:'2026-11-30',views_best_day_total:77}};
const summary={likes:42,comments:31,followers:12};
function memory(){let text='';return {read:async()=>text,write:async value=>{text=value;},text:()=>text};}
test('source all-time and summary fields come from their distinct API responses',()=>{
 assert.equal(statsInsightPath('701','all_time'),'/rest/v1.1/sites/701/stats');
 assert.equal(statsInsightPath('701','summary'),'/rest/v1.1/sites/701/stats/summary');
 assert.deepEqual(decodeStatsAllTime(reply(allTime)),{date:'2026-12-16',visitors:1234,views:4321,posts:73,bestDay:'2026-11-30',bestDayViews:77});
 assert.deepEqual(decodeStatsSummary(reply(summary)),summary);
 assert.deepEqual(decodeStatsSummary(reply({likes:null,comments:'7'})),{likes:0,comments:7,followers:0});
 assert.deepEqual(decodeStatsAllTime(reply({stats:null})),{date:'',visitors:0,views:0,posts:0,bestDay:'',bestDayViews:0});
 assert.throws(()=>decodeStatsAllTime(reply({stats:[]})),/Invalid/);
 assert.throws(()=>decodeStatsSummary(reply({likes:'not-a-count'})),/count/);
 assert.throws(()=>decodeStatsSummary({status:403,body:'{}'}),/HTTP 403/);
 assert.equal(hasStatsAllTimeData(decodeStatsAllTime(reply({stats:null}))),false);
 assert.equal(hasStatsAllTimeData(decodeStatsAllTime(reply({stats:{posts:1}}))),true);
 assert.equal(hasStatsTodayData({period:'2026-12-16',views:0,visitors:0,likes:0,reblogs:10,comments:0,posts:1}),false);
 assert.equal(hasStatsTodayData({period:'2026-12-16',views:0,visitors:0,likes:1,reblogs:0,comments:0,posts:0}),true);
});
test('parallel insight blocks are durably merged, independently cached and restored',async()=>{
 const storage=memory(),calls=[];let now=1000;
 const transport={get:async(url,forced)=>{calls.push({url,forced});return reply(url.endsWith('/summary')?summary:allTime);}};
 let repo=new StatsInsightsRepository(storage,transport,()=>now);repo.select({account:'id:7101',siteId:'701'});
 await Promise.all([repo.fetchAllTime(),repo.fetchSummary()]);
 assert.equal(JSON.parse(storage.text()).entries.length,2);
 repo=new StatsInsightsRepository(storage,transport,()=>now);await repo.open();repo.select({account:'id:7101',siteId:'701'});
 const value=await repo.fetchAllTime();value.views=999;assert.equal(repo.cachedAllTime().views,4321);assert.equal((await repo.fetchSummary()).likes,42);assert.equal(calls.length,2);
 await repo.fetchSummary(true);assert.equal(calls.length,3);assert.equal(calls.at(-1).forced,true);
 now+=300000;await repo.fetchAllTime();assert.equal(calls.length,4);
 repo.select({account:'id:7102',siteId:'701'});assert.equal(repo.cachedAllTime(),null);await repo.fetchAllTime();assert.equal(calls.length,5);
});
test('today has a quantity-one request and its own date key rather than overview data',async()=>{
 const calls=[],storage=memory();
 const repo=new StatsInsightsRepository(storage,{get:async(url)=>{calls.push(url);return reply({date:'2026-12-16',fields:['period','views','visitors'],data:[['2026-12-16',64,16]]});}},()=>1000);
 repo.select({account:'owner',siteId:'701'});
 assert.equal((await repo.fetchToday('2026-12-16')).views,64);
 assert.equal(calls[0],'/rest/v1.1/sites/701/stats/visits?unit=day&quantity=1&date=2026-12-16');
 await repo.fetchToday('2026-12-16');assert.equal(calls.length,1);await repo.fetchToday('2026-12-17');assert.equal(calls.length,2);
 assert.equal(JSON.parse(storage.text()).entries.length,2);
 const empty=new StatsInsightsRepository(memory(),{get:async()=>reply({date:'2026-12-16',fields:['period','views'],data:[]})});empty.select({account:'owner',siteId:'701'});
 assert.equal((await empty.fetchToday('2026-12-16')).views,0);
});
test('a late account response cannot write or populate the newly selected account',async()=>{
 let finish,writes=0;
 const repo=new StatsInsightsRepository({read:async()=>'',write:async()=>{writes++;}},{get:()=>new Promise(resolve=>{finish=resolve;})});
 repo.select({account:'old',siteId:'701'});const pending=repo.fetchAllTime();repo.select({account:'new',siteId:'703'});finish(reply(allTime));
 await assert.rejects(pending,/account or site changed/);assert.equal(writes,0);
});
test('expired authentication cannot use fresh insight cache and failed writes preserve old data',async()=>{
 let text='',fail=false,valid=true;
 const storage={read:async()=>text,write:async value=>{if(fail)throw new Error('disk full');text=value;}};
 const repo=new StatsInsightsRepository(storage,{checkContext:()=>{if(!valid)throw new Error('session expired');},get:async()=>reply(allTime)},()=>1000);repo.select({account:'owner',siteId:'701'});
 await repo.fetchAllTime();fail=true;await assert.rejects(repo.fetchAllTime(true),/disk full/);assert.equal(repo.cachedAllTime().views,4321);
 valid=false;assert.throws(()=>repo.cachedAllTime(),/session expired/);await assert.rejects(repo.fetchAllTime(),/session expired/);
 const saved=JSON.parse(text);saved.entries[0].allTime.views='corrupt';text=JSON.stringify(saved);
 await assert.rejects(new StatsInsightsRepository(storage,{get:async()=>reply(allTime)}).open(),/Saved insights/);
});
test('authentication revoked during a durable insight write cannot return that data',async()=>{
 let finish,valid=true;
 const repo=new StatsInsightsRepository({read:async()=>'',write:()=>new Promise(resolve=>{finish=resolve;})},{checkContext:()=>{if(!valid)throw new Error('session expired');},get:async()=>reply(allTime)});
 repo.select({account:'owner',siteId:'701'});const pending=repo.fetchAllTime();
 while(!finish)await new Promise(resolve=>setImmediate(resolve));
 valid=false;finish();await assert.rejects(pending,/session expired/);assert.throws(()=>repo.cachedAllTime(),/session expired/);
});
test('popular day/hour keeps source percentages and Monday-zero mapping in its own cache block',async()=>{
 assert.equal(statsInsightPath('701','popular'),'/rest/v1.1/sites/701/stats/insights');
 const data={highest_day_of_week:2,highest_hour:14,highest_day_percent:24.5,highest_hour_percent:13.25};
 assert.deepEqual(decodeStatsPopular(reply(data)),{dayOfWeek:2,hour:14,dayPercent:24.5,hourPercent:13.25});
 assert.equal(statsPopularWeekday(0),'Monday');assert.equal(statsPopularWeekday(6),'Sunday');assert.equal(statsPopularWeekday(2),'Wednesday');
 assert.equal(hasStatsPopularActivity(decodeStatsPopular(reply({}))),false);
 assert.throws(()=>decodeStatsPopular(reply({highest_hour_percent:'not-a-percent'})),/percentage/);
 const storage=memory();let calls=0;
 let repo=new StatsInsightsRepository(storage,{get:async()=>{calls++;return reply(data);}},()=>1000);repo.select({account:'owner',siteId:'701'});
 assert.equal((await repo.fetchPopular()).hourPercent,13.25);
 repo=new StatsInsightsRepository(storage,{get:async()=>{throw new Error('cold cache made a request');}},()=>1000);await repo.open();repo.select({account:'owner',siteId:'701'});
 assert.equal((await repo.fetchPopular()).dayOfWeek,2);assert.equal(calls,1);
 repo.select({account:'other',siteId:'701'});assert.equal(repo.cachedPopular(),null);
});
