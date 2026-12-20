'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const out={};
const native={TextEncoder:class{encodeInto(value){return new TextEncoder().encode(value);}},Base64Helper:class{encodeToStringSync(value){return Buffer.from(value).toString('base64');}}};
new Function('exports','require',ts.transpileModule(fs.readFileSync(path.resolve(__dirname,'../harmony/entry/src/main/ets/platform/ReaderWebDocument.ets'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out,name=>{assert.equal(name,'@ohos.util');return{default:native};});
test('original HTML survives data transport with hash CSS, literal percent escapes, Unicode and iframe URLs',()=>{
 const html='<!DOCTYPE html><html dir="rtl"><meta charset="UTF-8"><style>p{color:#0675c4}</style><body>100% %23 &amp; مرحبا 😀<img src="http://127.0.0.1/image.png?a=%23#fragment"><iframe src="http://127.0.0.1/embed"></iframe></body></html>';
 const encoded=out.readerWebDocument(html);assert(!encoded.includes('#'));
 assert.equal(Buffer.from(encoded,'base64').toString('utf8'),html);
 assert.deepEqual(Buffer.from(encoded,'base64'),Buffer.from(html,'utf8'));
});
