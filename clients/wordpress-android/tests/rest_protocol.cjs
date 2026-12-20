'use strict';
// Read-only real WordPress REST checks using the production route resolver.
const fs=require('fs'),path=require('path'),assert=require('assert/strict'),crypto=require('crypto');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core/SiteRest.ts'),code=fs.readFileSync(source,'utf8'),exportsObject={};
new Function('exports',ts.transpileModule(code,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsObject);
const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});
const report={passed:false,agentResult:false,nativeUi:false,sourceSha256:crypto.createHash('sha256').update(code).digest('hex'),requests:[]};
(async()=>{try{
 for(const route of ['/wp/v2/types','/wp/v2/search?search=Migration&type=post&per_page=5','/wp/v2/media?per_page=1']){
  const url=exportsObject.siteRestUrl('http://127.0.0.1:18767/blog/',route),response=await fetch(url,{redirect:'error',signal:AbortSignal.timeout(30000)});assert.equal(response.status,200);
  const body=await response.text(),data=JSON.parse(body);if(route==='/wp/v2/types')assert.equal(data.post.rest_base,'posts');else assert(Array.isArray(data));
  report.requests.push({route,status:response.status,responseSha256:crypto.createHash('sha256').update(body).digest('hex')});
 }
 report.passed=true;
}catch(error){report.error=String(error);process.exitCode=1;}finally{fs.writeFileSync(path.join(out,'SiteRest.ts'),code);fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));}})();
