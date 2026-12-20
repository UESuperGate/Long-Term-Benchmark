import fs from 'node:fs';
import {pathToFileURL} from 'node:url';
const [modulePath,casesPath,nativePath,reportPath]=process.argv.slice(2);
const api=await import(pathToFileURL(modulePath));
const cases=JSON.parse(fs.readFileSync(casesPath,'utf8'));
const native=JSON.parse(fs.readFileSync(nativePath,'utf8'));
if(native.completed!==true)throw new Error('Actual Android output is incomplete');
const vectors=[],stages=[],differences=[];
for(const [name,origin,headers,urls] of cases){
 const handle=api.wordPressCookieCreate();
 try{
  for(const header of headers)api.wordPressCookieReceive(handle,origin,header);
  stages.push({case:name,stored:JSON.parse(api.wordPressCookieInspect(handle))});
  for(const url of urls)vectors.push({case:name,url,cookie:api.wordPressCookieHeader(handle,url)});
  api.wordPressCookieClear(handle);
  if(JSON.parse(api.wordPressCookieInspect(handle)).length)throw new Error('Cookie clear did not empty the original store');
 }finally{api.wordPressCookieDestroy(handle);}
}
for(const [kind,expected,actual] of [['headers',native.cookieVectors,vectors],['store',native.cookieStages,stages]]){
 if(expected.length!==actual.length)differences.push({kind,expectedCount:expected.length,actualCount:actual.length});
 for(let index=0;index<Math.max(expected.length,actual.length);index++){
  if(JSON.stringify(expected[index])!==JSON.stringify(actual[index]))differences.push({kind,index,expected:expected[index],actual:actual[index]});
 }
}
const passed=!differences.length;
fs.writeFileSync(reportPath,JSON.stringify({passed,actualAndroidReference:true,queries:vectors.length,storeStages:stages.length,differences,productIntegrated:false,fullCookieParityPassed:false},null,2)+'\n');
console.log(JSON.stringify({passed,queries:vectors.length,storeStages:stages.length,differences:differences.length}));
if(!passed)process.exitCode=1;
