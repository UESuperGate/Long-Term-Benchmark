"use strict";
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const out={};new Function('exports',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/core/ReaderMedia.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out);
const native=JSON.parse(fs.readFileSync(path.resolve(__dirname,'../../../audits/wordpress_parallel_20261216/cookie-reader-extended-native-v6/native-reference.json'),'utf8'));
const differences=native.privateImageVectors.flatMap(row=>{const actual=out.readerPrivateImage(row.url,row.privateSite,row.blogHttps,row.tokenPresent);return ['eligible','requestedUrl','attachBearer'].every(key=>actual[key]===row[key])?[]:[{row,actual}];});
assert.equal(differences.length,0,JSON.stringify(differences));console.log(JSON.stringify({passed:true,actualAndroidVectors:native.privateImageVectors.length}));
