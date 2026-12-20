'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'core',name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,value=>core(value.replace('./','')));cache.set(name,exports);return exports;}
const runtime=fs.readFileSync(path.join(root,'app/Runtime.ets'),'utf8');
function method(name){const match=new RegExp('  (?:private )?static (?:async )?'+name+'\\(').exec(runtime);assert.ok(match);const start=match.index;let end=runtime.indexOf('{',start)+1,depth=1;for(;depth;end++){if(runtime[end]==='{')depth++;if(runtime[end]==='}')depth--;}return runtime.slice(start,end);}
async function harness(){
 const exports={},updates=[],resolvers=new Map();
 const {SaveArticleSheetController,MediaWikiRedirectResolver}=core('SaveArticleSheet');
 const body='export class Runtime {static saveSheet=null;static saveSheetPreparation=null;static preparingDownloads=0;static library;static api;static changes=0;static foreground=true;static operations=0;static drained=[];static updateTransfer(){}static changed(){this.changes++;}static async updateSaveSheetOffline(page){updates.push(page.title);}'+method('beginOperation')+method('endOperation')+method('drain')+method('beginDownloadPreparation')+method('finishDownloadPreparation')+method('openSaveArticleSheet')+method('closeSaveArticleSheet')+method('saveArticleSheetState')+'}';
 new Function('exports','SaveArticleSheetController','MediaWikiRedirectResolver','updates',ts.transpileModule(body,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,SaveArticleSheetController,MediaWikiRedirectResolver,updates);
 const Runtime=exports.Runtime;Runtime.library=new (core('Library').Library)({async read(){return '';},async write(){}});await Runtime.library.open();
 Runtime.api={pageInfo:page=>new Promise((resolve,reject)=>resolvers.set(page.title,{resolve,reject}))};
 return{Runtime,resolvers,updates};
}
test('actual Runtime replacement prevents the previous metadata request from saving or reconciling',async()=>{
 const {Runtime,resolvers,updates}=await harness();
 const old=Runtime.openSaveArticleSheet({language:'en',title:'Old alias'});
 assert.equal(Runtime.saveArticleSheetState().article.title,'Old alias');
 const current=Runtime.openSaveArticleSheet({language:'en',title:'New alias'});
 resolvers.get('Old alias').resolve({language:'en',title:'Old canonical'});await old;
 assert.equal(Runtime.library.snapshot().saved.length,0);assert.deepEqual(updates,[]);
 assert.equal(Runtime.saveArticleSheetState().article.title,'New alias');
 resolvers.get('New alias').resolve({language:'en',title:'New canonical'});await current;
 assert.deepEqual(Runtime.library.snapshot().saved.map(row=>row.page.title),['New canonical']);
 assert.deepEqual(updates,['New canonical']);assert.equal(Runtime.changes,1);
});
test('actual Runtime close cancels late initialization without writing a membership or download intention',async()=>{
 const {Runtime,resolvers,updates}=await harness();const opening=Runtime.openSaveArticleSheet({language:'en',title:'Terra'});
 assert.equal(Runtime.preparingDownloads,1);
 Runtime.closeSaveArticleSheet();resolvers.get('Terra').resolve({language:'en',title:'Earth'});await opening;
 assert.equal(Runtime.preparingDownloads,0);
 assert.equal(Runtime.saveArticleSheetState(),null);assert.equal(Runtime.library.snapshot().saved.length,0);assert.deepEqual(updates,[]);
});
test('non-IO initialization failure leaves real Runtime initial sheet state present and does not save',async()=>{
 const {Runtime,resolvers,updates}=await harness();const opening=Runtime.openSaveArticleSheet({language:'en',title:'Terra'});
 resolvers.get('Terra').reject(new Error('HTTP 503'));await assert.rejects(opening,/503/);
 assert.equal(Runtime.saveArticleSheetState().article.title,'Terra');assert.equal(Runtime.library.snapshot().saved.length,0);
 assert.deepEqual(updates,[]);assert.equal(Runtime.changes,1);
});
test('actual writer handoff drain waits for asynchronous sheet initialization after presenter return',async()=>{
 const {Runtime,resolvers}=await harness();const opening=Runtime.openSaveArticleSheet({language:'en',title:'Terra'});
 let drained=false;const handoff=Runtime.drain().then(()=>{drained=true;});await Promise.resolve();
 assert.equal(drained,false);assert.equal(Runtime.operations,1);
 resolvers.get('Terra').resolve({language:'en',title:'Earth'});await opening;await handoff;
 assert.equal(drained,true);assert.equal(Runtime.operations,0);
});
