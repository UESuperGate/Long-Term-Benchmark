'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const directory=path.join(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(directory,name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,value=>core(value.replace('./','')));cache.set(name,exports);return exports;}
const {Library}=core('Library'),page={language:'en',title:'Paris',pageId:1,revision:1,description:'',thumbnail:''};
function setup(){let raw='';const counts={ui:0,remote:0},disk={fail:false,async read(){return raw;},async write(value){if(this.fail)throw new Error('fixture storage failure');raw=value;}};
 return {counts,disk,library:new Library(disk,()=>Date.now(),()=>counts.ui++,()=>counts.remote++)};}

test('offline, download preference, settings and history remain durable UI changes with no remote-sync notification',async()=>{
 const {library:l,counts:c}=setup();await l.open();await l.save(page);c.ui=0;c.remote=0;
 await l.setOffline(page,true);await l.setDownloadRequested(page,false);await l.settings({...l.snapshot().settings,theme:'dark'});
 await l.recordVisit(page);await l.readingPosition(page,120);await l.addReadingTime(page,5);await l.clearHistory();
 assert.equal(c.ui,7);assert.equal(c.remote,0);assert.equal(l.snapshot().saved[0].offline,true);assert.equal(l.snapshot().saved[0].downloadRequested,false);assert.equal(l.snapshot().settings.theme,'dark');
 const before=c.ui;await l.save(page);assert.equal(c.remote,0);assert.equal(c.ui,before+1);
 await l.save({...page,title:'Closed sheet'},0,()=>false);assert.equal(c.remote,0);assert.equal(c.ui,before+1);
});

test('real create, rename, membership, bulk copy, delete and undo still notify remote sync after commit',async()=>{
 const {library:l,counts:c}=setup();await l.open();
 await l.createList('People');await l.renameList(1,'Persons','');await l.save(page);await l.save(page,1);await l.unsave(page,1);
 await l.bulkPages(0,['en:Paris'],1,false);const removed=await l.deleteSavedArticles(['en:Paris']);await l.restoreSavedArticles(removed);await l.deleteList(1);
 assert.equal(c.remote,9);assert.equal(c.ui,9);assert.equal(l.snapshot().lists.length,1);assert.equal(l.snapshot().saved.length,1);
});

test('sync acknowledgements and account configuration are local updates, not new user mutations',async()=>{
 const {library:l,counts:c}=setup();await l.open();await l.save(page);c.remote=0;c.ui=0;
 await l.enableReadingSync('PermanentFixture','en');await l.syncMutation('PermanentFixture',s=>{s.saved[0].remoteId=7;s.lists[0].remoteId=1;});
 await l.disableReadingSync();await l.resetReadingSync();assert.equal(c.remote,0);assert.equal(c.ui,4);
});

test('a failed write cannot notify either observer; the serialized writer remains usable',async()=>{
 const {library:l,counts:c,disk}=setup();await l.open();disk.fail=true;await assert.rejects(l.createList('Fail'),/fixture storage failure/);assert.deepEqual(c,{ui:0,remote:0});
 disk.fail=false;await l.createList('Works');assert.deepEqual(c,{ui:1,remote:1});
});
