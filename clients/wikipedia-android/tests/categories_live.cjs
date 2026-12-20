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
  const article={language:'en',title:'Ada Lovelace'},parents=await api.categories(article);assert(parents.pages.some(p=>p.title==='Category:British computer scientists'));assert(parents.pages.every(p=>p.namespace===14));
  const category=await api.pageInfo({language:'en',title:'Category:Computer scientists'});assert.equal(category.namespace,14);
  const pages=await api.categoryMembers(category,false,'',2);assert.equal(pages.pages.length,2);assert(pages.continuation);const more=await api.categoryMembers(category,false,pages.continuation,2);assert(more.pages.length);assert(more.pages.every(p=>!pages.pages.some(q=>q.title===p.title)));
  const sub=await api.categoryMembers(category,true,'',2);assert(sub.pages.length);assert(sub.pages.every(p=>p.namespace===14));
  report.passed=true;report.parents=parents.pages.map(p=>p.title);report.pages=pages.pages;report.more=more.pages;report.subcategories=sub.pages;
 }finally{fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));}
}
main().catch(e=>{console.error(e);process.exitCode=1;});
