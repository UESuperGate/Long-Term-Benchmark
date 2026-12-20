'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'core',name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
const {Library}=core('Library'),{pageKey}=core('WikiModel');
const page=(language,title)=>({language,title,pageId:1,revision:1,description:'',thumbnail:''});
async function setup(){let raw='';const notifications={remote:0},storage={fail:false,read:async()=>raw,async write(value){if(this.fail)throw Error('disk full');raw=value;}};const library=new Library(storage,()=>1000,()=>{},()=>notifications.remote++);await library.open();await library.createList('People');await library.createList('Places');const ada=page('en','Ada Lovelace'),en=page('en','Paris'),fr=page('fr','Paris');await library.save(ada,0);await library.save(ada,1);await library.save(en,0);await library.save(fr,2);return{library,storage,notifications,ada,en,fr};}
test('selected logical articles copy across lists without moving originals or merging language identities',async()=>{
 const {library:l}=await setup();const before=l.snapshot().saved;await l.createList('Travel');assert.equal(await l.addSavedArticlesToList(['en:Ada Lovelace','en:Ada Lovelace','en:Paris','fr:Paris'],3),3);
 assert.deepEqual(l.snapshot().saved.filter(row=>row.listId!==3),before);assert.deepEqual(l.snapshot().saved.filter(row=>row.listId===3).map(row=>pageKey(row.page)).sort(),['en:Ada Lovelace','en:Paris','fr:Paris']);
});
test('default collection remains selectable, including an already-present no-op with no remote sync demand',async()=>{
 const {library:l,notifications}=await setup();assert.equal(await l.addSavedArticlesToList(['fr:Paris'],0),1);assert(l.snapshot().saved.some(row=>row.listId===2&&pageKey(row.page)==='fr:Paris'));
 const before=l.snapshot();notifications.remote=0;assert.equal(await l.addSavedArticlesToList(['en:Paris'],0),0);assert.deepEqual(l.snapshot(),before);assert.equal(notifications.remote,0);
});
test('copy retains explicit remove-download intent instead of resuming excluded downloads',async()=>{
 const {library:l,ada}=await setup();await l.setDownloadRequested(ada,false);await l.addSavedArticlesToList(['en:Ada Lovelace'],2);assert(l.snapshot().saved.filter(row=>pageKey(row.page)==='en:Ada Lovelace').every(row=>row.downloadRequested===false));
});
test('invalid destination, original pre-deduplication capacity check and failed persistence leave memberships intact',async()=>{
 const {library:l,storage}=await setup();let before=l.snapshot();await assert.rejects(l.addSavedArticlesToList(['en:Paris'],999),/List not found/);assert.deepEqual(l.snapshot(),before);
 await assert.rejects(l.addSavedArticlesToList(['en:Paris'],0,2),/article limit/);assert.deepEqual(l.snapshot(),before);
 storage.fail=true;await assert.rejects(l.addSavedArticlesToList(['fr:Paris'],0),/disk full/);assert.deepEqual(l.snapshot(),before);
});
test('actual Index selection action exposes View for an existing default membership and ends selection',async()=>{
 const {library}=await setup();const source=fs.readFileSync(path.join(root,'pages/Index.ets'),'utf8'),start=source.indexOf('  private async addSavedSelection('),end=source.indexOf('  private async openSaveArticleSheet(',start);assert(start>=0&&end>start);
 const exports={},runtime={library,reconcileOffline:async()=>{}},timers=[];
 new Function('exports','Runtime','setTimeout',ts.transpileModule('export class Probe {\n'+source.slice(start,end)+'\n}',{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,runtime,(callback,delay)=>{timers.push({callback,delay});return 1;});
 const ui=new exports.Probe();Object.assign(ui,{selectedPages:['en:Paris'],clearSavedCollectionNotice(){this.savedNoticeListId=-1;}});await ui.addSavedSelection(0);
 assert.equal(ui.notice,'Already in collection');assert.equal(ui.savedNoticeListId,0);assert.equal(ui.screen,'Saved');assert.deepEqual(ui.selectedPages,[]);assert.equal(timers[0].delay,5000);
});
test('actual Index capacity rejection dismisses the picker and selection without offering a false View success',async()=>{
 const source=fs.readFileSync(path.join(root,'pages/Index.ets'),'utf8'),start=source.indexOf('  private async addSavedSelection('),end=source.indexOf('  private async openSaveArticleSheet(',start),exports={};
 const runtime={library:{addSavedArticlesToList:async()=>{throw Error('This collection has reached its article limit');}},reconcileOffline:async()=>{throw Error('not reached');}};
 new Function('exports','Runtime','setTimeout',ts.transpileModule('export class Probe {\n'+source.slice(start,end)+'\n}',{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,runtime,()=>{throw Error('No success timer');});
 const ui=new exports.Probe();ui.selectedPages=['en:Paris'];await ui.addSavedSelection(0);assert.equal(ui.screen,'Saved');assert.deepEqual(ui.selectedPages,[]);assert.equal(ui.notice,'This collection has reached its article limit');assert.equal(ui.savedNoticeListId,undefined);
});
