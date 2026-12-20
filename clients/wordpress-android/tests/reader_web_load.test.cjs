'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const out={};new Function('exports',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/core/ReaderWebLoad.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out);
const {ReaderWebLoad}=out;
test('ready document waits for constructor about:blank navigation before dispatch',()=>{
 const load=new ReaderWebLoad();assert.equal(load.update('<html>article</html>'),'');
 load.attach();assert.equal(load.documentDispatched(),false);
 assert.equal(load.pageEnd(),'<html>article</html>');assert.equal(load.documentDispatched(),true);
 assert.equal(load.pageEnd(),'');assert.equal(load.pageEnd(),'');
});
test('blank-first parser completion dispatches exact HTML and refreshes identical documents',()=>{
 const load=new ReaderWebLoad();load.attach();assert.equal(load.pageEnd(),'');
 assert.equal(load.documentDispatched(),false);
 assert.equal(load.update('<html>مرحبا &amp; body</html>'),'<html>مرحبا &amp; body</html>');
 assert.equal(load.pageEnd(),'');
 assert.equal(load.update('<html>مرحبا &amp; body</html>'),'<html>مرحبا &amp; body</html>');
});
test('cold cached render followed by fresh render coalesces only before initial page is ready',()=>{
 const load=new ReaderWebLoad();load.attach();load.update('cached');load.update('fresh');
 assert.equal(load.pageEnd(),'fresh');assert.equal(load.pageEnd(),'');
 assert.equal(load.update('updated'),'updated');
});
test('destroyed conditional comment Web reattachment reloads retained current document once',()=>{
 const load=new ReaderWebLoad();load.update('comments');load.attach();assert.equal(load.pageEnd(),'comments');
 load.attach();assert.equal(load.documentDispatched(),false);assert.equal(load.pageEnd(),'comments');assert.equal(load.pageEnd(),'');
});
