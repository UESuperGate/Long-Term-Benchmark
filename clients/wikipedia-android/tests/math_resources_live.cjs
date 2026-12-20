'use strict';
// Real Wikimedia resources through the production dependency parser. No UI claim.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core/MathResources.ts'),exportsObject={};
new Function('exports',ts.transpileModule(fs.readFileSync(source,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsObject);
async function main(){
 const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});const report={passed:false,agentResult:false,nativeUi:false,resources:[]};
 async function download(url,name){const response=await fetch(url,{headers:{'User-Agent':'LongTermBenchmarkMigration/1.0 (offline resource calibration)'},signal:AbortSignal.timeout(60000)});assert.equal(response.status,200,url);const data=Buffer.from(await response.arrayBuffer());const mime=response.headers.get('content-type');assert(mime.includes('javascript'));fs.writeFileSync(path.join(out,name),data);report.resources.push({url,file:name,mime,bytes:data.length,sha256:crypto.createHash('sha256').update(data).digest('hex')});return data.toString();}
 try{
  const url='https://meta.wikimedia.org/api/rest_v1/data/javascript/mobile/mathjax',script=await download(url,'mathjax.js'),resources=exportsObject.mathScriptResources(script,url);assert(resources.length>20);assert(resources.some(url=>url.endsWith('/calligraphic.js')));
  for(const resource of resources)await download(resource,resource.split('/').pop());
  report.fontScripts=resources.length;report.bytes=report.resources.reduce((sum,item)=>sum+item.bytes,0);report.parserSha256=crypto.createHash('sha256').update(fs.readFileSync(source)).digest('hex');report.passed=true;
 }catch(error){report.error=String(error);throw error;}finally{fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));fs.copyFileSync(source,path.join(out,'MathResources.ts'));fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));}
 console.log(JSON.stringify({passed:report.passed,fontScripts:report.fontScripts,bytes:report.bytes}));
}
main().catch(error=>{console.error(error);process.exitCode=1;});
