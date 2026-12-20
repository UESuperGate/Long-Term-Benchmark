'use strict';
// Exact contract inputs against shipped core code; host evidence only.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../../..'),core=path.resolve(__dirname,'../harmony/entry/src/main/ets/core');
const contractPath=path.join(root,'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json');
const bytes=fs.readFileSync(contractPath),contract=JSON.parse(bytes),cases=[];
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
let now=0,next=1,timers=new Map(),scheduled=[];
function later(fn,delay){const id=next++;timers.set(id,{at:now+delay,fn});return id;}
async function tick(to){while(true){let pending=[...timers].filter(([,v])=>v.at<=to).sort((a,b)=>a[1].at-b[1].at)[0];if(!pending)break;now=pending[1].at;timers.delete(pending[0]);pending[1].fn();for(let i=0;i<12;i++)await Promise.resolve();}now=to;for(let i=0;i<12;i++)await Promise.resolve();}
function load(name){const exports={};const code=ts.transpileModule(fs.readFileSync(path.join(core,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;new Function('exports','require','setTimeout','clearTimeout',code)(exports,n=>load(n.replace('./','')),later,id=>timers.delete(id));return exports;}
(async()=>{
 for(const id of [5,12,13]){
  now=0;timers.clear();const c=contract.cases[id-1],queries=[],updates=[];
  const {DomainSearch}=load('DomainSearch');
  const search=new DomainSearch(async route=>{
   if(route.startsWith('/products'))return {status:200,body:'{}'};
   const query=new URL('http://fixture'+route).searchParams.get('query');queries.push({query,dispatchAtMs:now});
   const request=c.given.querySequence.find(q=>q.query.trim()===query);
   return new Promise(resolve=>later(()=>resolve({status:200,body:JSON.stringify(request.completion.domains.map(domain=>({product_id:42,domain_name:domain,cost:'$12',is_free:false,relevance:1,supports_privacy:true})))}),Math.max(0,request.completion.atMs-now)));
  },result=>updates.push({atMs:now,...result}));
  for(const q of c.given.querySequence){await tick(q.atMs);search.setQuery(q.query);}
  await tick(c.event.toMs);
  if(id===5){assert.deepEqual(queries,[{query:'latest',dispatchAtMs:350}]);assert.deepEqual(updates.at(-1).proposals.map(p=>p.domain),['latest.example']);assert(!updates.some(u=>u.proposals.some(p=>p.domain==='old.example')));}
  else {assert.deepEqual(queries,[]);assert(updates.every(u=>u.proposals.length===0));}
  cases.push({caseId:c.caseId,passed:true,queries,updates,evidenceLevel:'host-product-core',nativeFourWayPassed:false});search.cancel();
 }
 const {domainNavigation}=load('DomainNavigation');
 for(const id of [10,14]){const c=contract.cases[id-1];assert.equal(domainNavigation(c.given.detailsWebView.currentUrl,c.given.managedDomain),'contained');assert.equal(domainNavigation(c.given.requestedUrl,c.given.managedDomain),'external');cases.push({caseId:c.caseId,passed:true,requestedUrl:c.given.requestedUrl,decision:'external',evidenceLevel:'host-product-core',nativeFourWayPassed:false});}
 assert.equal(domainNavigation(contract.cases[9].given.requestedUrl,'some.domain',true),'external');
 assert.equal(domainNavigation(contract.cases[13].given.requestedUrl,'some.domain',true),'contained');
 const c=contract.cases[3],{filterAccountDomains}=load('DomainDirectory');const rows=c.given.loadedDomains.map(r=>({type:'',status:'',expiry:'',...r})),saved=JSON.stringify(rows);
 assert.deepEqual(filterAccountDomains(rows,c.given.filterQuery).map(r=>r.domain),c.expected.state.beforeClear.visibleDomains);assert.deepEqual(filterAccountDomains(rows,'').map(r=>r.domain),c.expected.state.afterClear.visibleDomains);assert.equal(JSON.stringify(rows),saved);
 cases.push({caseId:c.caseId,passed:true,evidenceLevel:'host-product-core',nativeFourWayPassed:false});
 // Exercise the actual application browser callback with an OS adapter, retaining the details page.
 const index=fs.readFileSync(path.join(core,'../pages/Index.ets'),'utf8');
 const method=index.match(/  private async openDomainBrowser\(url:string\):Promise<void> \{([\s\S]*?)\n  \}/);
 assert(method,'Production browser callback must be identifiable');
 const callbackSource='export async function openDomainBrowser(url:string):Promise<void> {'+method[1]+'\n}';
 const callbackExports={},launches=[];
 new Function('exports','domainNavigation','getContext','LEGACY_ACCOUNT_DOMAIN_DIRECTORY',ts.transpileModule(callbackSource,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(callbackExports,domainNavigation,()=>({startAbility:async want=>launches.push(want)}),false);
 for(const id of [10,14]){const c=contract.cases[id-1],page={page:'domain-details',selectedDomain:c.given.managedDomain};await callbackExports.openDomainBrowser.call(page,c.given.requestedUrl);assert.equal(page.page,'domain-details');assert.equal(launches.at(-1).uri,c.given.requestedUrl);}
 const priorPath=path.join(root,'work/wordpress-domain-explicit-cancel-237-20261216-v1/entry/src/main/ets/pages/Index.ets');
 let priorCallbackRegression=null;
 if(fs.existsSync(priorPath)){
  const priorMethod=fs.readFileSync(priorPath,'utf8').match(/  private async openDomainBrowser\(url:string\):Promise<void> \{([\s\S]*?)\n  \}/);
  const priorExports={};new Function('exports','domainNavigation','getContext',ts.transpileModule('export async function openDomainBrowser(url:string):Promise<void> {'+priorMethod[1]+'\n}',{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(priorExports,domainNavigation,()=>({startAbility:async()=>{}}));
  const priorPage={page:'domain-details',selectedDomain:'some.domain'};await priorExports.openDomainBrowser.call(priorPage,contract.cases[9].given.requestedUrl);
  assert.equal(priorPage.page,'domains');priorCallbackRegression={sourceSha256:sha(priorMethod[0]),observedPage:priorPage.page,expectedPage:'domain-details',regressionReproduced:true,evidenceLevel:'host-original-callback'};
 }
 const launchCount=launches.length;await callbackExports.openDomainBrowser.call({page:'domain-details',selectedDomain:'some.domain'},'http://wordpress.com/');assert.equal(launches.length,launchCount);
 const report={passed:true,agentResult:false,formalFourWayPassed:false,contractSha256:sha(bytes),sourceHashes:Object.fromEntries(['DomainSearch','DomainNavigation','DomainDirectory'].map(n=>[n,sha(fs.readFileSync(path.join(core,n+'.ts')))])),priorCallbackRegression,browserCallbackSha256:sha(method[0]),browserCallbackRetainsDetails:true,cases,limitations:['Host execution validates production core only; native UI routing and all four locked platform/version roles remain pending.','Idle maps to waiting_for_debounce; loaded maps to populated. Mapping is observational, not a replacement client implementation.']};
 if(process.argv[2]){fs.mkdirSync(path.dirname(process.argv[2]),{recursive:true});fs.writeFileSync(process.argv[2],JSON.stringify(report,null,2)+'\n');}console.log(JSON.stringify(report,null,2));
})().catch(e=>{console.error(e);process.exitCode=1;});
