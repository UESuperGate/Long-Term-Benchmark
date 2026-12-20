'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const base=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(base,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,n=>load(n.replace('./','')));return exports;}
const {statsPeriodRange,statsPeriodLabel}=load('StatsPeriod');
const {StatsVisitsRepository}=load('StatsVisits');
test('source calendar weeks and full-date years retain their actual calendar meaning',()=>{
 assert.deepEqual(statsPeriodRange('WEEKS','2026W12W14'),{start:'2026-12-14',end:'2026-12-20'});
 assert.deepEqual(statsPeriodRange('WEEKS','2025W12W29'),{start:'2025-12-29',end:'2026-01-04'});
 assert.equal(statsPeriodLabel('WEEKS','2026W12W14'),'2026-12-14 – 2026-12-20');
 assert.deepEqual(statsPeriodRange('MONTHS','2024-02'),{start:'2024-02-01',end:'2024-02-29'});
 assert.equal(statsPeriodLabel('YEARS','2026-01-01'),'2026');
 assert.equal(statsPeriodRange('WEEKS','2026W51'),null);assert.equal(statsPeriodRange('YEARS','2026'),null);
 assert.equal(statsPeriodRange('DAYS','2026-02-31'),null);
});
test('wrong wire periods cannot reach UI or durable cache, and invalid old prototype cache entries are ignored',async()=>{
 let text='',writes=0;
 const storage={read:async()=>text,write:async value=>{writes++;text=value;}};
 const transport={get:async()=>({status:200,body:JSON.stringify({date:'2026-12-16',fields:['period','views'],data:[['2026W51',200]]})})};
 const repo=new StatsVisitsRepository(storage,transport,()=>1000);repo.select({account:'owner',siteId:'701'});
 await assert.rejects(repo.fetch('WEEKS','2026-12-16'),/Invalid statistics period/);assert.equal(writes,0);
 text=JSON.stringify({schema:1,entries:[{account:'owner',siteId:'701',granularity:'WEEKS',date:'2026-12-16',quantity:15,fetchedAt:1000,visits:{date:'2026-12-16',periods:[{period:'2026W51',views:200,visitors:75,likes:0,reblogs:0,comments:0,posts:0}]}}]});
 const cold=new StatsVisitsRepository(storage,transport,()=>1000);await cold.open();cold.select({account:'owner',siteId:'701'});assert.equal(cold.cached('WEEKS','2026-12-16'),null);
});
