'use strict';
// Exercise the actual UI offer/take bodies with only the timer boundary controlled.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/pages/Index.ets'),'utf8');
function method(name){
 const start=source.indexOf('  private '+name+'(');assert.ok(start>=0);
 const opening=source.indexOf('{',start);let depth=1,end=opening+1;
 for(;depth&&end<source.length;end++){if(source[end]==='{')depth++;else if(source[end]==='}')depth--;}
 assert.equal(depth,0);return source.slice(start,end).replace('private ','');
}
function harness(){
 let now=1000,next=0;const pending=new Map(),exports={};
 const text='export class Window {deletedSavedMemberships:any[]=[];deletedListMemberships:any[]=[];savedUndoTimer=-1;listUndoTimer=-1;savedUndoDeadline=0;listUndoDeadline=0;'+method('offerSavedRemovalUndo')+method('takeSavedRemovalUndo')+'}';
 new Function('exports','Date','setTimeout','clearTimeout',ts.transpileModule(text,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,{now:()=>now},(fn,ms)=>{const id=++next;pending.set(id,{fn,at:now+ms});return id;},id=>pending.delete(id));
 return{window:new exports.Window(),pending,advance(ms,deliver=true){now+=ms;if(deliver)for(const [id,row] of pending)if(row.at<=now){pending.delete(id);row.fn();}}};
}
test('a real five-second offer can be consumed once before expiry',()=>{
 const {window,pending,advance}=harness();window.offerSavedRemovalUndo([{listId:0}]);advance(4999);
 assert.deepEqual(window.takeSavedRemovalUndo(),[{listId:0}]);assert.deepEqual(window.takeSavedRemovalUndo(),[]);assert.equal(pending.size,0);
});
test('expiry removes the visible offer without modifying the deleted memberships',()=>{
 const {window,advance}=harness();const entries=[{listId:1}];window.offerSavedRemovalUndo(entries,true);advance(5000);
 assert.deepEqual(window.deletedListMemberships,[]);assert.deepEqual(window.takeSavedRemovalUndo(true),[]);assert.deepEqual(entries,[{listId:1}]);
});
test('a suspended event loop cannot consume an already expired offer',()=>{
 const {window,advance,pending}=harness();window.offerSavedRemovalUndo([{listId:0}]);advance(6000,false);
 assert.deepEqual(window.takeSavedRemovalUndo(),[]);assert.equal(pending.size,0);
});
test('a new scoped offer replaces the previous activity offer and clears its timer',()=>{
 const {window,advance,pending}=harness();window.offerSavedRemovalUndo([{listId:0}]);advance(1000);
 window.offerSavedRemovalUndo([{listId:2}],true);assert.deepEqual(window.deletedSavedMemberships,[]);assert.equal(pending.size,1);
 advance(4000);assert.deepEqual(window.deletedListMemberships,[{listId:2}]);advance(1000);assert.deepEqual(window.deletedListMemberships,[]);
});
