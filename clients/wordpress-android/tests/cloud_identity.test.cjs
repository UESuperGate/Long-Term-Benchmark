'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const exportsSource={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/core/CloudIdentity.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsSource,()=>({}));
const {decodeCloudIdentity,decodeCloudSites,statsDateForSite}=exportsSource;

test('cloud UI identity/site data comes from authenticated source-shaped API fields',()=>{
 assert.deepEqual(decodeCloudIdentity({status:200,body:'{"ID":7101,"username":"owner","display_name":"Account Name","email":"owner@example.test"}'}),{id:'7101',username:'owner',displayName:'Account Name',email:'owner@example.test'});
 assert.deepEqual(decodeCloudSites({status:200,body:'{"sites":[{"ID":701,"name":"Site title","URL":"https://site.test/","options":{"gmt_offset":"5.75"}}]}'}),[{id:'701',name:'Site title',url:'https://site.test/',gmtOffset:'5.75'}]);
 assert.deepEqual(decodeCloudSites({status:200,body:'{"sites":[]}'}),[]);
 assert.throws(()=>decodeCloudSites({status:403,body:'{}'}),/load your sites/);
 assert.throws(()=>decodeCloudIdentity({status:200,body:'{"ID":0,"username":"owner"}'}),/identifier/);
});

test('statistics dates preserve original fixed gmt_offset normalization around midnight',()=>{
 const late=Date.parse('2026-12-15T23:45:00Z');
 assert.equal(statsDateForSite(late,'0'),'2026-12-15');
 assert.equal(statsDateForSite(late,'0.5'),'2026-12-16');
 assert.equal(statsDateForSite(Date.parse('2026-12-16T03:30:00Z'),'-3.75'),'2026-12-15');
 assert.equal(statsDateForSite(late,'0.25'),'2026-12-16');
 assert.equal(statsDateForSite(late,'0.50'),'2026-12-15'); // Original switch recognizes only literal .5/.75/.25.
 assert.equal(statsDateForSite(late,'unknown'),'2026-12-15');
});
