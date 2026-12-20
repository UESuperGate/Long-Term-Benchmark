'use strict';
// Exercise the production platform transport boundary with a real captured bundle.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),test=require('node:test');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../harmony/entry/src/main/ets');
let response;
const mocks={
 '@ohos.net.http':{RequestMethod:{GET:'GET'},HttpDataType:{ARRAY_BUFFER:1},createHttp(){return {async request(){return response;},destroy(){}};}},
 '@ohos.util':{TextDecoder:class {decodeWithStream(bytes){return new TextDecoder().decode(bytes);}}},
 './NativeStorage':{SecureSessionStorage:class {}}
};
const cache={};
function load(file){
 file=path.resolve(file);if(cache[file])return cache[file];const result={};cache[file]=result;
 const code=ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
 new Function('exports','require',code)(result,name=>{
  if(mocks[name])return name.startsWith('@')?{default:mocks[name]}:mocks[name];
  const target=path.resolve(path.dirname(file),name);return load(target+(fs.existsSync(target+'.ts')?'.ts':'.ets'));
 });return result;
}
test('native binary JavaScript response reaches the real MathJax font parser',async()=>{
 const fixture=process.env.MATHJAX_FIXTURE;assert(fixture,'Set MATHJAX_FIXTURE to a captured real Wikimedia mobile bundle');
 const bytes=fs.readFileSync(fixture);response={responseCode:200,header:{'Content-Type':'application/javascript; charset=utf-8'},result:bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength)};
 const url='https://meta.wikimedia.org/api/rest_v1/data/javascript/mobile/mathjax';
 const {WikiHttp}=load(path.join(root,'platform/WikiHttp.ets'));const reply=await new WikiHttp().download(url);
 assert.equal(reply.text,bytes.toString('utf8'));
 const {mathScriptResources}=load(path.join(root,'core/MathResources.ts'));const fonts=mathScriptResources(reply.text,url);
 assert.equal(fonts.length,39);assert(fonts.some(value=>value.endsWith('/calligraphic.js')));
});
