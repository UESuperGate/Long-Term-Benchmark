'use strict';
const {rcpBoundary,utilBoundary}=require('./rcp_test_boundary.cjs');
// Production auth/REST/statistics and actual HTTP adapter; Node replaces only OS networking/storage.
const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),assert=require('node:assert/strict');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const [mode,configFile,outFolder]=process.argv.slice(2),config=JSON.parse(fs.readFileSync(configFile,'utf8'));
const out=path.resolve(outFolder),source=path.resolve(__dirname,'../harmony/entry/src/main/ets');
const cache=new Map(),calls=[];
function exchange(url,options){return new Promise((resolve,reject)=>{
 const body=options.extraData;calls.push({path:new URL(url).pathname,method:options.method});
 const request=http.request(url,{method:options.method,headers:{...options.header,...(body!==undefined?{'Content-Length':Buffer.byteLength(body)}:{})}},response=>{
  const parts=[];response.on('data',x=>parts.push(x));response.on('end',()=>resolve({responseCode:response.statusCode,header:response.headers,result:Buffer.concat(parts).toString('utf8')}));
 });request.on('error',reject);request.setTimeout(15000,()=>request.destroy(new Error('Fixture timeout')));if(body!==undefined)request.write(body);request.end();
});}
const native={RequestMethod:Object.fromEntries(['GET','HEAD','POST','PUT','DELETE'].map(x=>[x,x])),HttpDataType:{STRING:0},createHttp:()=>({request:exchange,destroy(){}})};
function load(file){if(cache.has(file))return cache.get(file);const exports={};cache.set(file,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>{
 if(name==='@kit.RemoteCommunicationKit')return rcpBoundary(native);if(name==='@ohos.util')return utilBoundary;
  if(name==='@ohos.net.http')return {default:native};if(name==='@ohos.base')return {};
 const base=path.resolve(path.dirname(file),name);return load(fs.existsSync(base+'.ts')?base+'.ts':base+'.ets');
});return exports;}
function storage(name){const file=path.join(out,name);return {read:async()=>fs.existsSync(file)?fs.readFileSync(file,'utf8'):'',write:async value=>{fs.writeFileSync(file+'.tmp',value);fs.renameSync(file+'.tmp',file);}};}
const {CloudAuthentication}=load(path.join(source,'core/CloudAuthentication.ts'));
const {CloudRest}=load(path.join(source,'core/CloudRest.ts'));
const {StatsVisitsRepository}=load(path.join(source,'core/StatsVisits.ts'));
const {StatsInsightsRepository}=load(path.join(source,'core/StatsInsights.ts'));
const {StatsLatestPostRepository}=load(path.join(source,'core/StatsLatestPost.ts'));
const {WordPressHttp}=load(path.join(source,'platform/WordPressHttp.ets'));
const transport=new WordPressHttp(),tokenStorage=storage('ephemeral-issued-token.json');
const auth=new CloudAuthentication(transport,tokenStorage,{loginEndpoint:config.origin+'/wp-login.php?action=login-endpoint',tokenEndpoint:config.origin+'/oauth2/token',clientId:config.clientId,clientSecret:config.clientSecret,protocol:config.authProtocol||'fluxc-2.55.1'});
const api=new CloudRest(auth,transport,config.origin);
const statistics=new StatsVisitsRepository(storage('statistics-cache.json'),api);
const insights=new StatsInsightsRepository(storage('insights-cache.json'),api);
const report={passed:false,agentResult:false,nativeClientPassed:false,phase:mode,steps:[]};
function step(name){report.steps.push({name,passed:true});}
(async()=>{
 try{
  if(mode==='prime'){
   assert.equal((await auth.authenticate(config.username,'incorrect-password')).phase,'error');step('server-rejected-wrong-password');
   assert.equal((await auth.authenticate(config.username,config.password)).phase,'two_factor');step('real-HTTP-two-factor-challenge');
   assert.equal((await auth.submitTwoFactor('incorrect')).errorCode,'invalid_otp');step('server-rejected-wrong-OTP');
   assert.equal((await auth.submitTwoFactor('',true)).phase,'two_factor');step('SMS-resend-retains-challenge');
   assert.equal((await auth.submitTwoFactor(config.otp)).phase,'authenticated');step('valid-OTP-issued-session');
   const account=JSON.parse((await api.get('/rest/v1.1/me')).body);assert.equal(account.username,config.username);api.bindAccountIdentity(String(account.ID));
   const sites=JSON.parse((await api.get('/rest/v1.1/me/sites')).body);assert.equal(sites.sites[0].ID,701);step('authenticated-account-and-sites');
   await statistics.open();statistics.select({account:api.accountKey(),siteId:'701'});
   await assert.rejects(statistics.fetch('DAYS','2026-12-16'),/HTTP 503/);step('actual-HTTP-stats-failure');
   const visits=await statistics.fetch('DAYS','2026-12-16');assert.equal(visits.periods.at(-1).views,64);step('explicit-stats-retry-read-real-periods');
   const before=calls.length;await statistics.fetch('DAYS','2026-12-16');assert.equal(calls.length,before);step('fresh-cache-does-not-request');
   await statistics.fetch('DAYS','2026-12-16',true);assert.equal(calls.length,before+1);step('forced-refresh-dispatches');
   if(config.insights){
    await insights.open();insights.select({account:api.accountKey(),siteId:'701'});
    assert.equal((await insights.fetchAllTime()).views,4321);step('all-time-distinct-remote-total');
    await assert.rejects(insights.fetchSummary(),/HTTP 503/);assert.equal(insights.cachedSummary(),null);step('independent-summary-service-error');
    assert.equal((await insights.fetchSummary(true)).likes,42);step('explicit-summary-retry');
    const latest=new StatsLatestPostRepository(storage('latest-post-cache.json'),api);latest.select({account:api.accountKey(),siteId:'701'});if(config.latestPostFault){await assert.rejects(latest.fetch(),/HTTP 503/);assert.equal(latest.cached(),null);step('failed-detail-cannot-create-partial-latest-cache');}const post=await latest.fetch();assert.equal(post.id,'91');assert.equal(post.views,49);assert.deepEqual(post.dayViews,[{period:'2026-12-15',views:17},{period:'2026-12-16',views:32}]);step('latest-post-two-real-HTTP-requests-complete-before-cache');
    const popular=await insights.fetchPopular();assert.deepEqual(popular,{dayOfWeek:2,hour:14,dayPercent:24.5,hourPercent:13.25});step('popular-time-independent-remote-fractional-values');
    const today=await insights.fetchToday('2026-12-16');assert.equal(today.views,64);assert.equal(today.period,'2026-12-16');step('today-quantity-one-independent-of-overview-cache');
   }
   assert.equal((await api.get('/rest/v1.1/sites/702/stats/visits?unit=day&quantity=15&date=2026-12-16')).status,403);
   assert.equal(auth.snapshot().phase,'authenticated');step('other-account-site-denied-without-losing-session');
  }else if(mode==='expired'){
   assert.equal((await auth.restore()).phase,'authenticated');step('cold-restored-issued-token');
   await statistics.open();statistics.select({account:api.accountKey(),siteId:'701'});
   await assert.rejects(api.get('/rest/v1.1/me'),/session expired/);assert.equal(await tokenStorage.read(),'null');step('independently-revoked-token-cleared');
   await assert.rejects(statistics.fetch('DAYS','2026-12-16'),/statistics account changed/);step('cache-cannot-bypass-expired-session');
  }else throw new Error('Unknown protocol phase');
  report.passed=true;
 }catch(error){report.error=String(error.message||error);process.exitCode=1;}
 finally{report.requests=calls;fs.writeFileSync(path.join(out,mode+'-report.json'),JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify({phase:mode,passed:report.passed}));}
})();
