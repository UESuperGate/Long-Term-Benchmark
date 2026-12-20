'use strict';
const fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.resolve(__dirname,'../../..'),file=path.join(root,'clients/wordpress-android/harmony/entry/src/main/ets/core/vendor/WordPressHtmlText.js');
const exportsForTest={};new Function('exports',ts.transpileModule(fs.readFileSync(file,'utf8'),{fileName:'WordPressHtmlText.js',compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsForTest);
const cases=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
fs.writeFileSync(process.argv[3],JSON.stringify(cases.map(value=>exportsForTest.wordPressTitleText(value)),null,2)+'\n');
