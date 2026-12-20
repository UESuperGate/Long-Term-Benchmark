'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
(async()=>{
 const input=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));const api=new (core('MediaWiki').MediaWiki)({request:async()=>({status:200,body:JSON.stringify(input)})});const batch=await api.search('Cafe','en');assert.equal(batch.pages[0].title,'Cafe');assert.equal(batch.pages[0].displayTitle,'Caf\u00e9');assert.equal(core('WikiModel').pageKey(batch.pages[0]),'en:Cafe');
 console.log(JSON.stringify({passed:true,actualCoreParser:true,apiTitle:'Cafe',displayTitle:batch.pages[0].displayTitle,compositeKey:'en:Cafe',nativeClientPassed:false}));
})().catch(error=>{console.error(error.stack);process.exitCode=1;});
