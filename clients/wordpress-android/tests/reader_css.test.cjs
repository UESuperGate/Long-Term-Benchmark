'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const out={};new Function('exports',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/core/ReaderCss.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out);
const {readerCssUpdate}=out;
test('source five-day deadline is strict and stylesheet suffix is the bare timestamp',()=>{
 assert.deepEqual(readerCssUpdate(1000,432001000,true),{url:'https://wordpress.com/calypso/reader-mobile.css?1000',timestamp:1000,changed:false});
 assert.deepEqual(readerCssUpdate(1000,432001001,true),{url:'https://wordpress.com/calypso/reader-mobile.css?432001001',timestamp:432001001,changed:true});
});
test('offline and backwards clock retain the source cache suffix',()=>{
 assert.equal(readerCssUpdate(1000,1000000000,false).timestamp,1000);
 assert.equal(readerCssUpdate(1000000000,1000,true).timestamp,1000000000);
});
