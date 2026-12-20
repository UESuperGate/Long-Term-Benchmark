'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const exportsForTest={};new Function('exports',ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/core/StatsFormatting.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsForTest);
const {statsPopularHour,statsPopularDay,statsPopularPercent}=exportsForTest;
test('popular hour respects explicit system clock preference including midnight',()=>{
 assert.match(statsPopularHour(14,'en-US',false),/^2:00\sPM$/);
 assert.equal(statsPopularHour(14,'en-US',true),'14:00');
 assert.equal(statsPopularHour(0,'en-US',true),'00:00');
 assert.match(statsPopularHour(0,'en-US',false),/^12:00\sAM$/);
 assert.equal(statsPopularHour(25,'en-GB',true),'01:00');
});
test('weekday uses Monday-zero source mapping through the system locale',()=>{
 assert.equal(statsPopularDay(2,'en-US'),'Wednesday');
 assert.equal(statsPopularDay(2,'de-DE'),'Mittwoch');
 assert.equal(statsPopularDay(2,'fr-FR'),'Mercredi');
 assert.equal(statsPopularDay(2,'zh-CN'),'星期三');
 assert.equal(statsPopularDay(7,'en-US'),'');
});
test('percent rounds before locale formatting as the original use case does',()=>{
 assert.equal(statsPopularPercent(24.5,'en-US'),'25%');
 assert.equal(statsPopularPercent(13.25,'en-US'),'13%');
 assert.match(statsPopularPercent(24.5,'de-DE'),/^25\s%$/);
});
