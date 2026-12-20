'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
const {Library}=core('Library'),{SavedCollectionsController}=core('SavedCollections'),{SaveArticleSheetController,MediaWikiRedirectResolver}=core('SaveArticleSheet');
async function environment(){let raw='';const storage={read:async()=>raw,write:async value=>raw=value},library=new Library(storage);await library.open();return{library,storage};}
const page=(title,displayTitle)=>({language:'en',title,displayTitle,pageId:1,revision:1,description:'Unrelated description',thumbnail:''});

test('the real metadata redirect request preserves the original variant title contract without changing API identity',async()=>{
 const {library}=await environment();let requested;
 const api=new (core('MediaWiki').MediaWiki)({request:async url=>{requested=new URL(url);return{status:200,body:JSON.stringify({query:{pages:[{pageid:133,ns:0,title:'Cafe',varianttitles:{en:'Caf\u00e9'}}]}})};}});
 const sheet=new SaveArticleSheetController(library,page('Cafe','Cafe'),new MediaWikiRedirectResolver(api));await sheet.open();
 assert.equal(requested.searchParams.get('inprop'),'varianttitles|displaytitle');assert.equal(sheet.currentArticle().title,'Cafe');assert.equal(sheet.currentArticle().displayTitle,'Caf\u00e9');assert.equal(core('WikiModel').pageKey(library.snapshot().saved[0].page),'en:Cafe');
});

test('the sheet shows the display text while article identity and persisted memberships retain API titles',async()=>{
 const {library,storage}=await environment(),article=page('Z_api','<i>\u00c1lpha</i> &amp; tea');
 const sheet=new SaveArticleSheetController(library,article);await sheet.open();assert.equal(sheet.uiState().article.title,'\u00c1lpha & tea');
 assert.equal(sheet.currentArticle().title,'Z_api');const cold=new Library(storage);await cold.open();assert.equal(cold.snapshot().saved[0].page.title,'Z_api');assert.equal(cold.snapshot().saved[0].page.displayTitle,article.displayTitle);
});

test('Saved filters and name sorts use display titles, keep language/API composite deduplication and leave membership storage untouched',async()=>{
 const {library}=await environment();await library.createList('A collection','Alpha is not its title');
 await library.save(page('Z_api','<i>\u00c1lpha</i>'),0);await library.save(page('Z_api','<i>\u00c1lpha</i>'),1);await library.save(page('A_api','Zulu'),0);
 const before=library.snapshot(),controller=new SavedCollectionsController(library,()=>1000);
 assert.deepEqual(controller.state().pages.map(row=>row.page.title),['Z_api','A_api']);await controller.sort(1);assert.deepEqual(controller.state().pages.map(row=>row.page.title),['A_api','Z_api']);
 const searched=new SavedCollectionsController(library,()=>1000);searched.search('alpha');assert.equal(searched.state().pages.length,0);
 const due=new SavedCollectionsController(library,()=>2000);due.search('');due.state();let now=2000;const query=new SavedCollectionsController(library,()=>now);query.state();query.search('alpha');now+=150;assert.deepEqual(query.visiblePageKeys(),['en:Z api']);
 query.search('Z_api');now+=150;assert.deepEqual(query.visiblePageKeys(),[]);query.selectTab('COLLECTIONS');query.search('alpha');now+=150;assert.deepEqual(query.state().collections,[]);
 assert.deepEqual(library.snapshot().saved,before.saved);assert.deepEqual(library.snapshot().lists,before.lists);
});

test('legacy per-list name sort and global Saved search use display labels without narrowing global scope or changing persisted identities',async()=>{
 const {library}=await environment();await library.createList('Alpha notes','');await library.createList('Other collection','Alpha in description is irrelevant');
 await library.save(page('Z_api','<i>\u00c1lpha</i>'),0);await library.save(page('Z_api','<i>\u00c1lpha</i>'),1);await library.save(page('A_api','Zulu'),0);await library.save({...page('Separate_api','\u00c1lpha'),language:'fr'},2);
 const before=library.snapshot();assert.deepEqual(library.sortedSaved(0,0).map(row=>row.page.title),['Z_api','A_api']);assert.deepEqual(library.sortedSaved(0,1).map(row=>row.page.title),['A_api','Z_api']);
 const result=library.searchReadingLists('  ALPHA  ');assert.deepEqual(result.lists.map(row=>row.title),['Alpha notes']);assert.deepEqual(result.pages.map(core('WikiModel').pageKey),['en:Z api','fr:Separate api']);
 assert.deepEqual(library.searchReadingLists('Z_api').pages,[]);assert.deepEqual(library.snapshot(),before);
});
