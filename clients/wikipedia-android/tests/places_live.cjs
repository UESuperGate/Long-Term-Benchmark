'use strict';
// Read-only public service checks through the production protocol implementation.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map(),calls=[];
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,n=>load(n.replace('./','')));return exports;}
async function main(){
 const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});const report={passed:false,agentResult:false,readOnly:true,calls};
 try{
  const api=new(load('MediaWiki').MediaWiki)({async request(url,method,body){assert.equal(method,'GET');const response=await fetch(url,{headers:{'User-Agent':'LongTermBenchmarkMigration/1.0 (read-only client calibration)'},signal:AbortSignal.timeout(45000)}),text=await response.text();calls.push({url,status:response.status,sha256:require('node:crypto').createHash('sha256').update(text).digest('hex')});return {status:response.status,body:text};}});
  const result=await api.search('Big Ben','en',null,[],[],true);report.search=result.pages;assert(result.pages.some(p=>p.title==='Big Ben'&&p.coordinates.length));
  const nearby=await api.nearby('en',51.5007,-.1245,1000);report.nearby=nearby;assert(nearby.length>10&&nearby.every(p=>p.coordinates.length));
  report.passed=true;
 }finally{fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));}
}
main().catch(e=>{console.error(e);process.exitCode=1;});
