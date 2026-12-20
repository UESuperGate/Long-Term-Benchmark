'use strict';
const {rcpBoundary,utilBoundary}=require('./rcp_test_boundary.cjs');
// Real private WordPress server; actual native adapter code runs with Node only at its OS HTTP boundary.
const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),assert=require('node:assert/strict');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../../..'),source=path.join(root,'clients/wordpress-android/harmony/entry/src/main/ets');
const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});
const application=fs.readFileSync(path.join(root,'_sources/integration-services/private/wordpress-app-password.txt'),'utf8').trim();
const authorization='Basic '+Buffer.from('MigrationAdmin:'+application).toString('base64');
const base='http://127.0.0.1:18767/blog/index.php?rest_route=';
const report={passed:false,agentResult:false,nativeClientPassed:false,evidenceLevel:'actual-adapter-host-runtime-with-real-private-vendor-server',steps:[],fixtureRemoved:false};
const cache=new Map(),wire=[];
function exchange(url,options){return new Promise((resolve,reject)=>{
 const body=options.extraData;
 const req=http.request(url,{method:options.method,headers:{...options.header,...(body!==undefined?{'Content-Length':Buffer.byteLength(body)}:{})}},res=>{
  const chunks=[];res.on('data',x=>chunks.push(x));res.on('end',()=>resolve({responseCode:res.statusCode,header:res.headers,result:Buffer.concat(chunks).toString('utf8')}));
 });
 req.on('error',reject);req.setTimeout(30000,()=>req.destroy(new Error('Private server timeout')));
 if(body!==undefined)req.write(body);req.end();
});}
const native={RequestMethod:Object.fromEntries(['GET','HEAD','POST','PUT','DELETE'].map(x=>[x,x])),HttpDataType:{STRING:0},createHttp:()=>({request:async(url,options)=>{
 wire.push({method:options.method,override:options.header['X-HTTP-Method-Override']||null});return exchange(url,options);
},destroy(){}})};
function load(file){
 if(cache.has(file))return cache.get(file);const exports={};cache.set(file,exports);
 const code=ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
 new Function('exports','require',code)(exports,name=>{
  if(name==='@kit.RemoteCommunicationKit')return rcpBoundary(native);if(name==='@ohos.util')return utilBoundary;
  if(name==='@ohos.net.http')return {default:native};if(name==='@ohos.base')return {};
  const fileBase=path.resolve(path.dirname(file),name);return load(fs.existsSync(fileBase+'.ts')?fileBase+'.ts':fileBase+'.ets');
 });return exports;
}
function routeUrl(route){const at=route.indexOf('?');return base+encodeURIComponent(at<0?route:route.substring(0,at))+(at<0?'':'&'+route.substring(at+1));}
async function independent(method,route,body){return exchange(routeUrl(route),{method,header:{Authorization:authorization,'Content-Type':'application/json'},extraData:body===undefined?undefined:JSON.stringify(body)});}
(async()=>{
 let id;
 try{
  const created=await independent('POST','/wp/v2/posts',{title:'Native HTTP PATCH fixture '+Date.now(),status:'draft',content:'Original untouched content.'});
  assert.equal(created.responseCode,201);id=JSON.parse(created.result).id;report.fixturePostId=id;
  const adapter=new (load(path.join(source,'platform/WordPressHttp.ets')).WordPressHttp)();
  const updated=await adapter.exchange(base+encodeURIComponent('/wp/v2/posts/'+id),'PATCH',{Authorization:authorization,'Content-Type':'application/json'},JSON.stringify({title:'Actual adapter PATCH update'}));
  assert.equal(updated.status,200);assert.equal(JSON.parse(updated.body).id,id);
  const read=await independent('GET','/wp/v2/posts/'+id+'?context=edit');
  assert.equal(read.responseCode,200);const actual=JSON.parse(read.result);
  assert.equal(actual.title.raw,'Actual adapter PATCH update');assert.equal(actual.content.raw,'Original untouched content.');assert.equal(actual.status,'draft');
  report.steps.push({name:'real-vendor-PATCH-method-override-and-independent-readback',passed:true,wire});
  report.passed=true;
 }catch(error){report.error=String(error.message||error).split(application).join('[redacted]').split(authorization).join('[redacted]');process.exitCode=1;}
 finally{
  if(id){try{
   const deleted=await exchange(base+encodeURIComponent('/wp/v2/posts/'+id)+'&force=true',{method:'DELETE',header:{Authorization:authorization}});
   assert.equal(deleted.responseCode,200);assert.equal(JSON.parse(deleted.result).deleted,true);
   const absent=await independent('GET','/wp/v2/posts/'+id);assert.equal(absent.responseCode,404);report.fixtureRemoved=true;
  }catch(error){report.cleanupError=String(error.message||error).split(application).join('[redacted]');report.passed=false;process.exitCode=1;}}
  fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2)+'\n');fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));
  console.log(JSON.stringify({passed:report.passed,fixtureRemoved:report.fixtureRemoved}));
 }
})();
