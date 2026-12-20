'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets'),cache=new Map();function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'core',name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
const {RemoteConfigurationStore,PersistentHybridAssignment,kotlinAbGroup}=core('RemoteConfiguration'),{HybridSearchController,HybridSearchPreferences,hybridEligible}=core('HybridSearch');
function disk(){let raw='',writes=0,fail=false;return{read:async()=>raw,write:async value=>{if(fail)throw Error('storage write failed');raw=value;writes++;},raw:()=>raw,writes:()=>writes,fail:value=>fail=value};}
test('experiment assignment matches original Kotlin 2.3.21 and 2.4.0 JVM golden seed vectors',()=>{
 const golden=JSON.parse(fs.readFileSync(path.join(__dirname,'fixtures/hybrid-kotlin-ab-vectors-20261217.json'),'utf8'));for(const row of golden.vectors)assert.equal(kotlinAbGroup(row.seed),row.group,'seed '+row.seed);
});
test('AB group is assigned and durably written once, shared by concurrent opens and cold instances',async()=>{
 const storage=disk(),a=new PersistentHybridAssignment(storage,()=>1797450000000);assert.equal(a.name(),'control');await Promise.all([a.open(),a.open()]);assert.equal(storage.writes(),1);assert.ok(['control','lexicalsemantic','semanticlexical'].includes(a.name()));
 const cold=new PersistentHybridAssignment(storage,()=>0);await cold.open();assert.equal(cold.name(),a.name());assert.equal(storage.writes(),1);assert.ok(Object.hasOwn(JSON.parse(storage.raw()),'ab_test_apps_hybridsearch'));
});
test('remote flags default false and refresh complete JSON once per durable six-hour interval',async()=>{
 let now=10*3600000,calls=0;const storage=disk(),a=new RemoteConfigurationStore(storage,()=>now);await a.open();assert.equal(a.hybridEnabled(),false);const raw=JSON.stringify({androidv1:{hybridSearchEnabled:true},commonv1:{untouched:[1,2,3]}});
 await Promise.all([a.refreshIfDue(async()=>{calls++;return raw;}),a.refreshIfDue(async()=>{calls++;return raw;})]);assert.equal(calls,1);assert.equal(a.raw(),raw);assert.equal(a.hybridEnabled(),true);
 const cold=new RemoteConfigurationStore(storage,()=>now);await cold.open();await cold.refreshIfDue(async()=>{calls++;return '{}';});assert.equal(calls,1);assert.equal(cold.raw(),raw);
 now+=6*3600000;await cold.refreshIfDue(async()=>{calls++;return '{}';});assert.equal(calls,2);assert.equal(cold.hybridEnabled(),false);
});
test('failed writes, invalid flags and stale callbacks retain prior configuration rather than inventing activation',async()=>{
 const storage=disk();let now=10*3600000;const a=new RemoteConfigurationStore(storage,()=>now);await a.open();await a.refreshIfDue(async()=>'{}');now+=6*3600000;
 storage.fail(true);await assert.rejects(a.refreshIfDue(async()=>'{"androidv1":{"hybridSearchEnabled":true}}'),/storage write failed/);assert.equal(a.hybridEnabled(),false);storage.fail(false);
 await assert.rejects(a.refreshIfDue(async()=>'{"androidv1":{"hybridSearchEnabled":"true"}}'),/Invalid hybrid/);assert.equal(a.hybridEnabled(),false);
 const writes=storage.writes();await a.refreshIfDue(async()=>'{"androidv1":{"hybridSearchEnabled":true}}',()=>false);assert.equal(storage.writes(),writes);assert.equal(a.hybridEnabled(),false);
});
test('default preference and opt-in do not enter hybrid without explicit action; task04 languages and policy gates apply',async()=>{
 const storage=disk();let requests=0;const settings={language:'en',remoteEnabled:true,experimentGroup:'lexicalsemantic',hybridEnabled:false,supportedLanguages:['en','pt','fr','el'],query:'Paris'};
 const controller=await HybridSearchController.create(storage,settings,{prefix:async()=>{requests++;return['Paris'];},fullText:async()=>[],semantic:async()=>[]},{submit:async()=>{}},{request:()=>{}});
 assert.equal(controller.currentSettings().hybridEnabled,false);await controller.submit();assert.equal(requests,0);await controller.optIn();assert.equal(controller.mode,'standard');assert.equal(requests,0);controller.openHybrid();await controller.submit();assert.equal(requests,1);
 assert.ok(hybridEligible({...settings,language:'pt',hybridEnabled:true}));assert.equal(hybridEligible({...settings,hybridEnabled:true,experimentGroup:'unknown'}),false);assert.equal(hybridEligible({...settings,hybridEnabled:true,remoteEnabled:false}),false);
 controller.updateFeature(false,'lexicalsemantic',['en','pt','fr','el']);assert.equal(controller.mode,'standard');const cold=new HybridSearchPreferences(storage);assert.equal(await cold.loadEnabled(false),true);
});
test('actual Index search method keeps normal search until the explicit semantic entry was requested',async()=>{
 const source=fs.readFileSync(path.join(root,'pages/Index.ets'),'utf8');const start=source.indexOf('  private async search(more: boolean)'),end=source.indexOf('  private async open(',start);assert.ok(start>=0&&end>start);
 let standard=0,hybrid=0;const runtime={hybridIsEligible:()=>true,search:async()=>{standard++;return{pages:[{language:'fr',title:'Paris'}],continuation:null};},hybridSubmit:async()=>{hybrid++;return{phase:'success'};}};
 const body=ts.transpileModule('class Subject {\n'+source.slice(start,end)+'\n}',{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.None}}).outputText;
 const Subject=new Function('Runtime','pageKey',body+'\nreturn Subject;')(runtime,page=>page.language+':'+page.title),subject=new Subject();Object.assign(subject,{searchVersion:0,query:'Paris',searchLanguage:'fr',language:'en',hybridEnabled:true,hybridRequested:false,searchPlaces:false,clearHybrid(){this.hybridRequested=false;this.hybridMode='standard';},applyHybridState(){this.hybridMode='hybrid';this.hybridLexical=['Paris'];this.hybridSemantic=[];}});
 await subject.search(false);assert.equal(standard,1);assert.equal(hybrid,0);subject.hybridRequested=true;await subject.search(false);assert.equal(hybrid,1);assert.equal(standard,1);
});
test('actual Runtime factory respects remote/group gating and routes lexical through the selected WikiSite origin',async()=>{
 const source=fs.readFileSync(path.join(root,'app/Runtime.ets'),'utf8'),exports={},Stub=class{},native=new Proxy({},{get:()=>Stub}),values=new Map();
 class Storage{constructor(_directory,name){this.name=name;}async read(){return values.get(this.name)||'';}async write(value){values.set(this.name,value);}}
 new Function('exports','require',ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>{
  if(name==='../platform/NativeStorage')return{NativeStateStorage:Storage};
  if(name.startsWith('../core/')&&['HybridSearch','RemoteConfiguration','ProductProfile','ProductProfileConfig'].includes(name.slice(8)))return core(name.slice(8));
  return native;
 });
 const runtime=exports.Runtime;core('ProductProfile').setActiveProductProfile('task04_final');
 runtime.remoteConfiguration=new RemoteConfigurationStore(disk(),()=>10*3600000);await runtime.remoteConfiguration.open();runtime.hybridAssignment=new PersistentHybridAssignment({read:async()=>JSON.stringify({ab_test_apps_hybridsearch:1}),write:async()=>{throw Error('existing group must stay unchanged');}});await runtime.hybridAssignment.open();runtime.context={filesDir:'host-boundary'};runtime.hybridPreference=false;
 assert.equal(runtime.hybridFeatureAvailable('fr'),false);await runtime.remoteConfiguration.refreshIfDue(async()=>'{"androidv1":{"hybridSearchEnabled":true}}');assert.equal(runtime.hybridFeatureAvailable('en'),true);assert.equal(runtime.hybridIsEligible('fr',false),false);assert.equal(runtime.hybridIsEligible('fr',true),true);
 const urls=[];runtime.api={origin:()=> 'http://127.0.0.1:52216'};runtime.http={request:async url=>{urls.push(url);return{status:200,body:JSON.stringify(url.includes('semantic-search')?{}:{query:{pages:[{title:'Paris',index:1}]}})};}};
 await runtime.hybridOptIn('fr','Paris');assert.equal(runtime.hybridMode(),'standard');assert.equal(urls.length,0);await runtime.hybridSubmit('fr','Paris');assert.equal(runtime.hybridMode(),'hybrid');assert.equal(urls.filter(url=>url.startsWith('http://127.0.0.1:52216/w/api.php?')).length,2);assert.equal(urls.filter(url=>url.startsWith('https://semantic-search.wmcloud.org/')).length,1);assert.equal(values.get('hybrid-search.json'),'{"hybridEnabled":true}');
 core('ProductProfile').setActiveProductProfile('first_version');assert.equal(runtime.hybridFeatureAvailable('fr'),false);
});
