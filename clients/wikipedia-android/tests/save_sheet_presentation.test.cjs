'use strict';
// Actual Index event body; Runtime and timers are the native boundaries.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/pages/Index.ets'),'utf8');
function method(name){let start=source.indexOf('  private '+name+'(');if(start<0)start=source.indexOf('  private async '+name+'(');assert.ok(start>=0);let end=source.indexOf('{',start)+1,depth=1;for(;depth;end++){if(source[end]==='{')depth++;else if(source[end]==='}')depth--;}return source.slice(start,end).replace('private ','');}
function harness(){
 const exports={},pending=new Map();let next=0,closed=0;
 const Runtime={saveArticleSheetState:()=>({article:{title:'Earth',isSaved:true},collections:[]}),closeSaveArticleSheet:()=>closed++,library:{lists:()=>[{id:0,title:'Saved'}]}};
 const text='export class Sheet {saveReturn="Search";screen="Save article sheet";saveTarget={};saveSheetPendingUnsave=[];notice="";savedNoticeTimer=-1;savedNoticeDeadline=0;savedNoticeListId=-1;'+method('clearSavedCollectionNotice')+method('applySaveSheetState')+'}';
 new Function('exports','Runtime','Date','setTimeout','clearTimeout',ts.transpileModule(text,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,Runtime,{now:()=>1000},(fn,delay)=>{pending.set(++next,{fn,delay});return next;},id=>pending.delete(id));
 return{sheet:new exports.Sheet(),pending,closed:()=>closed};
}
for(const kind of ['article_added_to_collection','article_removed_from_collection','article_removed_from_all','dismiss'])test(kind+' dismisses the real sheet back to its entry surface',()=>{
 const {sheet,pending,closed}=harness();sheet.applySaveSheetState({kind,listId:7});
 assert.equal(closed(),1);assert.equal(sheet.screen,'Search');assert.equal(sheet.saveTarget,null);
 if(kind==='article_added_to_collection'){
  assert.equal(sheet.notice,'Added to collection');assert.equal(sheet.savedNoticeListId,7);assert.equal(sheet.savedNoticeDeadline,6000);
  assert.equal([...pending.values()][0].delay,5000);[...pending.values()][0].fn();assert.equal(sheet.savedNoticeListId,-1);
 }else if(kind==='dismiss'){assert.equal(pending.size,0);assert.equal(sheet.notice,'');}
 else {assert.equal(pending.size,1);assert.equal(sheet.savedNoticeListId,-1);[...pending.values()][0].fn();assert.equal(sheet.notice,'');}
});
test('named unsave confirmation and collection-limit notice keep the sheet open',()=>{
 const {sheet,closed}=harness();const ids=[1,2];sheet.applySaveSheetState({kind:'show_unsave_confirmation',listIds:ids});
 assert.equal(closed(),0);assert.deepEqual(sheet.saveSheetPendingUnsave,ids);assert.notEqual(sheet.saveSheetPendingUnsave,ids);
 sheet.applySaveSheetState({kind:'collection_article_limit_reached',listId:1});assert.equal(closed(),0);assert.equal(sheet.screen,'Save article sheet');
});
test('total collection limit dismisses the sheet and shows a timed notice without View',()=>{
 const {sheet,pending,closed}=harness();sheet.applySaveSheetState({kind:'list_limit_reached'});
 assert.equal(closed(),1);assert.equal(sheet.screen,'Search');assert.equal(sheet.notice,'Reading list limit reached');assert.equal(sheet.savedNoticeListId,-1);
 [...pending.values()][0].fn();assert.equal(sheet.notice,'');
});
test('a reactive update without an event keeps the sheet open',()=>{
 const {sheet,closed}=harness();sheet.applySaveSheetState(undefined);assert.equal(closed(),0);assert.equal(sheet.screen,'Save article sheet');
});

for(const outcome of ['pending','failed'])test('actual sheet entry is visible before '+outcome+' metadata initialization',async()=>{
 const exports={};let reject,logged=0;
 const Runtime={openSaveArticleSheet:()=>new Promise((resolve,fail)=>{reject=fail;})};
 const text='export class Sheet {document={page:{language:"en",title:"Terra"}};saveTarget=null;screen="Article";applied=0;applySaveSheetState(){this.applied++;}'+method('openSaveArticleSheet')+'}';
 new Function('exports','Runtime','console',ts.transpileModule(text,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,Runtime,{error:()=>logged++});
 const sheet=new exports.Sheet();await sheet.openSaveArticleSheet();
 assert.equal(sheet.screen,'Save article sheet');assert.equal(sheet.applied,1);
 if(outcome==='failed'){reject(new Error('HTTP 503'));await Promise.resolve();assert.equal(logged,1);assert.equal(sheet.screen,'Save article sheet');}
});
