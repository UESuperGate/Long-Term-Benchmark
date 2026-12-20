'use strict';
// Actual lease implementation; host FileIO boundary errors reproduce observed OS contention.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function harness(code){
 const events=[],exports={};
 const file={fd:4,tryLock(){events.push('try');if(code)throw Object.assign(Error('FileIO failure'),{code});},unlock(){events.push('unlock');}};
 const native={OpenMode:{READ_WRITE:1,CREATE:2,APPEND:4,TRUNC:8},openSync(){events.push('open');return file;},closeSync(){events.push('close');},accessSync(){return false;},writeSync(){},fsyncSync(){}};
 const text=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/DownloadLease.ets'),'utf8');
 new Function('exports','require',ts.transpileModule(text,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>name==='@ohos.file.fs'?{default:native}:{});
 return {lease:new exports.DownloadLease('worker'),events};
}
for(const code of [13900010,13900034])test('native contention '+code+' closes the handle and defers without owning the queue',()=>{
 const {lease,events}=harness(code);assert.equal(lease.tryAcquire('/private'),false);lease.release();
 assert.deepEqual(events,['open','try','close']);
});
for(const code of [13900012,13900025,13900005])test('native failure '+code+' propagates while closing the unused handle',()=>{
 const {lease,events}=harness(code);assert.throws(()=>lease.tryAcquire('/private'),error=>error.code===code);lease.release();
 assert.deepEqual(events,['open','try','close']);
});
test('successful native acquisition owns one lease until its idempotent release',()=>{
 const {lease,events}=harness();assert.equal(lease.tryAcquire('/private'),true);
 assert.throws(()=>lease.tryAcquire('/private'),/already held/);lease.release();lease.release();
 assert.equal(events.filter(x=>x==='try').length,1);assert.equal(events.filter(x=>x==='unlock').length,1);
});
