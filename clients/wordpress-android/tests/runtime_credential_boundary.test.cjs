'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function subject(enabled){
 const reads=[],requests=[];
 const code=fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/app/Runtime.ets'),'utf8');
 const exports={};new Function('exports','require',ts.transpileModule(code,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,name=>{
  if(name==='../core/ProductProfile')return {TEST_APPLICATION_PASSWORD_INPUT:enabled};
  if(name==='../platform/SecureCredentials')return {SecureCredentials:class{}};
  if(name==='../platform/WordPressHttp')return {WordPressHttp:class{async get(url){requests.push(url);return {status:200,body:'public-fixture-input'};}}};
  if(name==='../core/SiteRest')return {siteRoot:url=>url};
  return {};
 });
 const Runtime=exports.Runtime;Runtime.filesDir='/private';Runtime.selected={url:'https://selected.test'};
 Runtime.readPasswordFile=file=>{reads.push(file);return 'public-fixture-input';};
 return {Runtime,reads,requests};
}

test('default production Runtime never reads a private/global/HTTP test password',async()=>{
 const s=subject(false);assert.equal(await s.Runtime.applicationPassword(),'');assert.deepEqual(s.reads,[]);assert.deepEqual(s.requests,[]);
 const profile=fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/core/ProductProfile.ts'),'utf8');
 assert.match(profile,/TEST_APPLICATION_PASSWORD_INPUT:\s*boolean\s*=\s*false/);
});

test('explicit controlled assembly retains its private fixture input and fallback order',async()=>{
 const s=subject(true);assert.equal(await s.Runtime.applicationPassword(),'public-fixture-input');
 assert.deepEqual(s.reads,['/private/wordpress-application-password.txt']);assert.deepEqual(s.requests,[]);
 s.reads.length=0;s.Runtime.readPasswordFile=file=>{s.reads.push(file);return '';};
 assert.equal(await s.Runtime.applicationPassword(),'public-fixture-input');
 assert.deepEqual(s.reads,['/private/wordpress-application-password.txt','/data/local/tmp/wordpress-application-password.txt']);
 assert.deepEqual(s.requests,['https://selected.test/wp-content/uploads/ltb-application-password.txt']);
});
