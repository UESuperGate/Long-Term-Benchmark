'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(source,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,n=>load(n.replace('./','')));return exports;}
const {CloudAuthentication}=load('CloudAuthentication'),{CloudRest}=load('CloudRest'),{StatsVisitsRepository}=load('StatsVisits');
const config={loginEndpoint:'https://wordpress.com/wp-login.php?action=login-endpoint',tokenEndpoint:'https://public-api.wordpress.com/oauth2/token',clientId:'fixture',clientSecret:'fixture-secret'};
async function account(){let text='',issued=0;const auth=new CloudAuthentication({exchange:async()=>({status:200,body:JSON.stringify({access_token:'token-'+(++issued)})})},{read:async()=>text,write:async value=>{text=value;}},config);await auth.authenticate('first','fixture-password');return {auth,stored:()=>text};}

test('actual cloud REST and statistics repository compose an authenticated original-shaped request',async()=>{
 const {auth}=await account(),calls=[];
 const api=new CloudRest(auth,{exchange:async(url,method,headers,body)=>{calls.push({url,method,headers,body});return {status:200,body:JSON.stringify({date:'2026-12-16',fields:['period','views'],data:[['2026-12-16',64]]})};}});
 const repo=new StatsVisitsRepository({read:async()=>'',write:async()=>{}},api);repo.select({account:api.accountKey(),siteId:'42'});
 assert.equal((await repo.fetch('DAYS','2026-12-16',true)).periods[0].views,64);
 assert.equal(calls[0].url,'https://public-api.wordpress.com/rest/v1.1/sites/42/stats/visits?unit=day&quantity=15&date=2026-12-16');
 assert.equal(calls[0].method,'GET');assert.equal(calls[0].headers.Authorization,'Bearer token-1');assert.equal(calls[0].body,undefined);
});

test('late expired-token response cannot sign out a replacement account or replay its request',async()=>{
 const {auth}=await account();let finish,calls=0;
 const api=new CloudRest(auth,{exchange:()=>{calls++;return new Promise(resolve=>{finish=resolve;});}});
 const pending=api.request('/rest/v1.1/sites/42/posts/new','POST','{"title":"private"}');
 await auth.authenticate('second','different-password');
 finish({status:401,body:'{"error":"invalid_token"}'});
 await assert.rejects(pending,/account changed/);assert.equal(auth.snapshot().username,'second');assert.equal(auth.snapshot().phase,'authenticated');assert.equal(calls,1);
});

test('permission errors retain the session, identified token expiry clears it without a retry',async()=>{
 const {auth,stored}=await account();const replies=[{status:403,body:'{"error":"forbidden"}'},{status:401,body:'{"error":"invalid_token"}'}];let calls=0;
 const api=new CloudRest(auth,{exchange:async()=>{calls++;return replies.shift();}});
 assert.equal((await api.get('/rest/v1.1/sites/42/stats/visits')).status,403);assert.equal(auth.snapshot().phase,'authenticated');
 await assert.rejects(api.get('/rest/v1.1/me'),/session expired/);assert.equal(stored(),'null');assert.equal(auth.snapshot().phase,'credentials');assert.equal(calls,2);
});

test('cloud API cannot send its bearer to caller-supplied hosts or traversal paths',async()=>{
 const {auth}=await account();let calls=0;const api=new CloudRest(auth,{exchange:async()=>{calls++;throw new Error('Unexpected request');}});
 for(const route of ['https://other.test/rest/v1.1/me','//other.test/rest/me','/rest/v1.1/../me','/rest/v1.1/%2e%2e/me'])await assert.rejects(api.get(route),/Invalid/);
 assert.equal(calls,0);
});

test('a fresh statistics cache cannot bypass cloud logout or account replacement',async()=>{
 const {auth}=await account();
 const api=new CloudRest(auth,{exchange:async()=>({status:200,body:'{"date":"2026-12-16","fields":["period","views"],"data":[["2026-12-16",42]]}'})});
 const repo=new StatsVisitsRepository({read:async()=>'',write:async()=>{}},api);repo.select({account:api.accountKey(),siteId:'42'});
 await repo.fetch('DAYS','2026-12-16');await auth.logout();
 await assert.rejects(repo.fetch('DAYS','2026-12-16'),/statistics account changed/);
 await auth.authenticate('second','fixture-password');
 await assert.rejects(repo.fetch('DAYS','2026-12-16'),/statistics account changed/);
});

test('verified account IDs keep alias logins together and different identities apart',async()=>{
 const {auth}=await account();let calls=0;
 const api=new CloudRest(auth,{exchange:async()=>{calls++;return {status:200,body:'{"date":"2026-12-16","fields":["period","views"],"data":[["2026-12-16",42]]}'};}});
 const repo=new StatsVisitsRepository({read:async()=>'',write:async()=>{}},api);
 api.bindAccountIdentity('7101');repo.select({account:api.accountKey(),siteId:'42'});await repo.fetch('DAYS','2026-12-16');
 await auth.authenticate('alias@example.test','fixture-password');
 await assert.rejects(repo.fetch('DAYS','2026-12-16'),/statistics account changed/);
 api.bindAccountIdentity('7101');repo.select({account:api.accountKey(),siteId:'42'});await repo.fetch('DAYS','2026-12-16');assert.equal(calls,1);
 await auth.authenticate('different','fixture-password');api.bindAccountIdentity('7102');
 repo.select({account:api.accountKey(),siteId:'42'});await repo.fetch('DAYS','2026-12-16');assert.equal(calls,2);
});
