'use strict';
// These are client-domain/protocol tests, not benchmark scores or agent_result.
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const fs = require('node:fs');
const vm = require('node:vm');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const cache = new Map();
function load(name) {
  if (cache.has(name)) return cache.get(name);
  const exports = {};
  const result = ts.transpileModule(fs.readFileSync(path.join(source, name + '.ts'), 'utf8'), { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020, strict: true } });
  new Function('exports', 'require', result.outputText)(exports, dependency => load(dependency.replace('./', '')));
  cache.set(name, exports); return exports;
}
const { Library } = load('Library');
test('download desire persists across memberships and restart; pinned bulk undo reconstructs current defaults',async()=>{
 let raw='',now=100;const storage={async read(){return raw;},async write(value){raw=value;}};
 const library=new Library(storage,()=>now);await library.open();await library.createList('Other');
 const page={language:'en',title:'Earth',pageId:1,revision:7,thumbnail:'',description:''};
 await library.save(page);assert.equal(library.snapshot().saved[0].downloadRequested,true);
 await library.setDownloadRequested(page,false);await library.save(page,1);await library.setOffline(page,true);
 assert.ok(library.snapshot().saved.every(row=>row.downloadRequested===false && row.offline));
 const removed=await library.deleteSavedArticles(['en:Earth']);now=900;await library.restoreSavedArticles(removed);
 assert.ok(library.snapshot().saved.every(row=>row.downloadRequested===true && !row.offline && row.added===900 && row.modified===900 && row.page.revision===0));
 const reopened=new Library(storage);await reopened.open();assert.ok(reopened.snapshot().saved.every(row=>row.downloadRequested===true));
 await reopened.setDownloadRequested(page,false);
 const removedAgain=await reopened.deleteSavedArticles(['en:Earth']);await reopened.settings({...reopened.snapshot().settings,downloadSaved:false});await reopened.restoreSavedArticles(removedAgain);
 assert.ok(reopened.snapshot().saved.every(row=>row.downloadRequested===false));
 const {retainedDownloadKeys}=load('SavedDownloads');assert.deepEqual(retainedDownloadKeys(reopened.snapshot().saved),[]);
 await reopened.setDownloadRequested(page,true);assert.ok(reopened.snapshot().saved.every(row=>row.downloadRequested===true));
 assert.deepEqual(retainedDownloadKeys(reopened.snapshot().saved),['en:Earth']);
});
test('task04 role candidates bind exact Android refs and keep base Saved chrome legacy',()=>{
  const {productProfileSnapshot,capabilityEnabled,parseProductProfileId,entryIdReachable}=load('ProductProfile');
  assert.equal(parseProductProfileId('task04-base'),'task04_base');
  assert.equal(productProfileSnapshot('task04_base').androidLockCommit,'8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c');
  assert.equal(productProfileSnapshot('task04_final').androidLockCommit,'12d1dd2bffea3db7ead5a69b2025bcbf287fe64d');
  assert.equal(capabilityEnabled('save_article_sheet','task04_base'),false);
  assert.equal(capabilityEnabled('save_article_sheet','task04_final'),true);
  assert.equal(entryIdReachable('save-article-sheet','task04_base'),false);
  assert.equal(entryIdReachable('save-article-sheet','task04_final'),true);
  assert.equal(entryIdReachable('saved-all-articles','task04_base'),false);
  assert.equal(entryIdReachable('saved-collections','first_version'),false);
  assert.equal(entryIdReachable('saved-all-articles','task04_final'),true);
  assert.equal(capabilityEnabled('hybrid_search','task04_base'),true);
});
test('Saved collections debounce scopes title search, deduplicates and persists independent sorting', async () => {
  const {SavedCollectionsController} = load('SavedCollections');
  let time=0,raw='';
  const library=new Library({async read(){return raw;},async write(value){raw=value;}},()=>++time);
  await library.open(); await library.createList('Café','Earth');
  const id=library.snapshot().lists.find(row=>row.id!==0).id;
  const earth={language:'en',title:'Earth',pageId:1,revision:1,description:'Planet'};
  const moon={...earth,title:'Moon',pageId:2};
  await library.save(earth,0);await library.save(earth,id);await library.save(moon,0);
  const controller=new SavedCollectionsController(library,()=>time);
  assert.deepEqual(controller.visiblePageKeys(),['en:Earth','en:Moon']);
  controller.selectFilter('NOT_IN_COLLECTION');
  assert.deepEqual(controller.state().pages.map(row=>row.page.title),['Moon']);
  controller.selectFilter('ALL_ARTICLES');
  controller.search('Earth'); time+=149;
  assert.equal(controller.state().pages.length,2);
  time++;
  assert.deepEqual(controller.state().pages.map(row=>row.page.title),['Earth']);
  controller.selectTab('COLLECTIONS');
  assert.equal(controller.state().collections.length,0); // description/member names do not match.
  controller.search('cafe');time+=150;
  assert.deepEqual(controller.state().collections.map(row=>row.title),['Café']);
  await controller.sort(1);
  controller.search('');controller.selectTab('ALL_ARTICLES');await controller.sort(2);
  assert.equal(library.snapshot().readingListSort,1);assert.equal(library.snapshot().readingPageSort,2);
  const reopened=new Library({async read(){return raw;},async write(value){raw=value;}});await reopened.open();
  assert.equal(reopened.snapshot().readingListSort,1);assert.equal(reopened.snapshot().readingPageSort,2);
  const removed=await library.deleteSavedArticles(['en:Earth']);
  assert.equal(removed.length,2);
  assert.deepEqual(controller.state().pages.map(row=>row.page.title),['Moon']);
  await library.restoreSavedArticles(removed);await library.restoreSavedArticles(removed);
  assert.deepEqual(library.snapshot().saved.filter(row=>row.page.title==='Earth').map(row=>row.listId).sort(),[0,id]);
  const afterUndo=new Library({async read(){return raw;},async write(value){raw=value;}});await afterUndo.open();
  assert.deepEqual(afterUndo.snapshot().saved.filter(row=>row.page.title==='Earth').map(row=>row.listId).sort(),[0,id]);
  assert.equal(afterUndo.snapshot().saved.filter(row=>row.page.title==='Moon').length,1);
  await library.unsave(earth,0);await library.unsave(earth,id);await library.unsave(moon,0);
  assert.equal(controller.state().pages.length,0);
  assert.deepEqual(controller.visiblePageKeys(),[]);
});

test('Saved first subscription stays empty before nonempty debounce while a warm subscription retains rows', async () => {
  const {SavedCollectionsController}=load('SavedCollections');let now=1000;
  const library=new Library({async read(){return '';},async write(){}},()=>now);
  await library.open();await library.save({language:'en',title:'Earth',pageId:1,revision:1,description:''},0);
  const cold=new SavedCollectionsController(library,()=>now);
  cold.search('Earth');now+=149;
  assert.deepEqual(cold.state().pages,[]);
  now++;assert.deepEqual(cold.visiblePageKeys(),['en:Earth']);
  cold.search('Missing');now+=149;
  assert.deepEqual(cold.visiblePageKeys(),['en:Earth']);
  now++;assert.deepEqual(cold.visiblePageKeys(),[]);
  cold.search('');assert.deepEqual(cold.visiblePageKeys(),['en:Earth']);
  const warm=new SavedCollectionsController(library,()=>now);
  assert.deepEqual(warm.visiblePageKeys(),['en:Earth']);
  warm.search('Missing');assert.deepEqual(warm.visiblePageKeys(),['en:Earth']);
});

test('collection-scoped removal and fresh Undo preserve other memberships and remote tombstones',async()=>{
 let raw='',now=100;const storage={async read(){return raw;},async write(value){raw=value;}};
 const library=new Library(storage,()=>now);await library.open();await library.createList('People');await library.createList('Other');
 const earth={language:'en',title:'Earth',pageId:1,revision:77,description:''};
 await library.save(earth,0);await library.save(earth,1);await library.save(earth,2);
 await library.enableReadingSync('Fixture','en');await library.syncMutation('Fixture',state=>{
  state.lists.find(row=>row.id===1).remoteId=11;state.saved.find(row=>row.listId===1).remoteId=21;
 });
 const removed=await library.deleteSavedArticles(['en:Earth'],1);
 assert.deepEqual(removed.map(row=>row.listId),[1]);
 assert.deepEqual(library.snapshot().saved.map(row=>row.listId),[0,2]);
 assert.deepEqual(library.snapshot().readingSync.deletedEntries,[{listId:11,entryId:21}]);
 await library.settings({...library.snapshot().settings,downloadSaved:false});now=500;await library.restoreSavedArticles(removed);
 const restored=library.snapshot().saved.find(row=>row.listId===1);
 assert.equal(restored.page.revision,0);assert.equal(restored.added,500);assert.equal(restored.downloadRequested,false);assert.equal(restored.remoteId,undefined);
 assert.equal(library.snapshot().saved.find(row=>row.listId===0).added,100);
 const removedAgain=await library.deleteSavedArticles(['en:Earth'],1);await library.deleteList(1);await library.restoreSavedArticles(removedAgain);
 const cold=new Library(storage);await cold.open();assert.deepEqual(cold.snapshot().saved.map(row=>row.listId),[0,2]);
});
test('Saved sheet resolves remote identity, saves offline original, and propagates it to collections', async () => {
  const {MediaWikiRedirectResolver, SaveArticleSheetController} = load('SaveArticleSheet');
  const {WikiNetworkError} = load('MediaWiki');
  const original = {language:'en',title:'Terra',pageId:0,revision:0};
  let offline = true;
  const api = {async pageInfo(page) {
    if (offline) throw new WikiNetworkError('network unavailable');
    return {...page,title:'Earth',pageId:42};
  }};
  const library = new Library({async read(){return '';},async write(){}});
  await library.open();
  await library.createList('Geography','');
  const listId = library.snapshot().lists.find(list=>list.id!==0).id;
  const sheet = new SaveArticleSheetController(library,original,new MediaWikiRedirectResolver(api));
  await sheet.open();
  await sheet.toggleInCollection(listId);
  assert.deepEqual(library.snapshot().saved.map(row=>row.page.title),['Terra','Terra']);
  const beforeMissingClick = library.snapshot();
  const priorEvent = sheet.event();
  assert.equal(await sheet.toggleInCollection(987654),undefined);
  assert.deepEqual(library.snapshot(),beforeMissingClick);
  assert.deepEqual(sheet.event(),priorEvent);
  offline = false;
  const online = new SaveArticleSheetController(library,original,new MediaWikiRedirectResolver(api));
  await online.open();
  assert.equal(online.currentArticle().title,'Earth');
  assert.ok(library.saved(0).some(row=>row.page.title==='Earth'));
  const failure = new Error('invalid response');
  const broken = new SaveArticleSheetController(library,original,new MediaWikiRedirectResolver({async pageInfo(){throw failure;}}));
  const before = library.snapshot();
  await assert.rejects(broken.open(),error=>error===failure);
  assert.deepEqual(library.snapshot(),before);
  const unavailable = new SaveArticleSheetController(library,original,new MediaWikiRedirectResolver(new MediaWiki({async request(){return {status:503,body:'unavailable'};}})));
  await assert.rejects(unavailable.open(),error=>error instanceof WikiNetworkError && error.status===503);
  assert.deepEqual(library.snapshot(),before);
});
test('dismissing a save sheet before redirect completion prevents a late default membership',async()=>{
  const {SaveArticleSheetController}=load('SaveArticleSheet');
  const library=new Library({async read(){return '';},async write(){}});await library.open();
  let resolve;
  const delayed=new Promise(done=>{resolve=done;});
  const sheet=new SaveArticleSheetController(library,{language:'en',title:'Terra'}, {resolve:()=>delayed});
  const opening=sheet.open();
  assert.equal(sheet.uiState().article.title,'Terra');assert.equal(library.snapshot().saved.length,0);
  sheet.close();resolve({language:'en',title:'Earth'});await opening;
  assert.equal(sheet.currentArticle().title,'Terra');assert.equal(library.snapshot().saved.length,0);
});

test('closing a save sheet also cancels an initial save queued behind an unfinished library write',async()=>{
  const {SaveArticleSheetController}=load('SaveArticleSheet');
  let block=false,release;const held=new Promise(done=>{release=done;});
  const library=new Library({async read(){return '';},async write(){if(block)await held;}});await library.open();
  block=true;const first=library.createList('Pending transaction');
  let requested;const saveRequested=new Promise(done=>{requested=done;});const save=library.save.bind(library);
  library.save=(...args)=>{requested();return save(...args);};
  const sheet=new SaveArticleSheetController(library,{language:'en',title:'Earth'});
  const opening=sheet.open();await saveRequested;sheet.close();release();await first;await opening;
  assert.equal(library.snapshot().saved.length,0);assert.equal(library.snapshot().lists.length,2);
});

test('an open save sheet publishes initial content then resolves and persists canonical identity',async()=>{
  const {SaveArticleSheetController}=load('SaveArticleSheet');
  const library=new Library({async read(){return '';},async write(){}});await library.open();
  let resolve;
  const sheet=new SaveArticleSheetController(library,{language:'en',title:'Terra'}, {resolve:()=>new Promise(done=>{resolve=done;})});
  const opening=sheet.open();assert.equal(sheet.uiState().article.isSaved,false);
  resolve({language:'en',title:'Earth'});const state=await opening;
  assert.equal(state.article.title,'Earth');assert.equal(state.article.isSaved,true);
  assert.deepEqual(library.snapshot().saved.map(row=>row.page.title),['Earth']);
});

test('Save sheet collection limit includes the default row returned by frozen DAO',async()=>{
  const {SaveArticleSheetController}=load('SaveArticleSheet');
  const library=new Library({async read(){return '';},async write(){}});await library.open();
  const sheet=new SaveArticleSheetController(library,{language:'en',title:'Earth',pageId:1,revision:1});
  assert.equal((await sheet.requestNewCollection()).existingTitles.length,1);
  for(let index=0;index<99;index++)await library.createList('Collection '+index);
  const before=library.snapshot();
  assert.equal((await sheet.requestNewCollection()).kind,'list_limit_reached');
  assert.deepEqual(library.snapshot(),before);
});
test('Save sheet assigns membership to the requested collection despite an intervening creation',async()=>{
  const {SaveArticleSheetController}=load('SaveArticleSheet');
  const library=new Library({async read(){return '';},async write(){}});await library.open();
  const create=library.createList.bind(library);
  library.createList=async(title,description)=>{await create(title,description);await create('Concurrent collection','');};
  const sheet=new SaveArticleSheetController(library,{language:'en',title:'Earth',pageId:1,revision:1});
  const event=await sheet.createCollection('Requested collection');
  const requested=library.snapshot().lists.find(row=>row.title==='Requested collection');
  const concurrent=library.snapshot().lists.find(row=>row.title==='Concurrent collection');
  assert.equal(event.listId,requested.id);assert.equal(library.saved(requested.id).length,1);assert.equal(library.saved(concurrent.id).length,0);
});
const {parseReadingLists,exportReadingLists}=load('ReadingListFiles');
const { MediaWiki } = load('MediaWiki');
const { CookieJar } = load('CookieJar');
const {mapRadius,coordinateDistance,shouldQueryMap,nearbyOrder,PlacesPreferences}=load('Places');
test('Year in Review only uses the signed-in account global ID for the pinned annual edit metric', async () => {
  const requests = [];
  let identity = {userinfo:{name:'LocalEditor', id:7}, globaluserinfo:{id:142}};
  let status = 200;
  const mediaWiki = new MediaWiki({async request(url, method) {
    assert.equal(method, 'GET');
    requests.push(new URL(url));
    if (url.includes('/w/api.php?')) return {status:200, body:JSON.stringify({query:identity})};
    return {status, body:JSON.stringify({items:[{edit_count:3}, {edit_count:6}, {edit_count:-3}, null]})};
  }});
  const edits = await mediaWiki.yearInReviewEditCount('en', 'LocalEditor', 2025);
  assert.equal(edits, 9);
  assert.equal(requests[0].searchParams.get('meta'), 'userinfo|globaluserinfo');
  assert.equal(requests[1].href, 'https://wikimedia.org/api/rest_v1/metrics/edits/v3/per_editor/142/all_page_types/monthly/20250101/20251231');
  const {buildYearInReviewModel,buildYirSlides} = load('YearInReview');
  const model = buildYearInReviewModel({history:[], savedTitles:[], userEditsCount:edits}, []);
  const reward = buildYirSlides(model, {isLoggedIn:true, isFundraisingAllowed:false}).find((slide) => slide.kind === 'custom_icon');
  assert.equal(reward.headline, 'Custom app icon unlocked');
  assert.equal(reward.allowDonate, false);
  assert.equal(await mediaWiki.yearInReviewEditCount('en', 'OtherEditor', 2025), 0);
  assert.equal(await mediaWiki.yearInReviewEditCount('en', '', 2025), 0);
  identity = {userinfo:{name:'LocalEditor', id:7}};
  assert.equal(await mediaWiki.yearInReviewEditCount('en', 'LocalEditor', 2025), 0);
  assert.equal(requests.length, 4);
  identity.globaluserinfo = {id:142};
  status = 429;
  assert.equal(await mediaWiki.yearInReviewEditCount('en', 'LocalEditor', 2025), 0);
});
test('reader identifies citation sections by markup across languages and heading formats', () => {
  const { mobileSections, sectionHasReferenceList } = load('Reader');
  const html = '<h2 id="References_in_popular_culture">References in popular culture</h2>' +
    '<p>See <sup id="cite_ref-1">[1]</sup>.</p>' +
    '<h2 id="مراجع">مراجع</h2><ol class="references"><li id="cite_note-1">Example</li></ol>' +
    '<h2><span class="mw-headline" id="Notes">Notes</span></h2>' +
    '<ol><li data-id="cite_note-fake">Ordinary list item</li></ol>' +
    '<h3><span id="注釈">注釈</span></h3><ol><li id="cite_note-2">Example</li></ol>';
  assert.deepEqual(mobileSections(html).map(section => section.anchor), [
    'References_in_popular_culture', 'مراجع', 'Notes', '注釈',
  ]);
  assert.equal(sectionHasReferenceList(html, 'مراجع'), true);
  assert.equal(sectionHasReferenceList(html, '注釈'), true);
  for (const anchor of ['References_in_popular_culture', 'Notes', 'missing']) {
    assert.equal(sectionHasReferenceList(html, anchor), false, anchor);
  }
});
test('article find expands PCS tables and hideable sections before native search', () => {
  const { expandForArticleFindScript } = load('Reader');
  const details = { open: false };
  const calls = [];
  const headers = [
    { parentElement: { getAttribute: attribute => attribute === 'data-mw-section-id' ? '12' : null } },
    { parentElement: { getAttribute: () => null } },
    { parentElement: null },
  ];
  const document = { querySelectorAll: selector => selector === '.pcs-section-hideable-header' ? headers : [details] };
  const window = { pcs: { c1: {
    Page: { expandOrCollapseTables: expand => calls.push(['table', expand]) },
    Sections: { setHidden: (id, hidden) => calls.push([id, hidden]) },
  } } };
  vm.runInNewContext(expandForArticleFindScript(), { window, document });
  assert.deepEqual(calls, [['table', true], ['12', false]]);
  assert.equal(details.open, true);

  details.open = false;
  vm.runInNewContext(expandForArticleFindScript(), { window: {}, document });
  assert.equal(details.open, true);
});
test('PCS citation back-links preserve native navigation order and consume the web payload once', () => {
  const { readerEvent } = load('ReaderActions');
  const { referenceBackLinks, readReferenceBackLinksScript } = load('ReaderReferences');
  const { readerHtml } = load('Reader');
  const origin = 'https://en.wikipedia.org';
  const html = readerHtml({ page: { title: 'Example' }, format: 'mobile-html', html: '<html><head></head><body></body></html>' }, origin, 'light', 100);
  const listeners = new Map();
  const citation = { querySelector() { return { textContent: '[2]' }; } };
  const document = {
    addEventListener(name, callback) { listeners.set(name, callback); },
    getElementById(id) { return ['cite_ref-2-0', 'cite_ref-2-1', 'cite_ref-1'].includes(id) ? citation : null; }
  };
  const context = vm.createContext({ document, location: {} });
  context.window = context;
  vm.runInContext(html.match(/<script>([\s\S]*?)<\/script>/)[1], context);
  context.pcsClient.onReceiveMessage(JSON.stringify({ action: 'back_link', data: {
    referenceId: 'cite_note-1', referenceText: '1', backLinks: [{ id: 'cite_ref-1_0' }, {}, { id: 'cite_ref-1_1' }]
  } }));
  assert.equal(readerEvent(context.location.href).action, 'back_link');
  const read = () => vm.runInContext(readReferenceBackLinksScript(), context);
  assert.deepEqual(referenceBackLinks(read()), {
    referenceId: 'cite_note-1', referenceText: '1', anchors: ['cite_ref-1_0', 'cite_ref-1_1']
  });
  assert.equal(referenceBackLinks(read()), null);
  const note = { id: 'cite_note-2', querySelectorAll() {
    return [{ getAttribute() { return '#cite_ref-2-0'; } }, { getAttribute() { return '#cite_ref-missing'; } }];
  } };
  const target = { closest() { return { closest() { return note; }, getAttribute() { return null; } }; } };
  let intercepted = false;
  listeners.get('click')({ target, preventDefault() { intercepted = true; } });
  assert.equal(intercepted, true);
  assert.equal(readerEvent(context.location.href).action, 'back_link');
  assert.deepEqual(referenceBackLinks(read()), { referenceId: 'cite_note-2', referenceText: '[2]', anchors: ['cite_ref-2-0'] });
  const clickSavedFootnote = (raw, label) => listeners.get('click')({
    target: { closest() { return { closest() { return { id: 'cite_note-1' }; }, getAttribute() { return raw; }, textContent: label }; } },
    preventDefault() { intercepted = true; }
  });
  // Attribute value from the saved Wikipedia mobile HTML, after DOM decoding.
  clickSavedFootnote('["./Wikipedia#cite_ref-1"]', '[a]');
  assert.deepEqual(referenceBackLinks(read()), { referenceId: 'cite_note-1', referenceText: '[a]', anchors: ['cite_ref-1'] });
  clickSavedFootnote('["./Wikipedia#cite_ref-2-1", "./Wikipedia#cite_ref-2-0"]', '[2]');
  assert.deepEqual(referenceBackLinks(read()), { referenceId: 'cite_note-1', referenceText: '[2]', anchors: ['cite_ref-2-1', 'cite_ref-2-0'] });
  intercepted = false;
  clickSavedFootnote('{', '[2]');
  assert.equal(intercepted, false);
  assert.equal(referenceBackLinks(read()), null);
});
test('Places uses bounded viewport radius and antimeridian-safe movement and distance',()=>{
 assert.equal(mapRadius(.00001),10);assert.equal(mapRadius(1),10000);assert.throws(()=>mapRadius(NaN));
 assert.ok(coordinateDistance({lat:0,lon:179.99},{lat:0,lon:-179.99})<2300);
 assert.equal(shouldQueryMap(null,{lat:0,lon:0,zoom:2,latitudeSpan:1,longitudeSpan:1}),false);
 const p={lat:0,lon:179.99,zoom:10,latitudeSpan:1,longitudeSpan:1};assert.equal(shouldQueryMap(p,{...p,lon:-179.99}),false);assert.equal(shouldQueryMap(p,{...p,zoom:10.6}),true);
 const pages=[{title:'Far',coordinates:[{lat:1,lon:0}]},{title:'Near',coordinates:[{lat:0,lon:0}]},{title:'Non-Earth',coordinates:[{lat:0,lon:0,globe:'moon'}]}];assert.deepEqual(nearbyOrder(pages,{lat:0,lon:0}).map(x=>x.title),['Near','Far']);
});
test('Places restores valid language, viewport and mode while rejecting corrupt coordinates',async()=>{
 let raw='';const storage={async read(){return raw;},async write(value){raw=value;}};const prefs=new PlacesPreferences(storage);
 assert.equal((await prefs.load('en')).position.zoom,2);await prefs.save({language:'de',position:{lat:52.52,lon:13.405,zoom:15},list:true});assert.equal((await new PlacesPreferences(storage).load('en')).language,'de');
 raw='{"language":"en","position":{"lat":999,"lon":0,"zoom":14}}';assert.equal((await prefs.load('en')).position.lat,0);await assert.rejects(()=>prefs.save({language:'en',position:{lat:NaN,lon:0,zoom:15},list:false}));
});
const { mediaImage, mediaVideo, mediaDownload } = load('Media');
const { diffSegments } = load('Diff');
const { talkReplies, talkTopics, talkText, talkHtml, normalizeTalk, talkVersion, exampleTalkTemplates, talkPreviewSource, talkMessageSource } = load('Talk');
const { defaultWatchFilters, watchParameters, filterActivity,activityIsLog,activityLogLabel,activitySummary,activityIdentity,contributionNamespaces } = load('Activity');
const { feedDate, previousFeedDate, defaultFeedPreferences, visibleFeedCards } = load('Feed');
const { FeedCache } = load('FeedCache');
const { ReadingListApi, ReadingListError } = load('ReadingListApi');
const { ReadingListSync } = load('ReadingListSync');
const { pageKey, validLanguage, languageHost } = load('WikiModel');
const {parseSelection,selectionSection,selectionTrackingScript,quotedArticle,articleUrl}=load('ReaderSelection');
const {definitions,definitionLinkTerm,definitionSpans}=load('Definitions');
test('selection preserves section ownership and rejects cross-section or description edits',()=>{
  const selected=parseSelection(JSON.stringify({text:'Ada',section:0,endSection:0,description:false}));
  assert.equal(selectionSection(selected),0);
  assert.deepEqual(parseSelection(JSON.stringify(JSON.stringify(selected))),selected);
  assert.throws(()=>selectionSection({...selected,endSection:2}),/single article section/);
  assert.throws(()=>selectionSection({...selected,description:true}),/description editor/);
  assert.throws(()=>parseSelection('null'),/Select text/);
  assert.throws(()=>parseSelection(JSON.stringify({...selected,text:' '.repeat(10)})),/Select text/);
  const callbacks={},section={dataset:{mwSectionId:'4'}},element={nodeType:1,closest:selector=>selector.startsWith('section')?section:null};
  const range={startContainer:element,endContainer:element};
  const selection={isCollapsed:false,rangeCount:1,getRangeAt:()=>range,toString:()=> 'analytical engine'};
  const window={getSelection:()=>selection},document={addEventListener:(name,fn)=>callbacks[name]=fn};
  new Function('window','document',selectionTrackingScript())(window,document);callbacks.selectionchange();
  assert.equal(window.wikiSelection.section,4);assert.equal(window.wikiSelection.text,'analytical engine');
  selection.isCollapsed=true;callbacks.selectionchange();assert.equal(window.wikiSelection.text,'analytical engine');
  section.dataset.mwSectionId='T-2';selection.isCollapsed=false;callbacks.selectionchange();assert.equal(window.wikiSelection.section,-1);
  assert.equal(articleUrl({language:'zh-hant',title:'A & B'}),'https://zh.wikipedia.org/wiki/A_%26_B?variant=zh-hant');
  assert.match(quotedArticle({language:'en',title:'Ada Lovelace'},'First programmer'),/First programmer[\s\S]+Ada_Lovelace/);
});
test('Wiktionary uses the pinned REST endpoint, lowercase fallback and English usage only',async()=>{
  const calls=[],responses=[{status:404,body:''},{status:200,body:JSON.stringify({en:[{partOfSpeech:'noun',definitions:[{definition:'A <b>machine</b>',examples:['An &amp; example']}]}],de:[]})}];
  const result=await definitions({request:async(...args)=>{calls.push(args);return responses.shift();}},'Computer','en');
  assert.equal(calls[0][0],'https://en.wiktionary.org/api/rest_v1/page/definition/Computer');assert.equal(calls[1][0],'https://en.wiktionary.org/api/rest_v1/page/definition/computer');
  assert.equal(result[0].definitions[0].definition,'A machine');assert.equal(result[0].definitions[0].examples[0],'An & example');
  await assert.rejects(definitions({request:async()=>({status:429,body:''})},'x','en'),/HTTP 429/);
  await assert.rejects(definitions({request:async()=>{throw new Error('should not request');}},'x','de'),/English/);
});
test('dictionary keeps inline links and formatting, skips empty definitions and never executes markup',async()=>{
  assert.equal(definitionLinkTerm('/wiki/Appendix:Glossary#proper_noun'),'proper noun');
  assert.equal(definitionLinkTerm('./machine#English'),'machine');
  assert.equal(definitionLinkTerm('https://other.example/wiki/x'),'');
  const spans=definitionSpans('A <b><a href="/wiki/machine">machine</a></b> &#x1f4da;&nbsp;<script>bad()</script>');
  assert.deepEqual(spans[1],{text:'machine',term:'machine',bold:true,italic:false});
  assert.equal(spans.map(s=>s.text).join(''),'A machine 📚\u00a0');
  const usage=await definitions({request:async()=>({status:200,body:JSON.stringify({en:[{partOfSpeech:'noun',definitions:[{definition:''},{definition:'A <i>word</i>',examples:['<a href="./term">Term</a>'] }]}]})})},'word','en');
  assert.equal(usage[0].definitions.length,1);assert.equal(usage[0].definitions[0].exampleSpans[0][0].term,'term');
});
test('dictionary retries request and decoding failures once, but not successful missing language results',async()=>{
  for(const first of [new Error('connection reset'),{status:503,body:''},{status:200,body:'invalid JSON'}]){
    const calls=[];
    const result=await definitions({request:async(url)=>{calls.push(url);if(calls.length===1){if(first instanceof Error)throw first;return first;}return {status:200,body:JSON.stringify({en:[{partOfSpeech:'noun',definitions:[{definition:'A machine'}]}]})};}},'Computer','en');
    assert.equal(calls.length,2);assert.match(calls[1],/\/computer$/);assert.equal(result[0].definitions[0].definition,'A machine');
  }
  let calls=0;await assert.rejects(definitions({request:async()=>{calls++;return {status:200,body:'{"de":[]}'}}},'computer','en'),/No definitions/);assert.equal(calls,1);
  calls=0;await assert.rejects(definitions({request:async()=>{calls++;throw new Error('offline')}},'computer','en'),/offline/);assert.equal(calls,2);
});
class Disk {
  value = ''; fail = false;
  async read() { return this.value; }
  async write(text) { if (this.fail) throw new Error('disk full'); this.value = text; }
}
const article = (title = 'Earth', language = 'en') => ({ title, language, pageId: 1, revision: 10, description: 'Planet', thumbnail: '' });
const talkItem = (values = {}) => Object.assign({type:'comment',level:0,id:'',name:'',html:'',author:'',timestamp:'',headingLevel:0,placeholderHeading:false,replies:[],othercontent:''}, values);
test('discussion template placeholders use the same recipient, sender and revision URL as Android', () => {
  const raw='  Hello {{{username}}}, {{{senderUserName}}}: {{{diffLink}}} {{{username}}}  ';
  const value=talkMessageSource(raw,{language:'en',title:'User talk:Example'},'Reviewer',10,11);
  assert.equal(value,'Hello [[User talk:Example|@Example]], Reviewer: https://en.wikipedia.org/w/index.php?title=User%20talk%3AExample&diff=11&oldid=10&variant=en [[User talk:Example|@Example]]');
  assert.equal(talkMessageSource('{{{senderUserName}}}',{language:'en',title:'Talk:Earth'},''),'');
  assert.throws(()=>talkMessageSource('x',{language:'en',title:'Talk:Earth'},'',-1),/revision context/);
  assert.match(raw,/\{\{\{username\}\}\}/);
});
test('discussion namespace resolution respects localized namespaces and existing talk pages', async () => {
  const transport = new Transport(), api = new MediaWiki(transport);
  transport.responses = [{query:{pages:[{title:'Benutzer:Example',ns:2}],namespaces:{'3':{id:3,name:'Benutzer Diskussion'}}}}, {discussiontoolspageinfo:{threaditemshtml:[talkItem({id:'topic',html:'Hello'})]}}];
  const result = await api.talk(article('Benutzer:Example','de'));
  assert.equal(result.page.title,'Benutzer Diskussion:Example'); assert.equal(result.items[0].id,'topic');
  assert.equal(transport.calls[1].params.get('action'),'discussiontoolspageinfo'); assert.equal(transport.calls[1].params.get('prop'),'threaditemshtml');
  transport.responses = [{query:{pages:[{title:'Talk:Earth',ns:1}],namespaces:{'1':{id:1,name:'Talk'}}}}, {discussiontoolspageinfo:{threaditemshtml:[]}}];
  assert.equal((await api.talk(article('Talk:Earth'))).page.title,'Talk:Earth');
  transport.responses = [{query:{pages:[{title:'Special:Search',ns:-1}],namespaces:{}}}];
  await assert.rejects(api.talk(article('Special:Search')),/no discussion namespace/);
});
test('discussion search includes nested authors and content, sorting keeps the header first', () => {
  const reply=talkItem({id:'reply',author:'Ada',timestamp:'20261210080000',html:'Nested evidence'});
  const topic=talkItem({id:'topic',headingLevel:2,html:'Zebra',replies:[talkItem({id:'parent',timestamp:'2026-12-09T08:00:00Z',replies:[reply]})]});
  const header=talkItem({id:'header',othercontent:'Page notice'});
  const older=talkItem({id:'old',headingLevel:2,html:'Alpha',replies:[talkItem({timestamp:'2026-12-08T08:00:00Z'})]});
  assert.deepEqual(talkReplies(topic).map(i=>i.id),['parent','reply']);
  assert.deepEqual(talkTopics([topic,header,older], 'ada',4).map(i=>i.id),['topic']);
  assert.deepEqual(talkTopics([topic,header,older], '',3).map(i=>i.id),['header','old','topic']);
  assert.deepEqual(talkTopics([topic,header,older], '',0).map(i=>i.id),['header','topic','old']);
});
test('discussion presentation preserves markup without exposing template CSS as prose or enabling active content', () => {
  const item=normalizeTalk({html:'<style>.box{color:red}</style><p>Readable <b>topic</b></p>',othercontent:'<script>bad()</script><iframe src="https://evil.test">bad</iframe><img onerror="bad()" src="https://upload.wikimedia.org/a.png">'});
  assert.equal(talkText(item.html).trim(),'Readable topic'); assert.deepEqual(item.replies,[]);
  const html=talkHtml([item],'https://en.wikipedia.org','Talk:Earth');
  assert.ok(html.includes('<b>topic</b>')); assert.ok(!html.includes('bad()')); assert.ok(!html.includes('<iframe'));
  assert.ok(html.includes("default-src 'none'"));
  const nested=normalizeTalk({html:'Heading',replies:[{type:'comment',id:'c-safe/reply',author:'User',html:'Child',replies:[{type:'comment',id:'c-nested',author:'Other',html:'Nested'}]}]});
  const collapsed=talkHtml([nested],'https://en.wikipedia.org','Talk:Earth',false);
  assert.ok(collapsed.includes('wikipedia-talk://reply/c-safe%2Freply')); assert.ok(!collapsed.includes('<details open>'));
  assert.equal((collapsed.match(/Nested/g)||[]).length,1);
});
test('discussion seen markers survive restart while new replies and other wikis remain unread', async () => {
  const disk=new Disk(), library=new Library(disk); await library.open();
  const topic=talkItem({id:'topic',replies:[talkItem({timestamp:'2026-12-10T01:00:00Z'})]});
  await library.markTalk(article('Talk:Earth'),talkVersion(topic),true); await library.talkSort(3);
  const reopened=new Library(disk); await reopened.open();
  assert.equal(reopened.snapshot().talkSort,3);
  assert.ok(reopened.snapshot().talkSeen.includes('en:Talk:Earth:'+talkVersion(topic)));
  assert.ok(!reopened.snapshot().talkSeen.includes('de:Talk:Earth:'+talkVersion(topic)));
  topic.replies.push(talkItem({timestamp:'2026-12-10T02:00:00Z'}));
  assert.ok(!reopened.snapshot().talkSeen.includes('en:Talk:Earth:'+talkVersion(topic)));
  await assert.rejects(reopened.talkSort(6));
});
test('discussion drafts separate replies and pages, survive failure, and remove only the published draft', async () => {
  const disk=new Disk(), library=new Library(disk); await library.open();
  await library.saveTalkDraft(article('Talk:Earth'),'','Subject','New topic');
  await library.saveTalkDraft(article('Talk:Earth'),'c-example','','Reply');
  disk.fail=true; await assert.rejects(library.saveTalkDraft(article('Talk:Earth'),'c-example','','Changed'));
  assert.equal(library.snapshot().talkDrafts.find(d=>d.commentId).text,'Reply'); disk.fail=false;
  const reopened=new Library(disk); await reopened.open(); await reopened.removeTalkDraft(article('Talk:Earth'),'c-example');
  assert.equal(reopened.snapshot().talkDrafts.length,1); assert.equal(reopened.snapshot().talkDrafts[0].text,'New topic');
});
test('saved discussion messages enforce exact trimmed subjects and preserve ordering and stable ids', async () => {
  const disk=new Disk(), library=new Library(disk);await library.open();
  await library.saveTalkTemplate(0,' First ','One');await library.saveTalkTemplate(0,'Second','Two');
  await assert.rejects(library.saveTalkTemplate(0,'First','Duplicate'),/already exists/);
  await library.moveTalkTemplate(2,-1);assert.deepEqual(library.talkTemplates().map(t=>t.subject),['Second','First']);
  await library.saveTalkTemplate(1,'Updated','Changed');await library.removeTalkTemplates([2]);
  const reopened=new Library(disk);await reopened.open();await reopened.saveTalkTemplate(0,'Third','Three');
  assert.deepEqual(reopened.talkTemplates().map(t=>t.id),[1,3]);assert.equal(reopened.talkTemplates()[0].message,'Changed');
});
test('discussion publishing and subscriptions use CSRF POSTs and preserve API failures', async () => {
  const transport=new Transport(),api=new MediaWiki(transport);
  transport.responses=[{query:{tokens:{csrftoken:'CSRF'}}},{discussiontoolsedit:{result:'success',newrevid:12}}];
  assert.equal(await api.submitTalk(article('Talk:Earth'),'c-comment','','Reply'),12);
  assert.equal(transport.calls[1].params.get('paction'),'addcomment');assert.equal(transport.calls[1].params.get('commentid'),'c-comment');assert.equal(transport.calls[1].method,'POST');
  transport.responses=[{query:{tokens:{csrftoken:'CSRF'}}},{discussiontoolsedit:{result:'error',edit:{result:'Failure',captcha:{id:'9',question:'3+4',type:'simple'}}}}];
  await assert.rejects(api.submitTalk(article('Talk:Earth'),'','Topic','Text'),/CAPTCHA_REQUIRED/);
  transport.responses=[{query:{tokens:{csrftoken:'CSRF'}}},{discussiontoolsedit:{result:'success',newrevid:13}}];
  assert.equal(await api.submitTalk(article('Talk:Earth'),'','Topic','Text','9','7'),13);
  assert.equal(transport.calls.at(-1).params.get('captchaid'),'9');assert.equal(transport.calls.at(-1).params.get('captchaword'),'7');
  transport.responses=[{query:{tokens:{csrftoken:'CSRF'}}},{error:{code:'abusefilter-warning',info:'Review required'}}];
  await assert.rejects(api.submitTalk(article('Talk:Earth'),'','Topic','Text'),/abusefilter-warning/);
  transport.responses=[{query:{tokens:{csrftoken:'CSRF'}}},{discussiontoolssubscribe:{page:'Talk:Earth',commentname:'t-name',subscribe:false}}];
  assert.equal(await api.subscribeTalk(article('Talk:Earth'),'t-name',false),false);assert.equal(transport.calls.at(-1).params.has('subscribe'),false);
  transport.responses=[{query:{pages:[{title:'Talk:Earth/Archive 1',pageid:1}]},continue:{gpsoffset:10}}];
  const batch=await api.talkArchives(article('Talk:Earth'));assert.equal(batch.continuation,10);assert.equal(transport.calls.at(-1).params.get('gpssearch'),'Talk:Earth/');
});

test('example discussion messages retain all ten upstream messages, placeholders, localization and English fallback', () => {
  const en=exampleTalkTemplates('en'), de=exampleTalkTemplates('de');
  assert.equal(en.length,11); assert.equal(en[0].subject,''); assert.equal(en[1].subject,'Vandalism warning');
  assert.ok(en[1].message.includes("I've reverted")); assert.ok(!en[1].message.includes("\\'"));
  for(const token of ['{{{username}}}','{{{diffLink}}}','{{{senderUserName}}}']) assert.ok(en[1].message.includes(token));
  assert.notEqual(de[1].subject,en[1].subject); assert.deepEqual(exampleTalkTemplates('unknown'),en);
  assert.deepEqual(exampleTalkTemplates('zh-hant'),exampleTalkTemplates('zh-tw'));
  assert.equal(talkPreviewSource(' Topic ',' Body '),'==Topic==\nBody');assert.equal(talkPreviewSource('',' Reply '),'Reply');
});

test('contributor namespace exclusions preserve all versus none and survive a cold library load',async()=>{
  assert.equal(contributionNamespaces([]),'');assert.equal(contributionNamespaces([0,2]),'1|3');assert.equal(contributionNamespaces([0,1,2,3]),null);assert.throws(()=>contributionNamespaces([99]),/Invalid/);
  let value='';const storage={read:async()=>value,write:async next=>value=next};const library=new Library(storage);await library.open();const excluded=[0,2];await library.contributionNamespaces(excluded);excluded.push(3);
  const cold=new Library(storage);await cold.open();assert.deepEqual(cold.snapshot().contributionExcludedNamespaces,[0,2]);
});
test('contributor statistics retain server registration and localization without fabricating missing counts',async()=>{
  const calls=[],responses=[{query:{users:[{name:'Contributor',editcount:123,registration:'2010-01-02T00:00:00Z'}],allmessages:[{content:'English Wikipedia'}]}},{query:{users:[{name:'Unknown',missing:true}]}},{query:{users:[{name:'Hidden'}]}}];
  const api=new MediaWiki({request:async(url)=>{calls.push(new URL(url));return {status:200,body:JSON.stringify(responses.shift())};}});
  assert.deepEqual(await api.contributorStats('en',' Contributor '),{name:'Contributor',edits:123,registration:'2010-01-02T00:00:00Z',project:'English Wikipedia'});
  assert.equal(calls[0].searchParams.get('ammessages'),'project-localized-name-enwiki');assert.equal(calls[0].searchParams.get('ususers'),'Contributor');
  await assert.rejects(api.contributorStats('en','Unknown'),/unavailable/);await assert.rejects(api.contributorStats('en','Hidden'),/count is unavailable/);
});
test('watchlist logs retain server summaries and cannot become revision diffs',()=>{
  const log={title:'Page',user:'Admin',timestamp:'2026-12-10T00:00:00Z',revid:0,type:'log',logid:8,logtype:'protect',parsedcomment:'<b>Protection reason</b>'};
  assert(activityIsLog(log));assert.equal(activityLogLabel(log),'Protected');assert.equal(activitySummary(log),'Protection reason');
  const other={...log,logid:9,logtype:'rights',logdisplay:'Admin changed <b>permissions</b>'};
  assert.equal(activitySummary(other),'Admin changed permissions');assert.notEqual(activityIdentity(log),activityIdentity(other));assert.equal(filterActivity([other],'permissions').length,1);
  assert.equal(activitySummary({...log,parsedcomment:''}),'Empty edit summary');assert(!activityIsLog({...log,type:'edit',logtype:''}));
});
test('watchlist criteria match pinned Android defaults, combine independent groups and persist immutable settings', async () => {
  const defaults=defaultWatchFilters();assert.deepEqual(watchParameters(defaults),{wlshow:'',wltype:'edit|new|log'});
  const filters={...defaults,allRevisions:true,seen:'unread',bots:'!bot',minor:'!minor',users:'!anon',types:['new','external']};
  assert.deepEqual(watchParameters(filters),{wlshow:'unread|!bot|!minor|!anon',wltype:'new|external',wlallrev:'1'});
  assert.throws(()=>watchParameters({...filters,seen:'invalid'}),/Invalid/);
  const disk=new Disk(),library=new Library(disk);await library.open();await library.watchFilters(filters);filters.types.push('log');
  const reopened=new Library(disk);await reopened.open();assert.deepEqual(reopened.snapshot().watchFilters.types,['new','external']);
  assert.equal(filterActivity([{title:'Earth',user:'Ada',parsedcomment:'<b>Fixed</b>',comment:''}],'fixed').length,1);
});

test('contribution and watchlist pagination preserve filters and real server errors', async () => {
  const transport=new Transport(),api=new MediaWiki(transport);
  transport.responses=[{query:{usercontribs:[{revid:12,title:'Earth',timestamp:'2026-12-10',comment:'Fix'}]},continue:{uccontinue:'user|12'}},{query:{usercontribs:[]}}];
  const batch=await api.contributions('en',' Example ','','0','!minor');assert.equal(batch.items[0].user,'Example');assert.equal(batch.continuation,'user|12');
  await api.contributions('en','Example',batch.continuation,'0','!minor');assert.equal(transport.calls.at(-1).params.get('uccontinue'),'user|12');assert.equal(transport.calls.at(-1).params.get('ucnamespace'),'0');
  transport.responses=[{query:{watchlist:[{revid:13,title:'Moon',old_revid:12}]},continue:{wlcontinue:'time|13'}},{error:{code:'notloggedin',info:'Sign in'}}];
  const watch=await api.watchlist('en',defaultWatchFilters());assert.equal(watch.continuation,'time|13');
  await assert.rejects(api.watchlist('en',defaultWatchFilters(),watch.continuation),/notloggedin/);assert.equal(transport.calls.at(-1).params.get('wlcontinue'),'time|13');
  const count=transport.calls.length;assert.deepEqual(await api.watchlist('en',{...defaultWatchFilters(),types:[]}),{items:[],continuation:''});assert.equal(transport.calls.length,count);
});

test('watch duration and removal require a matching server acknowledgement', async () => {
  const transport=new Transport(),api=new MediaWiki(transport);
  transport.responses=[{query:{pages:[{title:'Earth',watched:true,watchlistexpiry:'2026-12-17T00:00:00Z'}]}},{query:{tokens:{watchtoken:'WATCH'}}},{watch:[{title:'Earth',watched:true}]}];
  assert.deepEqual(await api.watchStatus(article()),{watched:true,expiry:'2026-12-17T00:00:00Z'});
  await api.watch(article(),false,'1 week');assert.equal(transport.calls.at(-1).params.get('expiry'),'1 week');assert.equal(transport.calls.at(-1).method,'POST');
  transport.responses=[{query:{tokens:{watchtoken:'WATCH'}}},{watch:[{title:'Earth',unwatched:true}]}];await api.watch(article(),true);assert.equal(transport.calls.at(-1).params.get('unwatch'),'1');
  transport.responses=[{query:{tokens:{watchtoken:'WATCH'}}},{}];await assert.rejects(api.watch(article()),/not confirmed/);
});

test('bulk template deletion and undo preserve order and ids, reject conflicts and remain atomic on write failure', async () => {
  const disk=new Disk(), library=new Library(disk); await library.open();
  for(const name of ['One','Two','Three','Four']) await library.saveTalkTemplate(0,name,name+' body');
  const deleted=library.talkTemplates().filter(t=>t.id===2||t.id===4);
  await library.removeTalkTemplates([2,4]); assert.deepEqual(library.talkTemplates().map(t=>t.order),[1,2]);
  disk.fail=true; await assert.rejects(library.restoreTalkTemplates(deleted),/disk full/); assert.equal(library.talkTemplates().length,2);
  disk.fail=false; await library.restoreTalkTemplates(deleted); assert.deepEqual(library.talkTemplates().map(t=>t.id),[1,2,3,4]);
  await assert.rejects(library.restoreTalkTemplates(deleted),/conflicts/);
  const reopened=new Library(disk); await reopened.open(); assert.deepEqual(reopened.talkTemplates(),library.talkTemplates());
  await reopened.saveTalkTemplate(0,'Five','body'); assert.equal(reopened.talkTemplates().at(-1).id,5);
});
test('media density and video derivative selection preserve Android source rules and reject untrusted playback', () => {
  assert.equal(mediaImage({ sources: [{src:'//upload.wikimedia.org/1.png', scale:'1x'}, {src:'//upload.wikimedia.org/2.png', scale:'2x'}, {src:'//upload.wikimedia.org/3.png', scale:'3x'}] }, 2.5), 'https://upload.wikimedia.org/2.png');
  assert.equal(mediaVideo({ url:'https://upload.wikimedia.org/original.ogv', derivatives:[{src:'https://upload.wikimedia.org/480.webm', type:'video/webm', width:480}, {src:'https://upload.wikimedia.org/720.webm', type:'video/webm', width:720}, {src:'https://upload.wikimedia.org/1000.ogv', type:'video/ogg', width:1000}, {src:'https://upload.wikimedia.org/1920.webm', type:'video/webm', width:1920}] }), 'https://upload.wikimedia.org/720.webm');
  assert.equal(mediaVideo({url:'file:///private/data'}), '');
});
test('reading position survives revisits and restart without recreating a cleared history entry', async () => {
  const disk = new Disk(), library = new Library(disk); await library.open();
  await library.recordVisit(article()); await library.readingPosition(article(), 721); await library.recordVisit(article());
  const reopened = new Library(disk); await reopened.open(); assert.equal(reopened.history()[0].scrollY, 721);
  await reopened.clearHistory(); await reopened.readingPosition(article(), 800); assert.equal(reopened.history().length, 0);
});
class Transport {
  calls = []; responses = []; cleared = false;
  async request(url, method, body) {
    const params = new URLSearchParams(method === 'POST' ? body : new URL(url).search);
    this.calls.push({ url, method, params, body });
    const response = this.responses.shift();
    if (!response) throw new Error('unexpected network call');
    return { status: response.status || 200, body: response.raw || JSON.stringify(response.body || response), date:response.date };
  }
  async clearSession() { this.cleared = true; }
}
test('Explore uses the original aggregate endpoint, current-only news and every linked article', async () => {
  const transport = new Transport();
  const content = { tfa:{titles:{canonical:'Ada_Lovelace'},extract:'Full summary'}, mostread:{date:'2026-12-09Z',articles:[{title:'Earth'},{title:'Moon'}]}, news:[{story:'<b>News</b> &amp; context',links:[{title:'Science'}]}], onthisday:[{year:1815,text:'Born',pages:[{title:'Ada Lovelace'}]}],image:{title:'File:Portrait.jpg',thumbnail:{source:'javascript:bad'},description:{text:'<i>Portrait</i>'},artist:{text:'Artist'},license:{type:'CC BY-SA',url:'https://creativecommons.org/licenses/by-sa/4.0/'}} };
  transport.responses.push(content, content);
  const api = new MediaWiki(transport), cards = await api.featuredFeed('en','2026-12-10','2026-12-10');
  assert.equal(transport.calls[0].url,'https://en.wikipedia.org/api/rest_v1/feed/featured/2026/12/10');
  assert.deepEqual(cards.find(c=>c.kind==='popular').pages.map(p=>p.title),['Earth','Moon']);
  assert.equal(cards.find(c=>c.kind==='news').text,'News & context');
  assert.equal(cards.find(c=>c.kind==='picture').image,'');
  assert.equal(cards.find(c=>c.kind==='picture').license,'CC BY-SA');
  assert.equal((await api.featuredFeed('en','2026-12-09','2026-12-10')).some(c=>c.kind==='news'),false);
  await assert.rejects(api.featuredFeed('en','2026-02-30','2026-12-10'),/Invalid Explore date/);
  assert.equal(transport.calls.length,2); assert.equal(previousFeedDate('2024-03-01'),'2024-02-29');
  assert.throws(()=>feedDate('../2026-12-10'),/YYYY-MM-DD/);
});
test('Explore visibility and order survive restart and failed saves keep the prior state', async () => {
  const disk = new Disk(), library = new Library(disk); await library.open();
  const preferences = defaultFeedPreferences(); preferences.reverse(); preferences.find(p=>p.kind==='news').enabled=false;
  await library.feedPreferences(preferences); preferences[0].enabled=false;
  const reopened = new Library(disk); await reopened.open();
  const saved = reopened.snapshot().feedPreferences; assert.equal(saved[0].enabled,true);
  assert.deepEqual(visibleFeedCards([{kind:'featured'},{kind:'news'},{kind:'onthisday'}],saved).map(c=>c.kind),['onthisday','featured']);
  disk.fail=true; await assert.rejects(reopened.feedPreferences(defaultFeedPreferences()),/disk full/);
  assert.deepEqual(reopened.snapshot().feedPreferences,saved);
  await assert.rejects(reopened.feedPreferences([{kind:'featured',enabled:true}]),/Invalid Explore preferences/);
});
test('Explore cache isolates language/date, survives restart, and retains prior content on failed writes', async () => {
  const disk=new Disk(), cache=new FeedCache(disk); await cache.open();
  const cards=[{id:'actual',kind:'featured',pages:[]}];
  assert.equal((await cache.load('en','2026-12-10',async()=>cards)).cached,false); cards[0].id='mutated';
  const reopened=new FeedCache(disk); await reopened.open(); const unavailable=async()=>{throw new Error('offline');};
  const result=await reopened.load('en','2026-12-10',unavailable); assert.equal(result.cached,true);assert.equal(result.cards[0].id,'actual');
  await assert.rejects(reopened.load('de','2026-12-10',unavailable),/offline/);
  await assert.rejects(reopened.load('en','2026-12-09',unavailable),/offline/);
  disk.fail=true;assert.match((await reopened.load('en','2026-12-10',async()=>[{id:'new'}])).warning,/could not be saved/);
  assert.equal((await reopened.load('en','2026-12-10',unavailable)).cards[0].id,'actual');
});
test('reading-list REST preserves continuation, verbs, CSRF and complete batch acknowledgements', async () => {
  const transport=new Transport(), remote=new ReadingListApi(transport,'en');
  transport.responses=[{body:{lists:[{id:10,name:'Saved',default:true}],next:'next + &'},date:'Thu, 10 Dec 2026 00:00:00 GMT'},{lists:[{id:11,name:'Research'}]}];
  assert.equal((await remote.lists()).length,2);assert.equal(transport.calls[1].params.get('next'),'next + &');assert.equal(remote.firstDate,'2026-12-09T23:59:56.000Z');
  transport.responses=[{body:{}}];await remote.update('csrf+token',11,'Name','Description');assert.equal(transport.calls[2].method,'PUT');assert.match(transport.calls[2].url,/csrf_token=csrf%2Btoken/);assert.deepEqual(JSON.parse(transport.calls[2].body),{name:'Name',description:'Description'});
  transport.responses=[{batch:[{id:1},{id:2}]}];assert.deepEqual(await remote.add('token',11,[article('Ada Lovelace'),article('Help:Reading lists')]),[1,2]);assert.match(transport.calls[3].url,/entries\/batch/);
  assert.deepEqual(JSON.parse(transport.calls[3].body).batch.map(entry=>entry.title), ['Ada_Lovelace','Help:Reading_lists']);
  const {remoteArticle}=load('ReadingListApi');
  assert.equal(remoteArticle({project:'https://en.wikipedia.org',title:'Ada_Lovelace'}).title,'Ada Lovelace');
  transport.responses=[{batch:[{id:1}]}];await assert.rejects(remote.add('token',11,[article(),article('Moon')]),/Incomplete remote entry acknowledgement/);
  transport.responses=[{lists:[],next:'same'},{lists:[],next:'same'}];await assert.rejects(remote.lists(),/continuation repeated/);
  transport.responses=[{body:{}}];await assert.rejects(remote.changes('2026-12-09T00:00:00Z'),/Incomplete/);
});
test('reading-list cursor honors server safety window and cannot advance on later pages or uploads', async () => {
  const transport=new Transport(), remote=new ReadingListApi(transport,'en');
  transport.responses=[{body:{},date:'Thu, 10 Dec 2026 01:00:00 GMT'}];
  await remote.setup('token');assert.equal(remote.firstDate,'');
  transport.responses=[{body:{lists:[],next:'page2','continue-from':'2026-12-10T00:59:50Z'},date:'Thu, 10 Dec 2026 01:00:01 GMT'},
    {body:{lists:[],'continue-from':'2026-12-10T01:00:10Z'},date:'Thu, 10 Dec 2026 01:00:14 GMT'}];
  await remote.lists();assert.equal(remote.firstDate,'2026-12-10T00:59:50.000Z');
  transport.responses=[{body:{entries:[]},date:'Thu, 10 Dec 2026 01:00:30 GMT'},
    {body:{id:12},date:'Thu, 10 Dec 2026 01:00:40 GMT'}];
  await remote.entries(10);await remote.create('token','Later','');assert.equal(remote.firstDate,'2026-12-10T00:59:50.000Z');
  transport.responses=[{body:{lists:[],entries:[],'continue-from':'invalid'}}];
  await assert.rejects(remote.changes(remote.firstDate),/Invalid reading-list sync timestamp/);
  transport.responses=[{body:{lists:[],'continue-from':'2026-12-10T01:01:00Z'}}];
  await remote.lists();assert.equal(remote.firstDate,'2026-12-10T01:01:00.000Z');
});
class ListServer {
  firstDate=''; next=100; failDelete=false; afterCreate=null; creations=0; batches=[];
  listRows=[{id:10,name:'Saved',default:true},{id:11,name:'Remote',description:'Server list'}];
  entryRows=[{id:50,listId:11,project:'https://en.wikipedia.org',title:'Moon'}];
  async setup(){this.firstDate='2026-12-10T00:00:00.000Z';}
  async lists(){this.firstDate='2026-12-10T00:00:00.000Z';return structuredClone(this.listRows);}
  async entries(id){return structuredClone(this.entryRows.filter(e=>e.listId===id));}
  async changes(){this.firstDate='2026-12-10T01:00:00.000Z';return {lists:[],entries:[]};}
  async create(token,name,description){const id=this.next++;this.listRows.push({id,name,description});this.creations++;if(this.afterCreate)await this.afterCreate();return id;}
  async update(token,id,name,description){Object.assign(this.listRows.find(l=>l.id===id),{name,description});}
  async deleteList(token,id){if(this.failDelete)throw new Error('offline');this.listRows=this.listRows.filter(l=>l.id!==id);this.entryRows=this.entryRows.filter(e=>e.listId!==id);}
  async deleteEntry(token,id,entryId){if(this.failDelete)throw new Error('offline');this.entryRows=this.entryRows.filter(e=>!(e.listId===id&&e.id===entryId));}
  async add(token,listId,pages){this.batches.push(pages.length);return pages.map(page=>{const id=this.next++;this.entryRows.push({id,listId,title:page.title,project:'https://'+page.language+'.wikipedia.org'});return id;});}
}

test('reading-list service errors honor MediaWiki errorKey and legacy RESTBase title',async()=>{
  const transport=new Transport(),remote=new ReadingListApi(transport,'en');
  for(const body of [{errorKey:'notloggedin',title:'Translated heading',detail:'Login bridge expired'},
                     {title:'notloggedin',detail:'Login bridge expired'}]){
    transport.responses=[{status:401,body}];
    await assert.rejects(remote.lists(),error=>error instanceof ReadingListError && error.is('notloggedin') && error.message==='Login bridge expired');
  }
});

test('reading-list project rejection singles out the bad page and persists valid neighbours',async()=>{
  const disk=new Disk(),library=new Library(disk),remote=new ListServer();await library.open();
  for(const title of ['Valid before','Malformed','Valid after'])await library.save(article(title));
  await library.enableReadingSync('Alice','en');
  const add=remote.add.bind(remote),calls=[];
  remote.add=async(token,listId,pages)=>{
    calls.push(pages.map(p=>p.title));
    if(pages.some(p=>p.title==='Malformed'))throw new ReadingListError('Unknown project',400,'no-such-project');
    return add(token,listId,pages);
  };
  await new ReadingListSync(library,remote).run('Alice','token');
  assert.deepEqual(calls,[['Valid before','Malformed','Valid after'],['Valid before'],['Malformed'],['Valid after']]);
  const reopened=new Library(disk);await reopened.open();
  assert.equal(reopened.snapshot().saved.find(p=>p.page.title==='Malformed').remoteId,2147483647);
  assert.equal(remote.entryRows.filter(p=>p.listId===10).length,2);
  await new ReadingListSync(reopened,remote).run('Alice','token');
  assert.equal(calls.length,4,'Malformed page must not be uploaded repeatedly');
});

test('reading-list entry limit leaves pages pending and resumes when capacity is available',async()=>{
  const disk=new Disk(),library=new Library(disk),remote=new ListServer();await library.open();await library.save(article('Limited'));
  await library.enableReadingSync('Alice','en');const add=remote.add.bind(remote);
  remote.add=async()=>{throw new ReadingListError('List full',400,'entry-limit');};
  await new ReadingListSync(library,remote).run('Alice','token');
  const reopened=new Library(disk);await reopened.open();assert.ok(!reopened.snapshot().saved.find(p=>p.page.title==='Limited').remoteId);
  remote.add=add;await new ReadingListSync(reopened,remote).run('Alice','token');
  assert.ok(reopened.snapshot().saved.find(p=>p.page.title==='Limited').remoteId>0);
});

test('frozen reading-list authentication refresh preserves pending work for user retry and cannot cross accounts',async()=>{
  const disk=new Disk(),library=new Library(disk),remote=new ListServer();await library.open();await library.save(article('Retry auth'));
  await library.enableReadingSync('Alice','en');const add=remote.add.bind(remote);const tokens=[];let refreshed=0;
  remote.add=async(token,listId,pages)=>{tokens.push(token);if(token==='old')throw new ReadingListError('Sign in again',401,'notloggedin');return add(token,listId,pages);};
  await assert.rejects(new ReadingListSync(library,remote).run('Alice','old',false,async()=>{refreshed++;return 'new';}),/Sign in again/);
  assert.deepEqual(tokens,['old']);assert.equal(refreshed,1);
  await new ReadingListSync(library,remote).run('Alice','new');
  assert.deepEqual(tokens,['old','new']);assert.equal(refreshed,1);
  await library.save(article('Must remain pending'));
  remote.add=async()=>{throw new ReadingListError('Still signed out',401,'notloggedin');};
  await assert.rejects(new ReadingListSync(library,remote).run('Alice','old',false,async()=>{refreshed++;return 'bad';}),/Still signed out/);
  assert.equal(refreshed,2,'The failed retry must not refresh again');
  let release,entered;const started=new Promise(resolve=>{entered=resolve;});const pending=new Promise(resolve=>{release=resolve;});
  const run=new ReadingListSync(library,remote).run('Alice','old',false,async()=>{entered();await pending;return 'late';});
  const rejected=assert.rejects(run,/session changed/);await started;
  await library.enableReadingSync('Bob','en');release();await rejected;
  assert.equal(library.snapshot().readingSync.owner,'Bob');
});
test('reading-list sync merges remote pages, uploads local pages and retains failed deletion tombstones across restart', async () => {
  const disk=new Disk(), library=new Library(disk), remote=new ListServer();await library.open();await library.createList('Local');await library.save(article());await library.enableReadingSync('Alice','en');
  const sync=new ReadingListSync(library,remote);await sync.run('Alice','token');
  assert.equal(library.snapshot().saved.length,2);assert.ok(library.snapshot().saved.every(p=>p.remoteId>0));assert.equal(remote.creations,1);
  const local=library.snapshot().lists.find(l=>l.title==='Local');await library.deleteList(local.id);await library.unsave(article(),0);
  remote.failDelete=true;await assert.rejects(sync.run('Alice','token'),/offline/);
  const reopened=new Library(disk);await reopened.open();assert.equal(reopened.snapshot().readingSync.deletedLists.length,1);assert.equal(reopened.snapshot().readingSync.deletedEntries.length,1);assert.equal(reopened.snapshot().readingSync.cursor,'2026-12-10T00:00:00.000Z');
  remote.failDelete=false;await new ReadingListSync(reopened,remote).run('Alice','token',true);
  assert.equal(reopened.snapshot().readingSync.deletedLists.length,0);assert.equal(reopened.snapshot().readingSync.deletedEntries.length,0);assert.equal(reopened.snapshot().saved.some(p=>p.page.title==='Earth'),false);assert.equal(remote.entryRows.some(p=>p.title==='Earth'),false);
  await assert.rejects(sync.run('Bob','token'),/sync account/);
});
test('reading-list deletion retains 403 and 404 work and acknowledges Android service errors', async () => {
  const disk = new Disk(), library = new Library(disk), remote = new ListServer();
  await library.open();
  await library.save(article());
  await library.enableReadingSync('Alice', 'en');
  await new ReadingListSync(library, remote).run('Alice', 'token');
  await library.unsave(article(), 0);
  const remove = remote.deleteEntry.bind(remote);
  remote.deleteEntry = async (...args) => {
    await remove(...args);
    throw new Error('response lost');
  };
  await assert.rejects(new ReadingListSync(library, remote).run('Alice', 'token'), /response lost/);
  const reopened = new Library(disk);
  await reopened.open();
  remote.deleteEntry = async () => { throw new ReadingListError('Denied', 403, 'not-own-list-entry'); };
  await assert.rejects(new ReadingListSync(reopened, remote).run('Alice', 'token'), /Denied/);
  assert.equal(reopened.snapshot().readingSync.deletedEntries.length, 1);
  remote.deleteEntry = async () => {
    throw new ReadingListError('Deleted', 404, 'https://mediawiki.org/wiki/HyperSwitch/errors/list-entry-deleted');
  };
  await assert.rejects(new ReadingListSync(reopened, remote).run('Alice', 'token'), /Deleted/);
  assert.equal(reopened.snapshot().readingSync.deletedEntries.length, 1);
  remote.deleteEntry = async () => { throw new ReadingListError('Service error',400,'service-error'); };
  await new ReadingListSync(reopened, remote).run('Alice', 'token');
  assert.equal(reopened.snapshot().readingSync.deletedEntries.length, 0);
  assert.equal(remote.entryRows.some(entry => entry.title === 'Earth'), false);
});
test('reading-list retry reconciles server creation after local acknowledgement write fails', async () => {
  const disk=new Disk(), library=new Library(disk), remote=new ListServer();await library.open();await library.createList('Research');await library.enableReadingSync('Alice','en');
  remote.afterCreate=async()=>{disk.fail=true;};await assert.rejects(new ReadingListSync(library,remote).run('Alice','token'),/disk full/);
  assert.equal(library.snapshot().lists.find(l=>l.title==='Research').remoteId,0);
  disk.fail=false;remote.afterCreate=null;const reopened=new Library(disk);await reopened.open();await new ReadingListSync(reopened,remote).run('Alice','token');
  assert.equal(remote.creations,1);assert.ok(reopened.snapshot().lists.find(l=>l.title==='Research').remoteId>0);
});
test('late reading-list setup errors cannot disable a different account after switching',async()=>{
  const disk=new Disk(),library=new Library(disk),remote=new ListServer();await library.open();await library.enableReadingSync('Alice','en');
  let release;const pending=new Promise(resolve=>{release=resolve;});
  remote.setup=async()=>{await pending;throw new ReadingListError('Sync disabled',404,'not-set-up');};
  const sync=new ReadingListSync(library,remote),run=sync.run('Alice','token');
  const rejected=assert.rejects(run,/account|disabled/i);
  await library.enableReadingSync('Bob','de');release();await rejected;
  const reopened=new Library(disk);await reopened.open();assert.equal(reopened.snapshot().readingSync.owner,'Bob');assert.equal(reopened.snapshot().readingSync.enabled,true);
});
test('same-account disable and re-enable rejects stale setup success and teardown errors',async()=>{
  for(const staleError of [false,true]){
    const disk=new Disk(),library=new Library(disk),remote=new ListServer();await library.open();await library.enableReadingSync('Alice','en');
    let release;const pending=new Promise(resolve=>{release=resolve;});let pulls=0;
    remote.setup=async()=>{await pending;if(staleError)throw new ReadingListError('Old session disabled',404,'not-set-up');};
    remote.lists=async()=>{pulls++;return [];};
    const sync=new ReadingListSync(library,remote),run=sync.run('Alice','old-token');
    const rejected=assert.rejects(run,/session changed/);
    await library.disableReadingSync();await library.enableReadingSync('Alice','en');release();await rejected;
    const reopened=new Library(disk);await reopened.open();const state=reopened.snapshot();
    assert.equal(state.readingSync.enabled,true);assert.equal(state.readingSync.setupPending,true);assert.equal(pulls,0);
    assert.equal(state.readingSyncGeneration,3);
  }
});
test('account change after persisted merge prevents uploading the new account lists with the old token',async()=>{
  const library=new Library(new Disk()),remote=new ListServer();await library.open();await library.enableReadingSync('Alice','en');
  await library.syncMutation('Alice',state=>{state.readingSync.setupPending=false;});
  const mutate=library.syncMutation.bind(library);let switched=false;
  library.syncMutation=async(owner,change,generation)=>{
    await mutate(owner,change,generation);
    if(!switched){switched=true;await library.enableReadingSync('Bob','en');await library.createList('Bob private list');}
  };
  await assert.rejects(new ReadingListSync(library,remote).run('Alice','old-token'),/account or session changed/);
  assert.equal(remote.creations,0);assert.equal(library.snapshot().readingSync.owner,'Bob');
});
test('duplicate recovery handles remote teardown and releases the synchronization lock',async()=>{
  const disk=new Disk(),library=new Library(disk),remote=new ListServer();await library.open();await library.enableReadingSync('Alice','en');
  let pulls=0;const original=remote.lists.bind(remote);
  remote.lists=async()=>{pulls++;throw new ReadingListError('Server error',409,pulls===1?'duplicate-list':'not-set-up');};
  const sync=new ReadingListSync(library,remote);await assert.rejects(sync.run('Alice','token'),/Server error/);
  assert.equal(pulls,1);assert.equal(library.snapshot().readingSync.enabled,true);
  await assert.rejects(sync.run('Alice','token'),/Server error/);
  assert.equal(pulls,2);assert.equal(library.snapshot().readingSync.enabled,false);
  const reopened=new Library(disk);await reopened.open();assert.equal(reopened.snapshot().readingSync.enabled,false);
  remote.lists=original;await library.enableReadingSync('Alice','en');await sync.run('Alice','token');assert.equal(library.snapshot().readingSync.enabled,true);
});
test('reading-list uploads use 50-entry batches and switching accounts drops old remote identities', async () => {
  const disk=new Disk(), library=new Library(disk), remote=new ListServer();await library.open();
  for(let i=0;i<101;i++)await library.save(article('Page '+i));await library.enableReadingSync('Alice','en');await new ReadingListSync(library,remote).run('Alice','token');
  assert.deepEqual(remote.batches,[50,50,1]);await library.enableReadingSync('Bob','de');
  assert.equal(library.snapshot().readingSync.owner,'Bob');assert.ok(library.snapshot().saved.every(p=>!p.remoteId));assert.ok(library.snapshot().lists.every(l=>!l.remoteId));
});
test('video metadata uses the upstream videoinfo protocol and keeps native playback derivatives', async () => {
  const transport = new Transport(); transport.responses.push({ query:{pages:[{title:'File:Example.webm', videoinfo:[{url:'https://upload.wikimedia.org/example.webm', mime:'video/webm', derivatives:[{src:'https://upload.wikimedia.org/small.webm', type:'video/webm', width:480}], timedtext:[{src:'https://commons.wikimedia.org/w/api.php?action=timedtext&title=File%3AExample.webm&lang=en&trackformat=vtt&origin=%2A', kind:'subtitles', srclang:'en', label:'English'}, {src:'https://evil.example/track.vtt', kind:'subtitles', srclang:'xx', label:'Bad'}]}]}]} });
  const result = await new MediaWiki(transport).mediaDetails(article(), 'File:Example.webm', true);
  assert.equal(transport.calls[0].params.get('prop'), 'videoinfo'); assert.match(transport.calls[0].params.get('viprop'), /derivatives/); assert.match(transport.calls[0].params.get('viprop'), /timedtext/); assert.equal(result.derivatives.length, 1);
  assert.equal(result.timedText.length, 1); assert.equal(result.timedText[0].srclang, 'en');
});
test('edit preview sends source as JSON to the pinned mobile-html transform without publishing', async () => {
  const transport = new Transport(); transport.responses.push({ raw:'<html><body><section>Preview</section></body></html>' });
  const source = "A '''preview''' & 日本語";
  await new MediaWiki(transport).previewEdit(article('Ada Lovelace'), source);
  assert.match(transport.calls[0].url, /transform\/wikitext\/to\/mobile-html\/Ada%20Lovelace$/);
  assert.equal(transport.calls[0].method, 'POST'); assert.deepEqual(JSON.parse(transport.calls[0].body), { wikitext:source });
  assert.equal(transport.calls.length, 1); assert.equal(transport.calls[0].url.includes('action=edit'), false);
});
test('revision pagination forwards the server token and core REST comparisons retain typed highlights', async () => {
  const transport = new Transport();
  transport.responses.push({query:{pages:[{revisions:[{revid:12,parentid:11,user:'Editor',timestamp:'2026-01-01',comment:'Fix'}]}]},continue:{rvcontinue:'token|12'}});
  transport.responses.push({query:{pages:[{revisions:[]}]}});
  transport.responses.push({diff:[{type:3,lineNumber:2,text:'A中😀B',highlightRanges:[{start:1,length:7,type:0}]}]});
  const api = new MediaWiki(transport), batch = await api.revisionPage(article()); await api.revisionPage(article(), batch.continuation);
  assert.equal(transport.calls[1].params.get('rvcontinue'),'token|12');
  const diff = await api.revisionDiff(article(),11,12); assert.match(transport.calls[2].url,/w\/rest.php\/v1\/revision\/11\/compare\/12$/);
  assert.deepEqual(diffSegments(diff[0]),[{text:'A',kind:'context'},{text:'中😀',kind:'add'},{text:'B',kind:'context'}]);
  assert.deepEqual(diffSegments({type:4,text:'moved',highlightRanges:[]}),[{text:'moved',kind:'remove'}]);
});
test('lists and memberships survive reopening; same title in different languages is distinct', async () => {
  const disk = new Disk(), library = new Library(disk, () => 1000); await library.open();
  await library.createList('Science', 'Reading'); await library.save(article(), 0); await library.save(article(), 1); await library.save(article('Earth', 'de'), 1);
  const reopened = new Library(disk); await reopened.open();
  assert.equal(reopened.saved(1).length, 2); assert.equal(reopened.saved(0).length, 1);
  await reopened.deleteList(1); assert.equal(reopened.saved(0).length, 1);
  await assert.rejects(reopened.deleteList(0)); await assert.rejects(reopened.renameList(0, 'Other', ''));
});
test('concurrent writes serialize without losing lists and default remains first', async () => {
  const disk = new Disk(), library = new Library(disk); await library.open();
  await Promise.all(['Zulu', 'alpha', 'École'].map(title => library.createList(title)));
  assert.deepEqual(library.lists().map(l => l.title), ['Saved', 'alpha', 'École', 'Zulu']);
  assert.deepEqual(library.lists(1).map(l => l.title), ['Saved', 'Zulu', 'École', 'alpha']);
});
test('failed durable write does not mutate visible state and following writes recover', async () => {
  const disk = new Disk(), library = new Library(disk); await library.open(); disk.fail = true;
  await assert.rejects(library.createList('Lost'), /disk full/); assert.equal(library.lists().length, 1);
  disk.fail = false; await library.createList('Kept'); assert.equal(library.lists()[1].title, 'Kept');
});
test('corrupt storage is surfaced and is never silently replaced', async () => {
  const disk = new Disk(); disk.value = '{"schema":99}';
  await assert.rejects(new Library(disk).open(), /recovery/); assert.equal(disk.value, '{"schema":99}');
});
test('history records the pinned Android sources for supported Explore cards',()=>{
  const { feedHistorySource, HistorySource } = load('History');
  assert.deepEqual(['featured','popular','news','onthisday','unknown'].map(feedHistorySource),[15,14,16,23,2]);
  assert.equal(HistorySource.AppShortcutRandom,20);
  assert.equal(HistorySource.AppShortcutContinueReading,21);
  assert.equal(HistorySource.Places,9);
  assert.equal(HistorySource.Category,36);
});

test('history filters literal punctuation and groups by local calendar day across years',()=>{
  const {historyGroups}=load('History');
  const rows=[{page:article('100%_Earth'),visited:new Date(2025,11,31,23,59).getTime()},
    {page:article('Cafe'),visited:new Date(2026,0,1,0,1).getTime()},
    {page:article('Moon'),visited:new Date(2026,0,1,12).getTime()}];
  const groups=historyGroups(rows,'');assert.equal(groups.length,2);assert.equal(groups[0].key,'2026-1-1');assert.deepEqual(groups[0].entries.map(x=>x.page.title),['Moon','Cafe']);
  assert.deepEqual(historyGroups(rows,'%_')[0].entries.map(x=>x.page.title),['100%_Earth']);
  assert.equal(historyGroups(rows,' CAFÉ ')[0].entries[0].page.title,'Cafe');assert.deepEqual(historyGroups(rows,'missing'),[]);
  assert.equal(rows[0].page.title,'100%_Earth');
});
test('article display title survives a history restart and is searchable without changing article identity', async () => {
  const transport = new Transport();
  transport.responses = [
    { raw: '<html><head><title>Canonical title</title></head><body><p>Article</p></body></html>' },
    { titles: { canonical: 'Canonical title', display: '<i>Displayed &amp; searchable title</i>' } },
    { items: [] },
  ];
  const document = await new MediaWiki(transport).article({ title: 'Canonical title', language: 'en' });
  const storage = new Disk();
  const library = new Library(storage);
  await library.open();
  await library.recordVisit(document.page);
  const restored = new Library(storage);
  await restored.open();
  const { historyGroups, historyTitle } = load('History');
  const entry = historyGroups(restored.history(), 'Displayed & searchable')[0].entries[0];
  assert.equal(historyTitle(entry.page), 'Displayed & searchable title');
  assert.equal(entry.page.title, 'Canonical title');
  assert.deepEqual(historyGroups(restored.history(), 'canonical'), []);
});
test('history selection deletion persists independently of saved articles and undo retains a newer revisit',async()=>{
  const disk=new Disk();let now=1;const library=new Library(disk,()=>now);await library.open();await library.save(article('Earth'));
  await library.recordVisit(article('Earth'));await library.readingPosition(article('Earth'),120);await library.addReadingTime(article('Earth'),45);
  now=2;await library.recordVisit(article('Moon'));
  const removed=await library.removeHistory(['en:Earth']);assert.equal(library.history().length,1);assert.equal(library.snapshot().saved.length,1);
  const reopened=new Library(disk,()=>now);await reopened.open();assert.equal(reopened.history()[0].page.title,'Moon');
  await reopened.restoreHistory(removed);assert.equal(reopened.history()[1].scrollY,120);assert.equal(reopened.history()[1].timeSpentSec,45);
  await reopened.removeHistory(['en:Earth']);now=3;await reopened.recordVisit(article('Earth'));await reopened.restoreHistory(removed);
  assert.deepEqual(reopened.history().map(x=>x.page.title),['Earth','Moon']);assert.equal(reopened.history()[0].visited,3);
  disk.fail=true;await assert.rejects(reopened.removeHistory(['en:Moon']),/disk full/);assert.equal(reopened.history().length,2);
});
test('PageImage reading time survives individual deletion and upgrade but clears with all history',async()=>{
  const disk=new Disk();let now=1;const library=new Library(disk,()=>now);await library.open();await library.recordVisit(article('Earth'));await library.addReadingTime(article('Earth'),45);
  const legacy=JSON.parse(disk.value);delete legacy.pageReadingSeconds;disk.value=JSON.stringify(legacy);
  const upgraded=new Library(disk,()=>++now);await upgraded.open();await upgraded.removeHistory(['en:Earth']);await upgraded.addReadingTime(article('Earth'),15);
  const reopened=new Library(disk,()=>++now);await reopened.open();await reopened.recordVisit(article('Earth'));assert.equal(reopened.history()[0].timeSpentSec,60);
  await reopened.recordVisit({...article('Earth'),language:'de'});assert.equal(reopened.history()[0].timeSpentSec,0);
  await reopened.clearHistory();await reopened.addReadingTime(article('Earth'),10);await reopened.recordVisit(article('Earth'));assert.equal(reopened.history()[0].timeSpentSec,0);
});
test('history retains all visits across years while latest projection and undo remain stable',async()=>{
  const disk=new Disk();let now=Date.parse('2025-12-31T10:00:00Z');const library=new Library(disk,()=>now);await library.open();
  await library.recordVisit(article('Earth'),1);await library.addReadingTime(article('Earth'),60);
  now=Date.parse('2026-01-01T10:00:00Z');await library.recordVisit(article('Earth'),4);await library.addReadingTime(article('Earth'),30);
  await library.recordVisit({...article('Earth'),description:'refreshed'},2,now);
  assert.equal(library.snapshot().history.length,2);assert.equal(library.history().length,1);assert.equal(library.history()[0].source,4);
  assert.equal(library.history()[0].page.description,'refreshed');
  const reopened=new Library(disk,()=>now);await reopened.open();
  const removed=await reopened.removeHistory(['en:Earth']);assert.equal(removed.length,2);assert.equal(reopened.history().length,0);
  now+=86400000;await reopened.recordVisit(article('Earth'),11);await reopened.addReadingTime(article('Earth'),30);
  await reopened.restoreHistory(removed);await reopened.restoreHistory(removed);
  assert.equal(reopened.snapshot().history.length,3);assert.equal(reopened.history().length,1);assert.equal(reopened.history()[0].visited,now);assert.equal(reopened.history()[0].timeSpentSec,120);
  disk.fail=true;await assert.rejects(reopened.recordVisit(article('Moon'),1),/disk full/);assert.equal(reopened.snapshot().history.length,3);
});
test('annual statistics count language/article identities once and use local reading patterns',()=>{
  const {buildYearInReviewModel}=load('YearInReview');const oldTZ=process.env.TZ;process.env.TZ='Asia/Shanghai';
  try{
    const timestamp=Date.parse('2025-01-31T23:30:00Z');
    const history=[{lang:'en',namespace:'0',apiTitle:'Earth',timestamp,timeSpentSec:120},
      {lang:'en',namespace:'0',apiTitle:'Earth',timestamp:timestamp+1000,timeSpentSec:120},
      {lang:'de',namespace:'0',apiTitle:'Earth',timestamp:timestamp+2000,timeSpentSec:60},
      {lang:'en',namespace:'0',apiTitle:'Later',timestamp:Date.parse('2026-01-01T00:00:00Z'),timeSpentSec:600}];
    const model=buildYearInReviewModel({history,savedTitles:[]},[],2025);
    assert.equal(model.localReadingArticlesCount,2);assert.equal(model.totalReadingTimeMinutes,3);
    assert.equal(model.favoriteHour,7);assert.equal(model.favoriteDay,6);assert.equal(model.favoriteMonth,2);
    assert.deepEqual(model.localTopVisitedArticles,[{title:'Earth',visitCount:3}]);
  }finally{if(oldTZ===undefined)delete process.env.TZ;else process.env.TZ=oldTZ;}
});
test('history de-duplicates article identity and updates recency across restart', async () => {
  const disk = new Disk(), library = new Library(disk); await library.open();
  await library.recordVisit(article('Moon')); await library.recordVisit(article()); await library.recordVisit(article('Moon'));
  assert.deepEqual(library.history().map(h => h.page.title), ['Moon', 'Earth']);
  await library.clearHistory(); const reopened = new Library(disk); await reopened.open(); assert.equal(reopened.history().length, 0);
});
test('draft retains base revision and content until explicitly removed', async () => {
  const disk = new Disk(), library = new Library(disk); await library.open();
  await library.saveDraft({ page: article(), text: '== New ==', summary: 'Summary', baseRevision: 10, modified: 1 });
  const reopened = new Library(disk); await reopened.open(); assert.equal(reopened.snapshot().drafts[0].baseRevision, 10);
  await reopened.removeDraft(article()); assert.equal(reopened.snapshot().drafts.length, 0);
});
test('caller snapshots cannot mutate persisted library state', async () => {
  const library = new Library(new Disk()); await library.open(); const view = library.snapshot(); view.lists[0].title = 'Changed';
  assert.equal(library.lists()[0].title, 'Saved');
});
test('language and article keys reject traversal and preserve underscores as spaces', () => {
  assert.equal(pageKey(article('Solar_system')), 'en:Solar system');
  assert.throws(() => validLanguage('../en')); assert.throws(() => pageKey(article('')));
});
test('search uses Android prefix/full-text protocol, removes duplicates and preserves pagination', async () => {
  const transport = new Transport();
  transport.responses = [{ query: { pages: [{ pageid: 1, title: 'Earth', index: 0 }] } }, { query: { pages: [{ pageid: 1, title: 'Earth' }, { pageid: 2, title: 'Earth science' }] }, continue: { gsroffset: 20 } }];
  const result = await new MediaWiki(transport).search('Earth', 'en');
  assert.deepEqual(result.pages.map(p => p.title), ['Earth', 'Earth science']); assert.equal(result.continuation, 20);
  assert.equal(transport.calls[0].params.get('generator'), 'prefixsearch'); assert.equal(transport.calls[1].params.get('generator'), 'search');
  assert.equal(transport.calls[1].params.get('gsrwhat'), 'text'); assert.equal(transport.calls[1].params.get('gsroffset'), '0');
});
test('subsequent search pages do not repeat prefix request or local suggestions', async () => {
  const transport = new Transport(); transport.responses = [{ query: { pages: [] } }];
  const result = await new MediaWiki(transport).search('Earth', 'en', 40, [article()]);
  assert.equal(transport.calls.length, 1); assert.equal(transport.calls[0].params.get('gsroffset'), '40'); assert.deepEqual(result.pages, []); assert.equal(result.continuation, null);
});
test('HTTP and API errors are errors, never successful empty responses', async () => {
  const transport = new Transport(), api = new MediaWiki(transport);
  transport.responses = [{ status: 503, body: {} }, { error: { code: 'maxlag', info: 'Retry later' } }];
  await assert.rejects(api.random('en'), /503/); await assert.rejects(api.random('en'), /maxlag/);
});

test('empty searches count each preferred language with prefix then full text, preserving source order',async()=>{
  const transport=new Transport();transport.responses=[{query:{pages:[]}},{query:{pages:[]}},{query:{pages:[{title:'Deutsch',pageid:3}]}},{query:{pages:[]}},{query:{pages:[{title:'Français',pageid:4},{title:'Français bis',pageid:5}]}}];
  const batch=await new MediaWiki(transport).search('ambiguous','en',null,[],['en','de','fr']);
  assert.deepEqual(batch.languageCounts,[{language:'en',count:0},{language:'de',count:1},{language:'fr',count:2}]);
  assert.equal(transport.calls.length,5);assert.match(transport.calls[2].url,/de.wikipedia/);assert.equal(transport.calls[4].params.get('generator'),'search');assert.equal(transport.calls[4].params.has('gsroffset'),false);
});
test('language fallback waits until exhaustion and preserves network failures',async()=>{
  const transport=new Transport();transport.responses=[{query:{pages:[]}},{query:{pages:[]},continue:{gsroffset:20}}];
  const api=new MediaWiki(transport);const batch=await api.search('x','en',null,[],['en','de']);assert.deepEqual(batch.languageCounts,[]);assert.equal(transport.calls.length,2);
  transport.responses=[{query:{pages:[]}},{query:{pages:[]}},{status:503,body:{}}];await assert.rejects(api.search('x','en',null,[],['en','de']),/503/);
});
test('Places drops local and non-coordinate hits before deciding whether to request full text',async()=>{
  const transport=new Transport(),coordinate={lat:52.2,lon:-2.2,primary:true,globe:'earth'};
  transport.responses=[{query:{pages:Array.from({length:20},(_,i)=>({title:'No coordinate '+i,pageid:i}))}},{query:{pages:[{pageid:30,title:'Worcester',coordinates:[coordinate]},{pageid:31,title:'Null coordinate',coordinates:null},{pageid:32,title:'No location'}]}}];
  const batch=await new MediaWiki(transport).search('Worcester','en',null,[article('Local')],[],true);
  assert.deepEqual(batch.pages.map(p=>p.title),['Worcester']);assert.deepEqual(batch.pages[0].coordinates,[coordinate]);assert.equal(transport.calls.length,2);
});
test('preferred languages persist ordered, normalize codes and retain the primary language',async()=>{
  const disk=new Disk(),library=new Library(disk);await library.open();const settings=library.snapshot().settings;
  await library.settings({...settings,language:' DE ',appLanguages:['en','de','fr','fr']});const reopened=new Library(disk);await reopened.open();assert.deepEqual(reopened.snapshot().settings.appLanguages,['de','en','fr']);assert.equal(reopened.snapshot().settings.language,'de');
  await assert.rejects(reopened.settings({...settings,appLanguages:[]}),/at least one/);await assert.rejects(reopened.settings({...settings,appLanguages:['invalid language']}),/Invalid/);assert.deepEqual(reopened.snapshot().settings.appLanguages,['de','en','fr']);
});
test('article redirect identity and revision come from server result', async () => {
  const transport = new Transport(); transport.responses = [{ raw: '<html about="//en.wikipedia.org/wiki/Special:Redirect/revision/42"><head><meta property="mw:pageId" content="2"><title>Earth</title></head><body><p>Planet</p><h2 id="History">History</h2></body></html>' }, { titles: { canonical: 'Earth', display: 'Earth' }, description: 'Third planet', thumbnail: { source: 'https://upload.wikimedia.org/earth.png', width: 320, height: 320 } }, { revision: '42', items: [] }];
  const result = await new MediaWiki(transport).article({ title: 'Terra', language: 'en' });
  assert.equal(result.page.title, 'Earth'); assert.equal(result.page.revision, 42); assert.ok(transport.calls[0].url.endsWith('/page/mobile-html/Terra')); assert.equal(result.sections[0].anchor, 'History'); assert.equal(result.format, 'mobile-html');
  assert.equal(result.page.description, 'Third planet'); assert.equal(result.summary.thumbnail.width, 320); assert.ok(transport.calls[2].url.endsWith('/page/media-list/Earth/42'));
});
test('reader retains service coordinates for opening Places after a cold document restore',async()=>{
 const transport=new Transport();const point={lat:51.5007,lon:-.1245};transport.responses=[{raw:'<html><head><title>Big Ben</title></head><body><p>Clock tower</p></body></html>'},{titles:{canonical:'Big Ben'},coordinates:point},{items:[]}];
 const document=await new MediaWiki(transport).article({title:'Big Ben',language:'en'}),restored=JSON.parse(JSON.stringify(document));assert.deepEqual(restored.page.coordinates,[point]);assert.deepEqual(restored.summary.coordinates,point);
});
test('media list retains captions and gallery flags; image details expose attribution and license', async () => {
  const transport = new Transport(), api = new MediaWiki(transport);
  transport.responses = [{ items: [{ title: 'File:Earth.png', type: 'image', caption: { text: 'Earth from space' }, showInGallery: true, srcset: [{ scale: '1x', src: '//upload.wikimedia.org/earth.png' }], section_id: 2 }] }, { query: { pages: [{ title: 'File:Earth.png', imageinfo: [{ url: 'https://upload.wikimedia.org/earth.png', descriptionurl: 'https://commons.wikimedia.org/wiki/File:Earth.png', width: 2000, height: 1000, mime: 'image/png', extmetadata: { Artist: { value: '<a>Photographer</a>' }, LicenseShortName: { value: 'CC BY-SA 4.0' }, LicenseUrl: { value: 'https://creativecommons.org/licenses/by-sa/4.0/' }, AttributionRequired: { value: 'true' } } }] }] } }];
  const media = await api.mediaList(article(), 10); assert.equal(media[0].caption, 'Earth from space'); assert.equal(media[0].section, 2);
  const details = await api.mediaDetails(article(), media[0].title); assert.equal(details.artist, 'Photographer'); assert.equal(details.license, 'CC BY-SA 4.0'); assert.equal(details.attributionRequired, true);
  assert.equal(transport.calls[1].params.get('iiprop'), 'url|mime|size|sha1|extmetadata');
});
test('login gets token then posts password only in the request body', async () => {
  const transport = new Transport(); transport.responses = [{ query: { tokens: { logintoken: 'TOKEN' } } }, { clientlogin: { status: 'PASS', username: 'Example' } }];
  const result = await new MediaWiki(transport).login('en', 'Example', 'not-a-real-password');
  assert.equal(result.status, 'PASS'); assert.equal(transport.calls[1].method, 'POST');
  assert.ok(!transport.calls[1].url.includes('password')); assert.equal(transport.calls[1].params.get('logintoken'), 'TOKEN');
});

test('login selects TOTP once and continues using the same login token',async()=>{
  const transport=new Transport();transport.responses=[{query:{tokens:{logintoken:'TOKEN'}}},{clientlogin:{status:'UI',requests:[{id:'Example\\TwoFactorModuleSelectAuthenticationRequest'}]}},{clientlogin:{status:'UI',requests:[{id:'Example\\TOTPAuthenticationRequest'}]}}];
  const api=new MediaWiki(transport),first=await api.authenticate('en',{username:'Example',password:'local-only'});assert.equal(first.challenge.kind,'totp');assert.equal(transport.calls[2].params.get('newModule'),'totp');assert.equal(transport.calls[2].params.get('logincontinue'),'1');
  transport.responses=[{clientlogin:{status:'PASS',username:'Example'}}];assert.equal((await api.authenticate('en',{username:'Example',password:'',kind:'totp',token:first.token,code:' 123456 '})).status,'PASS');assert.equal(transport.calls[3].params.get('OATHToken'),'123456');assert.equal(transport.calls[3].params.get('logintoken'),'TOKEN');assert.equal(transport.calls.length,4);
});
test('email code and login token remain separate fields, with no fresh token request',async()=>{
  const transport=new Transport();transport.responses=[{clientlogin:{status:'PASS',username:'Example'}}];await new MediaWiki(transport).authenticate('en',{username:'Example',password:'',kind:'email',token:'LOGIN',code:'EMAIL'});
  assert.equal(transport.calls[0].params.get('token'),'EMAIL');assert.equal(transport.calls[0].params.get('logintoken'),'LOGIN');assert.equal(transport.calls[0].params.has('OATHToken'),false);
});
test('password reset retries initial credentials with retype as pinned Android does',async()=>{
  const transport=new Transport();transport.responses=[{clientlogin:{status:'PASS',username:'Example'}}];const api=new MediaWiki(transport);
  await assert.rejects(api.authenticate('en',{username:'Example',password:'a',retype:'b',token:'LOGIN',kind:'password-reset'}),/do not match/);assert.equal(transport.calls.length,0);
  await api.authenticate('en',{username:'Example',password:'new-local',retype:'new-local',token:'LOGIN',kind:'password-reset'});assert.equal(transport.calls[0].params.get('retype'),'new-local');assert.equal(transport.calls[0].params.has('logincontinue'),false);
});
test('failed login queries auth manager and preserves the CAPTCHA retry token without treating password fields as reset',async()=>{
  const transport=new Transport();transport.responses=[{query:{tokens:{logintoken:'LOGIN'}}},{clientlogin:{status:'FAIL',message:'<b>Try again</b>'}},{query:{authmanagerinfo:{requests:[{id:'MediaWiki\\Auth\\PasswordAuthenticationRequest'},{id:'Captcha',fields:{captchaId:{value:'id & 1'},captchaWord:{label:'Enter <b>characters</b>'}}}]}}}];
  const api=new MediaWiki(transport),result=await api.authenticate('en',{username:'Example',password:'wrong'});assert.equal(result.challenge.kind,'captcha');assert.equal(result.message,'Try again');assert.match(result.challenge.imageUrl,/wpCaptchaId=id%20%26%201$/);
  transport.responses=[{clientlogin:{status:'PASS',username:'Example'}}];await api.authenticate('en',{username:'Example',password:'correct',token:result.token,kind:'captcha',captchaId:result.challenge.captchaId,captchaWord:'words'});assert.equal(transport.calls[3].params.get('captchaWord'),'words');assert.equal(transport.calls[3].params.has('logincontinue'),false);
});
test('registration obtains a distinct token and submits exact Android creation fields',async()=>{
  const transport=new Transport(),api=new MediaWiki(transport);
  transport.responses=[{query:{tokens:{createaccounttoken:'CREATE'},authmanagerinfo:{requests:[{id:'PasswordAuthenticationRequest'}]}}},{createaccount:{status:'PASS',username:'New User'}}];
  const info=await api.registrationInfo('en');assert.equal(info.token,'CREATE');assert.equal(info.challenge.kind,'none');
  assert.equal(await api.register('en',{username:' New User ',password:'a valid secret',retype:'a valid secret',email:' person@example.test ',token:info.token}),'New User');
  assert.equal(transport.calls[0].params.get('meta'),'authmanagerinfo|tokens');assert.equal(transport.calls[1].params.get('createtoken'),'CREATE');assert.equal(transport.calls[1].params.get('email'),'person@example.test');assert.equal(transport.calls[1].params.has('logintoken'),false);
});
test('Echo model keeps wiki-qualified identities, safe links and the complete Android mentions group',()=>{
  const {notificationItem,mergeNotifications,filterNotifications}=load('Notifications');
  const first=notificationItem({id:1,wiki:'enwiki',category:'mention-success',timestamp:{utciso8601:'2026-12-10T10:00:00Z'},'*':{header:'<b>Ada</b> mentioned you',body:'<script>bad()</script>Hi',links:{primary:false,secondary:[{url:'//en.wikipedia.org/wiki/Earth',label:'<i>Earth</i>'},{url:'javascript:bad()',label:'Unsafe'}]}}});
  assert.equal(first.links.length,1);assert.equal(first.links[0].url,'https://en.wikipedia.org/wiki/Earth');assert.equal(first.header,'Ada mentioned you');
  const second={...first,wiki:'dewiki',category:'edit-user-talk',timestamp:'2026-12-10T11:00:00Z'};
  const merged=mergeNotifications([first,second],[{...first,read:true}]);assert.equal(merged.length,2);assert.equal(merged[0].wiki,'dewiki');assert.equal(filterNotifications(merged,'earth',true,true).length,1);
  for(const category of ['mention','mention-failure','edit-user-talk','emailuser','user-rights','reverted'])assert.equal(filterNotifications([{...first,category}],'',false,true).length,1);
  assert.equal(filterNotifications([{...first,category:'edit-thank'}],'',false,true).length,0);assert.throws(()=>notificationItem({id:'1|2'}),/identity/);
});
test('notification cache survives restart, isolates owners and languages, and persists server-confirmed read state',async()=>{
  const {NotificationCache}=load('NotificationCache'),{notificationItem}=load('Notifications');let saved='';const storage={read:async()=>saved,write:async text=>{saved=text;}};
  const cache=new NotificationCache(storage,()=>123);await cache.open();await cache.bind('Alice');
  const en=notificationItem({id:1,wiki:'enwiki'}),de=notificationItem({id:1,wiki:'dewiki'});
  await cache.put('Alice','en',{items:[en,de],continuation:'NEXT'},false);await cache.put('Alice','de',{items:[de],continuation:''},false);
  await cache.mark('Alice',['enwiki:1'],true);const restarted=new NotificationCache(storage);await restarted.open();assert.equal(restarted.owner(),'Alice');assert.equal(restarted.cached('en').items.find(x=>x.wiki==='enwiki').read,true);assert.equal(restarted.cached('de').items[0].read,false);assert.equal(restarted.cached('en').continuation,'NEXT');
  const snapshot=restarted.cached('en');snapshot.items[0].header='changed';assert.notEqual(restarted.cached('en').items[0].header,'changed');
  await restarted.bind('Bob');assert.equal(restarted.cached('en'),null);await assert.rejects(restarted.put('Alice','en',{items:[en],continuation:''},false),/account changed/);await assert.rejects(restarted.mark('Alice',['enwiki:1'],false),/account changed/);
  await restarted.put('Bob','en',{items:[en],continuation:''},false);await restarted.clear();const loggedOut=new NotificationCache(storage);await loggedOut.open();assert.equal(loggedOut.owner(),'');assert.equal(loggedOut.cached('en'),null);
});

test('notification filters preserve pinned category prefixes and selected-language exclusion rules',()=>{
  const {notificationItem,filterNotifications}=load('Notifications');const items=[notificationItem({id:1,wiki:'enwiki',category:'mention-success'}),notificationItem({id:2,wiki:'dewiki',category:'edit-thank'}),notificationItem({id:3,wiki:'commonswiki',category:'system'}),notificationItem({id:4,wiki:'frwiki',category:'future-category'})];
  const filters={wikis:['en','de','commons','wikidata'],excludedWikis:[],excludedTypes:[]};assert.equal(filterNotifications(items,'',false,false,filters).length,4);
  filters.excludedTypes=['mention'];assert.deepEqual(filterNotifications(items,'',false,false,filters).map(x=>x.id),['2','3','4']);
  filters.excludedWikis=['de'];assert.deepEqual(filterNotifications(items,'',false,false,filters).map(x=>x.id),['3']);
  filters.excludedTypes=[];assert.deepEqual(filterNotifications(items,'',false,true,filters).map(x=>x.id),['1']);
});

test('categories omit hidden categories and preserve category/member continuation and namespace',async()=>{
 const transport=new Transport(),api=new MediaWiki(transport);transport.responses=[{query:{pages:[{pageid:9,title:'Category:Science',ns:14}]},continue:{gclcontinue:'PARENT'}},{query:{pages:[{pageid:10,title:'Category:Mathematics',ns:14}]},continue:{gcmcontinue:'NEXT'}},{query:{pages:[{pageid:11,title:'Earth',ns:0,description:'Planet'}]}}];
 const parents=await api.categories({language:'en',title:'Earth'});assert.equal(parents.continuation,'PARENT');assert.equal(parents.pages[0].namespace,14);assert.equal(transport.calls[0].params.get('gclshow'),'!hidden');assert.equal(transport.calls[0].params.get('generator'),'categories');
 const sub=await api.categoryMembers(parents.pages[0],true,'PREVIOUS');assert.equal(sub.continuation,'NEXT');assert.equal(transport.calls[1].params.get('gcmtype'),'subcat');assert.equal(transport.calls[1].params.get('gcmcontinue'),'PREVIOUS');assert.equal(transport.calls[1].params.get('gcmlimit'),'30');
 const pages=await api.categoryMembers(parents.pages[0],false,'NEXT',10);assert.equal(pages.pages[0].description,'Planet');assert.equal(transport.calls[2].params.get('gcmtype'),'page');assert.equal(pages.continuation,'');await assert.rejects(api.categoryMembers(parents.pages[0],false,'',0),/page size/);
});

test('notification offline fallback can distinguish network failures from rejected authentication and malformed data',async()=>{
  const {WikiNetworkError}=load('MediaWiki');const api=new MediaWiki({request:async()=>{throw new Error('offline');}});await assert.rejects(api.user('en'),error=>error instanceof WikiNetworkError);
  const rejected=new MediaWiki({request:async()=>({status:200,body:JSON.stringify({error:{code:'notloggedin',info:'Session expired'}})})});await assert.rejects(rejected.user('en'),error=>!(error instanceof WikiNetworkError)&&/notloggedin/.test(error.message));
  const malformed=new MediaWiki({request:async()=>({status:200,body:'invalid'})});await assert.rejects(malformed.user('en'),error=>!(error instanceof WikiNetworkError));
});

test('Echo continuation and read/unread mutations preserve the server wiki and require confirmation',async()=>{
  const transport=new Transport(),api=new MediaWiki(transport);
  transport.responses=[{query:{notifications:{list:[{id:3,wiki:'enwiki'}],continue:'NEXT'}}},{query:{tokens:{csrftoken:'CSRF'}}},{query:{echomarkread:{result:'success'}}}];
  const batch=await api.notifications('en','PREVIOUS');assert.equal(batch.continuation,'NEXT');assert.equal(transport.calls[0].params.get('notcontinue'),'PREVIOUS');assert.equal(transport.calls[0].params.get('assert'),'user');
  await api.markNotifications('en',['3'],false,'enwiki');assert.equal(transport.calls[2].params.get('unreadlist'),'3');assert.equal(transport.calls[2].params.get('wikis'),'enwiki');assert.equal(transport.calls[2].params.has('list'),false);
  await assert.rejects(api.markNotifications('en',[],true),/1 and 50/);await assert.rejects(api.markNotifications('en',['3|4'],true),/1 and 50/);
  transport.responses=[{query:{tokens:{csrftoken:'CSRF'}}},{query:{echomarkread:{result:'success',errors:{dewiki:{code:'notloggedin'}}}}}];await assert.rejects(api.markNotifications('en',['3'],true,'dewiki'),/not confirmed/);
});
test('embedded hCaptcha loads Wikimedia endpoints and expires tokens without credential URLs or logs',()=>{
  const {hcaptchaHtml,captchaResult}=load('HCaptcha'),html=hcaptchaHtml('en',true),script=/<script>([\s\S]*?)<\/script>/.exec(html)[1];let loaded,configuration,executed;
  const status={},window={},document={getElementById:()=>status,createElement:()=>({}),head:{appendChild:s=>loaded=s}},hcaptcha={render:(id,config)=>{configuration=config;return 23;},execute:id=>executed=id};
  new Function('window','document','hcaptcha',script)(window,document,hcaptcha);const url=new URL(loaded.src);
  assert.equal(url.hostname,'assets-hcaptcha.wikimedia.org');assert.equal(url.searchParams.get('host'),'meta.wikimedia.org');assert.equal(url.searchParams.get('sentry'),'false');assert.equal(url.searchParams.has('password'),false);
  window.wikiCaptchaLoaded();assert.equal(executed,23);assert.equal(configuration.theme,'dark');assert.equal(configuration.sitekey,'e11698d6-51ca-4980-875c-72309c6678cc');
  configuration.callback('TEST-VERIFICATION');assert.equal(captchaResult(JSON.stringify(JSON.stringify(window.wikiCaptchaResult))).token,'TEST-VERIFICATION');
  configuration['expired-callback']();assert.equal(window.wikiCaptchaResult.token,'');assert.throws(()=>captchaResult(JSON.stringify(window.wikiCaptchaResult)),/expired/);
  configuration['error-callback']();assert.equal(window.wikiCaptchaResult.token,'');assert.throws(()=>captchaResult('null'),/unavailable/);assert.doesNotMatch(html,/console\./);
  const {registrationParameters}=load('Authentication');assert.equal(registrationParameters({username:'Example',password:'valid secret',retype:'valid secret',token:'CREATE',captchaWord:'TEST-VERIFICATION'}).captchaWord,'TEST-VERIFICATION');
});
test('SimpleCaptcha text challenge retains the real question and avoids a bogus image request',()=>{
  const {authChallenge}=load('Authentication');const challenge=authChallenge([{id:'CaptchaAuthenticationRequest',metadata:{type:'simple',mime:'text/plain'},fields:{captchaId:{value:'ID'},captchaInfo:{value:'18−6 ='},captchaWord:{label:'CAPTCHA'}}}],'http://127.0.0.1:18765');
  assert.equal(challenge.question,'18−6 =');assert.equal(challenge.imageUrl,'');assert.equal(challenge.kind,'captcha');
});
test('registration validates passwords before posting and returns server rejection text',async()=>{
  const transport=new Transport(),api=new MediaWiki(transport),value={username:'Test',password:'secret',retype:'different',token:'CREATE'};
  await assert.rejects(api.register('en',value),/do not match/);await assert.rejects(api.register('en',{...value,password:'test',retype:'test'}),/differ from username/);assert.equal(transport.calls.length,0);
  transport.responses=[{createaccount:{status:'FAIL',message:'<b>Name unavailable</b>'}}];await assert.rejects(api.register('en',{...value,retype:'secret'}),/^Error: Name unavailable$/);
});
test('username availability uses server cancreate and preserves block feedback',async()=>{
  const transport=new Transport(),api=new MediaWiki(transport);await assert.rejects(api.usernameAvailability('en',' '),/Enter a username/);assert.equal(transport.calls.length,0);
  transport.responses=[{query:{users:[{name:'Available',cancreate:true}]}},{query:{users:[{name:'Blocked',cancreate:false,cancreateerror:[{key:'blocked',html:'<b>Account creation is blocked</b>'}]}]}}];
  assert.equal((await api.usernameAvailability('en','Available')).available,true);assert.equal(transport.calls[0].params.get('usprop'),'groups|cancreate');assert.equal((await api.usernameAvailability('en','Blocked')).message,'Account creation is blocked');
});
test('hCaptcha detection follows the pinned provider field even with generic request identity',async()=>{
  const transport=new Transport();transport.responses=[{query:{tokens:{createaccounttoken:'CREATE'},authmanagerinfo:{requests:[{id:'CaptchaAuthenticationRequest',provider:'MediaWiki\\Extension\\ConfirmEdit\\HCaptchaAuthenticationRequest'}]}}}];
  assert.equal((await new MediaWiki(transport).registrationInfo('en')).challenge.kind,'hcaptcha');
});
test('registration preserves image CAPTCHA parameters and detects hCaptcha without supplying an answer',async()=>{
  const transport=new Transport(),api=new MediaWiki(transport);
  transport.responses=[{query:{tokens:{createaccounttoken:'CREATE'},authmanagerinfo:{requests:[{id:'PasswordAuthenticationRequest'},{id:'CaptchaAuthenticationRequest',fields:{captchaId:{value:'ABC'},captchaWord:{label:'Read image'}}}]}}},{createaccount:{status:'PASS',username:'Example'}}];
  const info=await api.registrationInfo('en');assert.equal(info.challenge.kind,'captcha');assert.equal(info.challenge.captchaId,'ABC');
  const value={username:'Example',password:'secret',retype:'secret',token:'CREATE',captchaId:'ABC'};await assert.rejects(api.register('en',value),/CAPTCHA response/);
  await api.register('en',{...value,captchaWord:'typed words'});assert.equal(transport.calls[1].params.get('captchaWord'),'typed words');
  transport.responses=[{query:{tokens:{createaccounttoken:'CREATE'},authmanagerinfo:{requests:[{id:'MediaWiki\\Extension\\ConfirmEdit\\HCaptchaAuthenticationRequest'}]}}}];assert.equal((await api.registrationInfo('en')).challenge.kind,'hcaptcha');
});
test('unknown MFA remains unsupported and module selection is bounded to one request',async()=>{
  const transport=new Transport();transport.responses=[{clientlogin:{status:'UI',requests:[{id:'Example\\TwoFactorModuleSelectAuthenticationRequest'}]}},{clientlogin:{status:'UI',requests:[{id:'Example\\TwoFactorModuleSelectAuthenticationRequest'}]}}];
  const result=await new MediaWiki(transport).authenticate('en',{username:'Example',password:'x',token:'LOGIN'});assert.equal(result.status,'UI');assert.equal(result.challenge.kind,'module');assert.equal(transport.calls.length,2);
  const {authChallenge}=load('Authentication');assert.equal(authChallenge([{id:'WebAuthnAuthenticationRequest'}],'https://en.wikipedia.org').kind,'unsupported');
});
test('edit conflict is surfaced and request includes original revision and user assertion', async () => {
  const transport = new Transport(); transport.responses = [{ query: { tokens: { csrftoken: 'CSRF' } } }, { error: { code: 'editconflict', info: 'Conflict' } }];
  // Native UI matches on EDIT_CONFLICT after MediaWiki maps the API error.code.
  await assert.rejects(new MediaWiki(transport).submitEdit(article(), 'text', 'summary', 10), /EDIT_CONFLICT/);
  assert.equal(transport.calls[1].params.get('baserevid'), '10'); assert.equal(transport.calls[1].params.get('assert'), 'user'); assert.equal(transport.calls[1].method, 'POST');
});

test('section editing uses server indexes, including zero, and retains independent whole-page/section drafts', async () => {
  const transport=new Transport(), api=new MediaWiki(transport);
  transport.responses=[{parse:{sections:[{index:'7',line:'History',anchor:'History',level:'2'},{index:'T-1',line:'Transclusion',anchor:'Other',level:'2'}]}}, {query:{pages:[{revisions:[{revid:42,timestamp:'2026-12-10',slots:{main:{content:'Lead only'}}}]}]}}];
  assert.deepEqual((await api.editSections(article())).map(s=>s.index),['7','T-1']);
  assert.equal((await api.editSource(article(),'0')).text,'Lead only');assert.equal(transport.calls.at(-1).params.get('rvsection'),'0');
  await assert.rejects(api.editSource(article(),'T-1'),/source page/);
  transport.responses=[{query:{tokens:{csrftoken:'CSRF'}}},{edit:{result:'Success',newrevid:43}}];
  await api.submitEdit(article(),'Lead replacement','Summary',42,'0');assert.equal(transport.calls.at(-1).params.get('section'),'0');assert.equal(transport.calls.at(-1).params.get('baserevid'),'42');
  const disk=new Disk(),library=new Library(disk);await library.open();
  for(const section of [undefined,'0','7']) await library.saveDraft({page:article(),section,text:section||'whole',baseRevision:42,summary:'',modified:1});
  const reopened=new Library(disk);await reopened.open();assert.equal(reopened.snapshot().drafts.length,3);
  await reopened.removeDraft(article(),'0');assert.deepEqual(reopened.snapshot().drafts.map(d=>d.section),[undefined,'7']);
});
test('description editability, validation and short-description template follow Android r/50566', () => {
  const {localDescription,descriptionEditable,validateDescription,updateShortDescription}=load('Descriptions');
  assert.equal(localDescription('en'),true);assert.equal(localDescription('test'),true);assert.equal(localDescription('de'),false);
  const summary={title:'Earth',displayTitle:'Earth',description:'Planet',extract:'',thumbnail:null,originalImage:null,timestamp:'',namespace:0,type:'standard',wikibaseItem:'Q2',descriptionSource:'central'};
  assert.equal(descriptionEditable('en',summary),true);
  assert.equal(descriptionEditable('de',summary),true);
  assert.equal(descriptionEditable('de',{...summary,descriptionSource:'local'}),false);
  assert.equal(descriptionEditable('de',{...summary,wikibaseItem:undefined}),false);
  assert.equal(descriptionEditable('en',{...summary,namespace:14}),false);
  assert.equal(validateDescription('', 'en').error,'Enter a description');
  assert.equal(validateDescription('x','en').error,'Use at least two characters');
  assert.equal(validateDescription('Planet.','en').error,'Do not end the description with punctuation');
  assert.equal(validateDescription('A planet','en').warning,'Descriptions usually begin without an article');
  assert.equal(validateDescription('planet Earth','en').warning,'English descriptions usually begin with an uppercase letter');
  assert.match(validateDescription('x'.repeat(91),'en').warning,/90 characters/);
  assert.equal(validateDescription('Third planet from the Sun','en').error,'');
  assert.equal(updateShortDescription('Lead text','Third planet'),'{{Short description|Third planet}}\nLead text');
  assert.equal(updateShortDescription('{{Short description|Old}}\nLead','New'),'{{Short description|New}}\nLead');
  assert.equal(updateShortDescription('{{Short description|1=Old|bot=no}}\nLead','New'),'{{Short description|1=New|bot=no}}\nLead');
});
test('loopback MediaWiki loads article summary from parse/query without PCS REST', async () => {
  const transport=new Transport(),api=new MediaWiki(transport,'http://127.0.0.1:18765');
  const lead='{{Short description|Third planet}}\nLead';
  transport.responses=[{parse:{title:'Earth',pageid:1,revid:9,text:'<p>Lead</p>'}},{query:{general:{rtl:false},pages:[{pageid:1,title:'Earth',ns:0,revisions:[{slots:{main:{content:lead}}}]}]}}];
  const doc=await api.article({language:'en',title:'Earth'});
  assert.equal(doc.page.title,'Earth');assert.equal(doc.summary.description,'Third planet');assert.equal(doc.summary.descriptionSource,'local');assert.equal(doc.format,'mobile-html');assert.deepEqual(doc.media,[]);
  assert.equal(transport.calls[0].params.get('action'),'parse');
  assert.equal(transport.calls[1].params.get('meta'),'siteinfo');
  assert.equal(doc.summary.contentDirection,'ltr');
});
test('English short description publishes section 0 with baserevid and retains drafts on failure', async () => {
  const {descriptionEditable}=load('Descriptions');
  const transport=new Transport(),api=new MediaWiki(transport);
  const summary={title:'Earth',displayTitle:'Earth',description:'Old planet',extract:'',thumbnail:null,originalImage:null,timestamp:'',namespace:0,type:'standard',descriptionSource:'local'};
  assert.equal(descriptionEditable('en',summary),true);
  const pageInfo=(content,errors=[])=>({query:{general:{lang:'en',wikiid:'enwiki'},pages:[{actions:{edit:errors},revisions:[{revid:10,slots:{main:{content}}}]}]}});
  transport.responses=[pageInfo('{{Short description|Old planet}}\nLead'),{query:{tokens:{csrftoken:'CSRF'}}},{edit:{result:'Success',newrevid:11,title:'Earth'}}];
  const outcome=await api.submitDescription(article('Earth'),'Third planet from the Sun','',summary);
  assert.equal(outcome.revision,11);
  assert.equal(transport.calls[0].params.get('intestactions'),'edit');
  assert.equal(transport.calls[0].params.get('intestactionsdetail'),'full');
  assert.equal(transport.calls[0].params.get('rvsection'),'0');
  assert.equal(transport.calls.at(-1).params.get('section'),'0');
  assert.equal(transport.calls.at(-1).params.get('baserevid'),'10');
  assert.match(transport.calls.at(-1).params.get('text'),/\{\{Short description\|Third planet from the Sun\}\}/);
  assert.match(transport.calls.at(-1).params.get('summary'),/^Updated short description$/);
  const editsBeforeFailure=transport.calls.filter(call=>call.params&&call.params.get('action')==='edit').length;
  transport.responses=[pageInfo('Lead',[{code:'protectedpage',info:'This page is protected'}])];
  await assert.rejects(api.submitDescription(article('Earth'),'New description','',summary),/protectedpage/);
  assert.equal(transport.calls.filter(call=>call.params&&call.params.get('action')==='edit').length,editsBeforeFailure);
  const disk=new Disk(),library=new Library(disk);await library.open();
  await library.saveDescriptionDraft({language:'en',title:'Earth',text:'Draft planet',original:'Old planet',comment:'',modified:1});
  const reopened=new Library(disk);await reopened.open();
  assert.equal(reopened.snapshot().descriptionDrafts[0].text,'Draft planet');
  await reopened.removeDescriptionDraft(article('Earth'));
  assert.deepEqual(reopened.snapshot().descriptionDrafts||[],[]);
});
test('non-English description edits use Wikidata CSRF and wbsetdescription', async () => {
  const transport=new Transport(),api=new MediaWiki(transport);
  const summary={title:'Erde',displayTitle:'Erde',description:'Planet',extract:'',thumbnail:null,originalImage:null,timestamp:'',namespace:0,type:'standard',wikibaseItem:'Q2',descriptionSource:'central'};
  const pageInfo={query:{general:{lang:'de',wikiid:'dewiki'},pages:[{actions:{edit:[]},revisions:[{revid:5,slots:{main:{content:'Lead'}}}]}]}};
  transport.responses=[pageInfo,{query:{tokens:{csrftoken:'WD-CSRF'}}},{success:1,entity:{lastrevid:99}}];
  const outcome=await api.submitDescription({language:'de',title:'Erde'},'Dritter Planet','Kommentar',summary);
  assert.equal(outcome.revision,99);
  assert.match(transport.calls[1].url,/wikidata\.org/);
  assert.match(transport.calls[2].url,/wikidata\.org/);
  assert.equal(transport.calls[2].params.get('action'),'wbsetdescription');
  assert.equal(transport.calls[2].params.get('site'),'dewiki');
  assert.equal(transport.calls[2].params.get('language'),'de');
  assert.equal(transport.calls[2].params.get('token'),'WD-CSRF');
});
test('Commons captions use Commons CSRF and wbsetlabel', async () => {
  const transport=new Transport(),api=new MediaWiki(transport);
  transport.responses=[{query:{tokens:{csrftoken:'COM-CSRF'}}},{success:1,entity:{lastrevid:44}}];
  const outcome=await api.submitCaption({language:'en',title:'File:Mona Lisa.jpg'},'Portrait of a woman','Caption note');
  assert.equal(outcome.revision,44);
  assert.match(transport.calls[0].url,/commons\.wikimedia\.org/);
  assert.match(transport.calls[1].url,/commons\.wikimedia\.org/);
  assert.equal(transport.calls[1].params.get('action'),'wbsetlabel');
  assert.equal(transport.calls[1].params.get('site'),'commonswiki');
  assert.equal(transport.calls[1].params.get('language'),'en');
  assert.equal(transport.calls[1].params.get('title'),'File:Mona Lisa.jpg');
  assert.equal(transport.calls[1].params.get('token'),'COM-CSRF');
  await assert.rejects(api.submitCaption({language:'en',title:'Earth'},'x'),/File page/);
  const {commonsCaptionEditable}=load('Descriptions');
  assert.equal(commonsCaptionEditable('File:A.png','https://commons.wikimedia.org/wiki/File:A.png'),true);
  assert.equal(commonsCaptionEditable('Earth','https://en.wikipedia.org/wiki/Earth'),false);
});
test('logout clears the local session after either a remote failure or success, matching original invokeOnCompletion', async () => {
  const transport = new Transport(), api = new MediaWiki(transport);
  transport.responses = [{ query: { tokens: { csrftoken: 'CSRF' } } }, { error: { code: 'badtoken' } }];
  await api.logout('en'); assert.equal(transport.cleared, true);
  transport.responses = [{ query: { tokens: { csrftoken: 'CSRF' } } }, {}]; await api.logout('en'); assert.equal(transport.cleared, true);
});
test('cookies respect host, domain, path, secure and expiry boundaries', () => {
  const jar = new CookieJar();
  jar.accept('https://en.wikipedia.org/w/api.php', 'session=one; Path=/w; Secure', 1000);
  assert.equal(jar.header('https://en.wikipedia.org/w/api.php', 1000), 'session=one');
  for (const url of ['https://de.wikipedia.org/w/api.php', 'https://en.wikipedia.org/wiki/Earth', 'https://en.wikipedia.org/wrong', 'http://en.wikipedia.org/w/api.php']) assert.equal(jar.header(url, 1000), '');
  jar.accept('https://en.wikipedia.org/w/api.php', 'shared=two; Domain=.wikipedia.org; Path=/; Max-Age=1', 1000);
  assert.equal(jar.header('https://de.wikipedia.org/', 1500), 'shared=two'); assert.equal(jar.header('https://de.wikipedia.org/', 2100), '');
  assert.equal(jar.header('https://evilwikipedia.org/', 1500), '');
});
test('cookies reject unrelated/public-suffix domains and expire deletions', () => {
  const jar = new CookieJar();
  jar.accept('https://en.wikipedia.org/', 'a=x; Domain=org'); jar.accept('https://en.wikipedia.org/', 'b=x; Domain=evil.org');
  assert.equal(jar.header('https://en.wikipedia.org/'), '');
  jar.accept('https://en.wikipedia.org/', 'a=x; Path=/'); jar.accept('https://en.wikipedia.org/', 'a=; Path=/; Max-Age=0');
  assert.equal(jar.header('https://en.wikipedia.org/'), '');
});
test('integration endpoints cannot redirect production API to an arbitrary host', () => {
  assert.throws(() => new MediaWiki(new Transport(), 'https://example.com'));
  assert.equal(new MediaWiki(new Transport()).origin('de'), 'https://de.wikipedia.org');
});
test('upstream language variants use parent wiki and legacy language aliases', () => {
  assert.equal(validLanguage('simple'), 'simple'); assert.equal(languageHost('zh-hant'), 'zh');
  assert.equal(languageHost('nb'), 'no'); assert.equal(languageHost('be-x-old'), 'be-tarask');
  assert.equal(languageHost('yue'), 'zh-yue'); assert.equal(languageHost('sr-el'), 'sr');
  assert.throws(() => validLanguage('madeup'));
});
test('pinned Android list recency modes differ from article recency modes', async () => {
  let now = 1; const library = new Library(new Disk(), () => now++); await library.open();
  await library.createList('First'); await library.createList('Second');
  assert.deepEqual(library.lists(2).map(l => l.title), ['Saved', 'Second', 'First']);
  assert.deepEqual(library.lists(3).map(l => l.title), ['Saved', 'First', 'Second']);
});
test('tabs retain back stacks across process restart and truncate forward entries on navigation', async () => {
  const disk = new Disk(), library = new Library(disk); await library.open();
  await library.navigatePage(article('Earth')); await library.navigatePage(article('Moon'));
  await library.moveTab(-1); assert.equal(library.currentPage().title, 'Earth');
  await library.navigatePage(article('Mars')); await assert.rejects(library.moveTab(1));
  await library.navigatePage(article('Jupiter'), true);
  const reopened = new Library(disk); await reopened.open(); assert.equal(reopened.snapshot().tabs.length, 2);
  await reopened.selectTab(1); assert.deepEqual(reopened.snapshot().tabs[0].stack.map(p => p.title), ['Earth', 'Mars']);
  await reopened.closeTab(1); assert.equal(reopened.currentPage().title, 'Jupiter');
});
test('upstream list title validation is exact after trimming, unlike accent-insensitive sorting', async () => {
  const library = new Library(new Disk()); await library.open();
  await library.createList('  Science  ', '  Notes  '); await library.createList('science');
  await assert.rejects(library.createList('Science'), /already exists/);
  assert.equal(library.lists().find(l => l.title === 'Science').description, 'Notes');
});

test('Android readingListsV1 import merges exact names, preserves namespaces and is atomic',async()=>{
 const disk=new Disk(),library=new Library(disk);await library.open();await library.createList('Science','Existing');
 const payload={readingListsV1:[{name:'Science',description:'Imported',pages:[{title:'User:Example',lang:'en',ns:2},{title:'User:Example',lang:'en',ns:2}]},{name:'science',pages:[{title:'Moon',lang:'en'}]}]};
 await library.importReadingLists(JSON.stringify(payload));assert.equal(library.lists().length,3);assert.equal(library.saved(1).length,1);assert.equal(library.saved(1)[0].page.namespace,2);assert.equal(library.lists().find(x=>x.id===1).description,'Existing');
 const exported=JSON.parse(exportReadingLists(library.snapshot(),[1,2]));assert.equal(exported.readingListsV1[0].pages[0].ns,2);assert.equal(exported.readingListsV1[1].pages[0].ns,0);
 const before=library.snapshot();payload.readingListsV1.push({name:'Bad',pages:[{title:'X',lang:'../escape',ns:0}]});await assert.rejects(library.importReadingLists(JSON.stringify(payload)));assert.deepEqual(library.snapshot(),before);
 const reopened=new Library(disk);await reopened.open();assert.deepEqual(reopened.snapshot(),before);
});
test('reading-list export uses Android API title underscores and imports back without duplicate membership',async()=>{
  const library=new Library(new Disk());await library.open();await library.save({...article('Ada Lovelace'),namespace:0});
  const text=exportReadingLists(library.snapshot(),[0]);assert.equal(JSON.parse(text).readingListsV1[0].pages[0].title,'Ada_Lovelace');
  await library.importReadingLists(text);assert.equal(library.snapshot().saved.length,1);assert.equal(library.snapshot().saved[0].page.title,'Ada Lovelace');
  const fresh=new Library(new Disk());await fresh.open();await fresh.importReadingLists(text);
  assert.equal(fresh.saved(0)[0].page.title,'Ada Lovelace');
  assert.equal(JSON.parse(exportReadingLists(fresh.snapshot(),[0])).readingListsV1[0].pages[0].title,'Ada_Lovelace');
});
test('large reading-list files merge repeated lists and cross-language membership without duplication',async()=>{
  const disk=new Disk(),library=new Library(disk);await library.open();
  const pages=Array.from({length:2000},(_,i)=>({title:'Migration_entry_'+i,lang:'en',ns:0}));
  const contents={readingListsV1:[{name:'Large',pages},{name:'Large',pages:[pages[0],{...pages[0],lang:'de'}]},{name:'Other',pages:[pages[0]]}]};
  await library.importReadingLists(JSON.stringify(contents));await library.importReadingLists(JSON.stringify(contents));
  assert.equal(library.lists().length,3);assert.equal(library.saved(1).length,2001);assert.equal(library.saved(2).length,1);
  const reopened=new Library(disk);await reopened.open();assert.deepEqual(reopened.snapshot(),library.snapshot());
  const before=library.snapshot();disk.fail=true;
  await assert.rejects(library.importReadingLists(JSON.stringify({readingListsV1:[{name:'Failed',pages}]})),/disk full/);
  assert.deepEqual(library.snapshot(),before);
});
test('bulk copy and move preserve offline references and journal remote deletions without duplicates',async()=>{
 const library=new Library(new Disk());await library.open();await library.createList('Other');await library.save(article('Earth'));await library.save(article('Moon'));await library.setOffline(article('Earth'),true);await library.enableReadingSync('Example','en');
 await library.syncMutation('Example',s=>{s.lists[0].remoteId=12;s.saved[0].remoteId=34;});
 const earth=load('WikiModel').pageKey(article('Earth')),moon=load('WikiModel').pageKey(article('Moon'));
 await library.bulkPages(0,[earth],1,false);assert.equal(library.saved(0).length,2);assert.equal(library.saved(1)[0].offline,true);assert.equal(library.saved(1)[0].remoteId,undefined);
 await library.bulkPages(0,[earth,moon],1,true);assert.equal(library.saved(0).length,0);assert.equal(library.saved(1).length,2);assert.deepEqual(library.snapshot().readingSync.deletedEntries,[{listId:12,entryId:34}]);
 const before=library.snapshot();await assert.rejects(library.bulkPages(1,['absent'],0,true));assert.deepEqual(library.snapshot(),before);await assert.rejects(library.bulkPages(1,[earth],1,true));
 await library.bulkPages(1,[earth,moon],-1,true);assert.equal(library.saved(1).length,0);
});
test('export refuses unresolved article namespaces and malformed imports',async()=>{
 const library=new Library(new Disk());await library.open();await library.save(article('Earth'));assert.throws(()=>exportReadingLists(library.snapshot(),[0]),/namespace/);
 for(const text of ['null','{}','{"readingListsV1":[null]}','{"readingListsV1":[{"name":"x","pages":[{"title":"A","lang":"en","ns":1.5}]}]}'])assert.throws(()=>parseReadingLists(text));
});


test('reading search matches Android global accent-insensitive lists and deduplicated language-specific articles',async()=>{
  const disk=new Disk(),library=new Library(disk);await library.open();
  await library.createList('Café notes','');await library.createList('Travel','');const first=1,second=2;
  await library.save(article('Café'),first);await library.save(article('Café'),second);await library.save(article('Café','fr'),second);
  await library.save(article('Other'),first);
  const found=library.searchReadingLists('  CAFE  ');
  assert.deepEqual(found.lists.map(x=>x.title),['Café notes']);
  assert.deepEqual(found.pages.map(pageKey),['en:Café','fr:Café']);
  assert.deepEqual(library.searchReadingLists('missing'),{lists:[],pages:[]});
  assert.equal(library.searchReadingLists('').pages.length,0);
  assert.equal(library.saved(first).length,2);
});
test('page/list sort directions match pinned Android and persist independently across restart',async()=>{
  const disk=new Disk();let now=10;const library=new Library(disk,()=>now++);await library.open();
  await library.createList('Zulu','');await library.createList('Alpha','');const first=1,second=2;
  await library.save(article('Zulu'),first);await library.save(article('Álpha'),first);
  assert.deepEqual(library.sortedSaved(first,0).map(x=>x.page.title),['Álpha','Zulu']);
  assert.deepEqual(library.sortedSaved(first,1).map(x=>x.page.title),['Zulu','Álpha']);
  assert.deepEqual(library.sortedSaved(first,2).map(x=>x.page.title),['Zulu','Álpha']);
  assert.deepEqual(library.sortedSaved(first,3).map(x=>x.page.title),['Álpha','Zulu']);
  await library.readingSort(1,false);await library.readingSort(3,true);
  const restarted=new Library(disk);await restarted.open();
  assert.equal(restarted.snapshot().readingListSort,1);assert.equal(restarted.snapshot().readingPageSort,3);
  assert.deepEqual(restarted.lists(1).map(x=>x.id),[0,first,second]);
  await assert.rejects(restarted.readingSort(4,true),/Invalid/);
  assert.equal(restarted.snapshot().readingPageSort,3);
});


test('article intents preserve mobile hosts, native scheme, Unicode anchors and language variants',()=>{
  const {articleLink}=load('ArticleLink');
  assert.deepEqual(articleLink('https://en.m.wikipedia.org/wiki/Ada_Lovelace#Early_life'),{page:{language:'en',title:'Ada Lovelace'},anchor:'Early_life'});
  assert.deepEqual(articleLink('wikipedia://fr.wikipedia.org/wiki/%C3%89cole#R%C3%A9f%C3%A9rences'),{page:{language:'fr',title:'École'},anchor:'Références'});
  assert.equal(articleLink('https://zh.wikipedia.org/zh-hant/%E5%9C%B0%E7%90%83').page.language,'zh-hant');
  assert.equal(articleLink('https://sr.wikipedia.org/wiki/Test?variant=sr-el').page.language,'sr-el');
  assert.equal(articleLink('https://en.wikipedia.org/w/index.php?title=Ada+Lovelace').page.title,'Ada Lovelace');
});
test('article intents reject arbitrary schemes, host spoofing, invalid encodings and mismatched variants',()=>{
  const {articleLink}=load('ArticleLink');
  for(const url of ['file:///data/private','javascript:alert(1)','https://en.wikipedia.org.evil.test/wiki/Ada','https://evil.test@en.wikipedia.org/wiki/Ada','https://en.wikipedia.org/wiki/Ada?variant=zh-hant','https://en.wikipedia.org/wiki/Ada?oldid=123','https://en.wikipedia.org/w/index.php?title=Ada&action=edit'])assert.equal(articleLink(url),null,url);
  assert.throws(()=>articleLink('https://en.wikipedia.org/wiki/%ZZ'));
  assert.throws(()=>articleLink('https://en.wikipedia.org/wiki/%00'));
});

test('onboarding completion survives cold starts without replaying on legacy libraries',async()=>{
  let value='';const storage={read:async()=>value,write:async next=>{value=next;}};
  const first=new Library(storage);await first.open();assert.equal(first.snapshot().onboardingComplete,false);
  const interrupted=new Library(storage);await interrupted.open();assert.equal(interrupted.snapshot().onboardingComplete,false);
  await first.completeOnboarding();const cold=new Library(storage);await cold.open();assert.equal(cold.snapshot().onboardingComplete,true);
  const legacy=JSON.parse(value);delete legacy.onboardingComplete;value=JSON.stringify(legacy);
  const upgraded=new Library(storage);await upgraded.open();assert.equal(upgraded.snapshot().onboardingComplete,true);
  assert.deepEqual(upgraded.snapshot().lists,legacy.lists);
});
test('failed onboarding persistence does not mark the introduction complete',async()=>{
  let value='',fail=false;const storage={read:async()=>value,write:async next=>{if(fail)throw new Error('disk full');value=next;}};
  const library=new Library(storage);await library.open();fail=true;
  await assert.rejects(()=>library.completeOnboarding(),/disk full/);assert.equal(library.snapshot().onboardingComplete,false);
  fail=false;await library.completeOnboarding();assert.equal(JSON.parse(value).onboardingComplete,true);
});

test('system and keyboard language suggestions preserve pinned aliases, Chinese variants and ordering',()=>{
 const {localeWikiLanguage,suggestedLanguages}=load('SuggestedLanguages');
 for(const [tag,code] of [['iw-IL','he'],['in_ID','id'],['ji','yi'],['yue-Hant-HK','zh-yue'],['zh','zh-hant'],['zh-Hans','zh-hans'],['zh-Hant-CN','zh-cn'],['zh-Hans-TW','zh-tw'],['en-Latn-US','en']])assert.equal(localeWikiLanguage(tag),code);
 assert.deepEqual(suggestedLanguages(['de-DE','en-US','de-AT'],['zh_CN','en_US','und'],'fr'),['de','en','zh-cn','zh-tw']);
 assert.deepEqual(suggestedLanguages([],[],'nonsupported'),['en']);
 assert.deepEqual(suggestedLanguages(['en','de','fr','es','ru','ja','it','pt'],['ar'],'en'),['en','de','fr','es','ru','ja','it','pt']);
});
test('device language initialization is one-time and never replaces selected or upgraded preferences',async()=>{
 let value='';const storage={read:async()=>value,write:async text=>{value=text;}};const l=new Library(storage);await l.open();
 await l.initialLanguages(['de','en','de']);assert.deepEqual(l.snapshot().settings.appLanguages,['de','en']);assert.equal(l.snapshot().settings.language,'de');
 await l.initialLanguages(['fr']);assert.equal(l.snapshot().settings.language,'de');
 const old=JSON.parse(value);delete old.onboardingComplete;delete old.settings.appLanguages;value=JSON.stringify(old);
 const legacy=new Library(storage);await legacy.open();await legacy.initialLanguages(['fr']);assert.equal(legacy.snapshot().settings.language,'de');
});


test('revision actions enforce identity, visible author and current rollback rights',()=>{
  const {canThank,canUndo,canRollback}=load('RevisionActions');
  const context={page:{language:'en',title:'Article'},revision:{revid:42,parentid:41,user:'Other',userid:2},latest:42,user:{id:1,name:'Me',anonymous:false,groups:[]},rights:['rollback'],watched:false};
  assert.equal(canThank(context),true);assert.equal(canUndo(context),true);assert.equal(canRollback(context),true);
  assert.equal(canThank({...context,revision:{...context.revision,user:'Me'}}),false);
  assert.equal(canThank({...context,revision:{...context.revision,userid:0,anon:true}}),false);
  assert.equal(canThank({...context,revision:{...context.revision,userhidden:true}}),false);
  assert.equal(canRollback({...context,latest:43}),false);assert.equal(canRollback({...context,rights:[]}),false);
  assert.equal(canUndo({...context,revision:{...context.revision,parentid:0}}),false);
  for(const predicate of [canThank,canUndo,canRollback])assert.equal(predicate({...context,user:{...context.user,anonymous:true}}),false);
});

test('revision mutation protocols preserve server errors, rollback token type and localized summaries',async()=>{
  const requests=[];let fail=false;
  const api=new MediaWiki({async request(url,method,body){
    const p=new URLSearchParams(method==='POST'?body:new URL(url).search);requests.push(p);
    if(p.get('meta')==='tokens')return {status:200,body:JSON.stringify({query:{tokens:p.get('type')==='rollback'?{rollbacktoken:'rollback-private'}:{csrftoken:'csrf-private'}}})};
    if(p.get('meta')==='allmessages')return {status:200,body:JSON.stringify({query:{allmessages:[{content:'Localized summary'}]}})};
    if(fail)return {status:200,body:JSON.stringify({error:{code:'undo-failure',info:'conflicting edit'}})};
    return {status:200,body:JSON.stringify(p.get('action')==='thank'?{result:{success:1}}:p.get('action')==='rollback'?{rollback:{revid:45,title:'A'}}:{edit:{result:'Success',newrevid:44,title:'A'}})};
  },async clearSession(){}});
  await api.thankRevision('en',42);assert.equal(requests.at(-1).get('assert'),'user');
  assert.equal((await api.undoRevision({language:'en',title:'A'},42,'Other','Reason',40)).revision,44);
  assert.equal(requests.at(-1).get('undoafter'),'40');assert.equal(requests.at(-1).get('summary'),'Localized summary Reason');
  assert.equal((await api.rollbackRevision({language:'en',title:'A'},'Other')).revision,45);
  assert.equal(requests.at(-1).get('token'),'rollback-private');assert.equal(requests.at(-1).get('user'),'Other');
  fail=true;await assert.rejects(api.undoRevision({language:'en',title:'A'},42,'Other',''),/conflicting edit/);
  await assert.rejects(api.thankRevision('en',0),/Invalid revision/);await assert.rejects(api.undoRevision({language:'en',title:'A'},42,'Other','',43),/Invalid undo/);
});


test('revision navigation requests the next real revision and retains article variant in shared links',async()=>{
 const {revisionUrl}=load('RevisionActions');
 assert.equal(revisionUrl({language:'zh-hant',title:'A & B'},42,41),'https://zh.wikipedia.org/w/index.php?title=A%20%26%20B&diff=42&oldid=41&variant=zh-hant');
 assert.throws(()=>revisionUrl({language:'en',title:'A'},42,-1),/Invalid revision/);
 let currentOnly=false;
 const api=new MediaWiki({async request(url){const p=new URL(url).searchParams;assert.equal(p.get('rvdir'),'newer');assert.equal(p.get('rvstartid'),'42');assert.equal(p.get('rvlimit'),'2');return {status:200,body:JSON.stringify({query:{pages:[{title:'A',revisions:currentOnly?[{revid:42}]:[{revid:42},{revid:47}]}]}})};},async clearSession(){}});
 assert.equal(await api.nextRevision({language:'en',title:'A'},42),47);currentOnly=true;assert.equal(await api.nextRevision({language:'en',title:'A'},42),42);
});

test('media download preserves original image and audio identity and validates file destinations',()=>{
  const image={url:'https://upload.wikimedia.org/original.gif',thumbnail:'https://upload.wikimedia.org/thumb.jpg',mime:'image/gif'};
  assert.deepEqual(mediaDownload(image,'File:Animated image.gif'),{url:image.url,filename:'Animated image.gif'});
  assert.equal(mediaDownload({...image,mime:'audio/ogg'},'File:Voice.ogg').url,image.url);
  assert.equal(mediaDownload(image,'File:../unsafe/name.gif').filename,'_unsafe_name.gif');
  assert.throws(()=>mediaDownload({...image,url:'file:///private/image.png'},'File:image.png'),/Unsupported/);
  assert.throws(()=>mediaDownload(image,'File:...'),/filename/);
});

const {featuredCandidates,FeaturedWidgetCache}=load('FeaturedWidget');
test('featured widget fallback honors heading and skips non-links, empty titles and malformed encoding',()=>{
 assert.deepEqual(featuredCandidates('<a href="/wiki/Navigation">nav</a><h2>Feature</h2><a href="/wiki/Empty"><img src="x"></a><a href="https://example.org">external</a><a href="/wiki/Featured_article#Early">Article</a><a href="/wiki/%zz">bad</a>'),['Featured article']);
});
test('featured widget cache refreshes hourly and across UTC dates, preserves same-language data on failure',async()=>{
 let raw='',now=Date.parse('2026-12-10T23:30:00Z'),calls=0;const storage={async read(){return raw;},async write(value){raw=value;}};
 const page={language:'en',title:'Original',pageId:1,revision:0,description:'',thumbnail:''};const fetch=async()=>{calls++;return page;};
 const widget=new FeaturedWidgetCache(storage,()=>now);await widget.load('en',fetch);await widget.load('en',fetch);assert.equal(calls,1);
 now+=31*60*1000;await widget.load('en',fetch);assert.equal(calls,2);now+=3600000;
 assert.equal((await widget.load('en',async()=>{throw new Error('Offline');})).stale,true);
 await assert.rejects(()=>widget.load('fr',async()=>{throw new Error('Offline');}),/Offline/);
 const restored=new FeaturedWidgetCache(storage,()=>now);assert.equal((await restored.load('en',async()=>{throw new Error('Offline');})).page.title,'Original');
});
test('featured widget explicit refresh bypasses freshness and damaged cache is replaced',async()=>{
 let raw='{broken',calls=0;const storage={async read(){return raw;},async write(value){raw=value;}};
 const page={language:'en',title:'Recovered',pageId:1,revision:0,description:'',thumbnail:''};
 const cache=new FeaturedWidgetCache(storage),fetch=async()=>{calls++;return page;};
 await cache.load('en',fetch);await cache.load('en',fetch,true);assert.equal(calls,2);
 assert.equal((await cache.load('en',async()=>{throw new Error('Disconnected');},true)).stale,true);
 assert.equal(JSON.parse(raw).page.title,'Recovered');
});

test('Places background tabs survive restart without switching the active article or adding visits',async()=>{
 const disk=new Disk(),library=new Library(disk);await library.open();await library.navigatePage(article('Earth'));const before=library.snapshot();await library.backgroundTab(article('Moon'));
 const restored=new Library(disk);await restored.open();assert.equal(restored.currentPage().title,'Earth');assert.equal(restored.snapshot().activeTab,before.activeTab);assert.equal(restored.snapshot().history.length,before.history.length);assert.equal(restored.snapshot().tabs[0].stack[0].title,'Moon');await restored.selectTab(restored.snapshot().tabs[0].id);assert.equal(restored.currentPage().title,'Moon');
});

test('saved articles load a newer network revision and only fall back on transport errors',async()=>{
 const {readArticle}=load('ArticleReader'),{WikiNetworkError}=load('MediaWiki');const old={page:{...article('Earth'),revision:1},html:'old'},latest={page:{...article('Earth'),revision:2},html:'new'};let reads=0;
 const cache={async document(){reads++;return old;}};
 assert.deepEqual(await readArticle(old.page,{async article(){return latest;}},cache),{document:latest,offline:false});assert.equal(reads,0);
 assert.deepEqual(await readArticle(old.page,{async article(){throw new WikiNetworkError('disconnected');}},cache),{document:old,offline:true});assert.equal(reads,1);
 for(const message of ['HTTP 404','Invalid HTML','Invalid JSON'])await assert.rejects(readArticle(old.page,{async article(){throw Error(message);}},cache),new RegExp(message));assert.equal(reads,1);
 await assert.rejects(readArticle(old.page,{async article(){throw new WikiNetworkError('disconnected');}},{async document(){return null;}}),/disconnected/);
});
test('article transport failures retain their network classification for offline fallback',async()=>{
 const {WikiNetworkError,wikiTransportFailure}=load('MediaWiki');
 assert.equal(wikiTransportFailure(429),true);assert.equal(wikiTransportFailure(503),true);assert.equal(wikiTransportFailure(408),true);
 assert.equal(wikiTransportFailure(404),false);assert.equal(wikiTransportFailure(200),false);
 const api=new MediaWiki({async request(){throw Error('socket disconnected');}});await assert.rejects(api.article({language:'en',title:'Earth'}),WikiNetworkError);
 const limited=new MediaWiki({async request(){return {status:429,body:'rate limited'};}});await assert.rejects(limited.article({language:'en',title:'Earth'}),WikiNetworkError);
 const unavailable=new MediaWiki({async request(){return {status:503,body:'unavailable'};}});await assert.rejects(unavailable.article({language:'en',title:'Earth'}),WikiNetworkError);
 const missing=new MediaWiki({async request(){return {status:404,body:'missing'};}});await assert.rejects(missing.article({language:'en',title:'Earth'}),e=>!(e instanceof WikiNetworkError)&&/HTTP 404/.test(e.message));
});
test('mid-upgrade committed articles fall back on transient content HTTP failures',async()=>{
 const {readArticle}=load('ArticleReader'),{WikiNetworkError}=load('MediaWiki');
 const committed={page:{...article('Earth'),revision:7},html:'committed-v1'};
 const cache={async document(){return committed;}};
 for(const status of [408,429,500,503]){
  const source={async article(){throw new WikiNetworkError('Article content is unavailable: HTTP '+status);}};
  assert.deepEqual(await readArticle(committed.page,source,cache),{document:committed,offline:true});
 }
 await assert.rejects(readArticle(committed.page,{async article(){throw Error('Article content is unavailable: HTTP 404');}},cache),/HTTP 404/);
});


test('gallery includes a clicked omitted lead image without losing localized namespace identity',()=>{
 const {gallerySelection}=load('Media');const url='https://upload.wikimedia.org/wikipedia/commons/a/ab/Lead_image.svg';
 const existing={title:'Datei:Lead image.svg',type:'image',caption:'caption',showInGallery:true,sources:[{src:url,scale:'1x'}],section:0};
 const same=gallerySelection([existing],url);assert.equal(same.index,0);assert.equal(same.items.length,1);assert.equal(same.items[0],existing);
 const other={...existing,title:'File:Other.png'},list=[other],added=gallerySelection(list,url);assert.equal(added.items.length,2);assert.equal(added.items[0].title,'File:Lead image.svg');assert.equal(list.length,1);
 assert.equal(gallerySelection(added.items,url).items.length,2);assert.throws(()=>gallerySelection([],'file:///private/a.png'),/Unsupported/);
 assert.equal(mediaDownload({url,mime:'image/svg+xml'},'Datei:Lead_image.svg').filename,'Lead image.svg');
});
test('media metadata retains localized file namespaces and requests original integrity fields',async()=>{
 const transport=new Transport();transport.responses.push({query:{pages:[{title:'Datei:Bild.jpg',imageinfo:[{url:'https://upload.wikimedia.org/Bild.jpg',size:1234,sha1:'1'.repeat(40)}]}]}});
 const api=new MediaWiki(transport),details=await api.mediaDetails({language:'de',title:'Berlin'},'Datei:Bild.jpg');assert.equal(transport.calls[0].params.get('titles'),'Datei:Bild.jpg');assert(transport.calls[0].params.get('iiprop').includes('sha1'));assert.equal(details.sizeBytes,1234);assert.equal(details.sha1,'1'.repeat(40));
 const {mediaInfoUrl}=load('MediaMetadata');assert.equal(new URL(mediaInfoUrl({language:'de',title:'Berlin'},'Datei:Bild.jpg')).searchParams.get('titles'),'Datei:Bild.jpg');
});


test('r/50590 feed module UI pages ForYou modules and groups Community containers', () => {
  const {
    createForYouPager, forYouPagerPageCount, forYouPagerCurrent, forYouPagerNext, forYouPagerPrev,
    forYouPagerIndicator, forYouModuleTitle, communityModuleContainers, communityModuleTitle,
    featuredArticleModule, newsModule, topReadModule, moduleChromeForGroup
  } = load('FeedModuleUi');
  const modules = [
    { kind: 'BASED_ON_INTEREST', age: 0, index: 0, cards: [{ kind: 'BASED_ON_INTEREST', language: 'en', title: 'Turing_machine', description: '', thumbnail: '', displayTitle: 'Turing machine', hideKey: 'BASED_ON_INTEREST:en:Turing_machine' }] },
    { kind: 'CONTINUE_READING', age: 0, index: 0, cards: [{ kind: 'CONTINUE_READING', language: 'en', title: 'Ada_Lovelace', description: '', thumbnail: '', displayTitle: 'Ada Lovelace', hideKey: 'CONTINUE_READING:en:Ada_Lovelace', source: 'HISTORY' }] }
  ];
  let pager = createForYouPager(modules);
  assert.equal(forYouPagerPageCount(pager), 2);
  assert.equal(forYouPagerIndicator(pager), '1/2');
  assert.equal(forYouPagerCurrent(pager).kind, 'BASED_ON_INTEREST');
  assert.equal(forYouModuleTitle('BASED_ON_INTEREST'), 'Based on your interests');
  pager = forYouPagerNext(pager);
  assert.equal(forYouPagerCurrent(pager).kind, 'CONTINUE_READING');
  assert.equal(forYouPagerIndicator(pager), '2/2');
  pager = forYouPagerNext(pager);
  assert.equal(forYouPagerCurrent(pager).kind, 'CONTINUE_READING');
  pager = forYouPagerPrev(pager);
  assert.equal(forYouPagerCurrent(pager).kind, 'BASED_ON_INTEREST');
  assert.equal(forYouPagerPageCount(createForYouPager([])), 0);
  assert.equal(forYouPagerCurrent(createForYouPager([])), null);

  const community = [
    { id: 'day-0', kind: 'dayheader', moduleKey: '', title: 'Today', text: '', hideKey: 'DAY_HEADER:0', isDayHeader: true, age: 0 },
    { id: 'feat', kind: 'featured', moduleKey: 'FEATURED_ARTICLE', title: 'Ada Lovelace', text: 'Analyst', hideKey: 'FEATURED_ARTICLE:feat', isDayHeader: false, age: 0 },
    { id: 'news-1', kind: 'news', moduleKey: 'NEWS', title: 'Story A', text: 'One', hideKey: 'NEWS:news-1', isDayHeader: false, age: 0 },
    { id: 'news-2', kind: 'news', moduleKey: 'NEWS', title: 'Story B', text: 'Two', hideKey: 'NEWS:news-2', isDayHeader: false, age: 0 },
    { id: 'top', kind: 'popular', moduleKey: 'TOP_READ', title: 'Most read', text: '', hideKey: 'TOP_READ:top', isDayHeader: false, age: 0 }
  ];
  const groups = communityModuleContainers(community);
  assert.equal(groups.length, 3);
  assert.equal(groups[0].moduleKey, 'FEATURED_ARTICLE');
  assert.equal(groups[0].title, communityModuleTitle('FEATURED_ARTICLE'));
  assert.equal(groups[1].cards.length, 2);
  assert.equal(groups[2].moduleKey, 'TOP_READ');
  const featured = featuredArticleModule(groups[0].cards[0]);
  assert.equal(featured.kind, 'FEATURED_ARTICLE');
  assert.equal(featured.primaryText, 'Analyst');
  const news = newsModule(groups[1].cards);
  assert.equal(news.subtitle, '2 stories');
  assert.deepEqual(news.cardIds, ['news-1', 'news-2']);
  const top = topReadModule(groups[2].cards);
  assert.equal(top.title, 'Top read');
  assert.equal(moduleChromeForGroup(groups[1]).kind, 'NEWS');
});

test('r/50590 aggregated multi-age coordinator builds age payloads and HomeScreen day chrome', async () => {
  const {
    utcDateForAge, buildAggregatedAgePayload, AggregatedFeedCoordinator, AGGREGATED_DEFAULT_MAX_AGE,
    flattenAggregatedAgeCards
  } = load('Feed');
  const { communityCardsFromAggregatedAges } = load('HomeFeed');
  const {
    homeScreenDayLabel, homeScreenCommunitySections, onThisDayModule, featuredImageModule, moduleChromeForGroup
  } = load('FeedModuleUi');
  const { MediaWiki: Wiki } = load('MediaWiki');

  assert.equal(AGGREGATED_DEFAULT_MAX_AGE, 2);
  assert.equal(utcDateForAge('2026-05-28', 0), '2026-05-28');
  assert.equal(utcDateForAge('2026-05-28', 1), '2026-05-27');
  assert.equal(utcDateForAge('2026-05-28', 2), '2026-05-26');
  assert.throws(() => utcDateForAge('2026-05-28', -1), /Invalid aggregated feed age/);
  assert.equal(homeScreenDayLabel(0), 'Today');
  assert.equal(homeScreenDayLabel(2), 'Day −2');

  const sample = (date, withNews) => ({
    tfa: { title: 'Featured_' + date, titles: { display: 'Featured ' + date }, extract: 'Lead' },
    mostread: { date, articles: [{ title: 'Top_' + date }, { title: 'Next_' + date }] },
    news: withNews ? [{ story: 'News ' + date, links: [{ title: 'Story_' + date }] }] : [],
    image: { title: 'File:Image_' + date + '.jpg', description: { text: 'POTD' } },
    onthisday: [{ text: 'Event ' + date, year: 1900, pages: [{ title: 'Event_' + date }] }]
  });
  const today = '2026-05-28';
  const age0 = buildAggregatedAgePayload(sample(today, true), 'en', today, today, 0);
  assert.equal(age0.age, 0);
  assert.equal(age0.newsCount, 1);
  assert.equal(age0.featuredTitle, 'Featured 2026-05-28');
  assert.ok(age0.onThisDay);
  assert.ok(age0.topRead);
  assert.ok(age0.cards.some((card) => card.kind === 'news'));
  const age1 = buildAggregatedAgePayload(sample('2026-05-27', true), 'en', '2026-05-27', today, 1);
  assert.equal(age1.newsCount, 0);
  assert.equal(age1.cards.some((card) => card.kind === 'news'), false);
  assert.ok(age1.cards.some((card) => card.kind === 'popular' && card.id.includes('-age-1')));

  const coordinator = new AggregatedFeedCoordinator();
  const calls = [];
  const loaded = await coordinator.loadAges('en', today, 2, async (age, date) => {
    calls.push({ age, date });
    return sample(date, true);
  });
  assert.deepEqual(calls.map((row) => row.age), [0, 1, 2]);
  assert.deepEqual(calls.map((row) => row.date), ['2026-05-28', '2026-05-27', '2026-05-26']);
  assert.equal(loaded.length, 3);
  assert.deepEqual(coordinator.ages(), [0, 1, 2]);
  assert.equal(flattenAggregatedAgeCards(loaded).filter((card) => card.kind === 'featured').length, 3);

  const community = communityCardsFromAggregatedAges(loaded);
  const dayHeaders = community.filter((card) => card.isDayHeader);
  assert.equal(dayHeaders.length, 3);
  assert.deepEqual(dayHeaders.map((card) => card.title), ['Today', 'Day −1', 'Day −2']);
  const sections = homeScreenCommunitySections(community);
  assert.equal(sections.length, 3);
  assert.equal(sections[0].dayLabel, 'Today');
  assert.equal(sections[1].age, 1);
  assert.ok(sections[0].chrome.some((chrome) => chrome.kind === 'FEATURED_ARTICLE'));
  assert.ok(sections[0].chrome.some((chrome) => chrome.kind === 'NEWS'));
  assert.ok(sections[1].chrome.every((chrome) => chrome.kind !== 'NEWS'));
  const onThisDay = onThisDayModule(sections[0].groups.find((group) => group.moduleKey === 'ON_THIS_DAY').cards);
  assert.equal(onThisDay.kind, 'ON_THIS_DAY');
  const imageGroup = sections[0].groups.find((group) => group.moduleKey === 'FEATURED_IMAGE');
  assert.equal(featuredImageModule(imageGroup.cards[0]).kind, 'FEATURED_IMAGE');
  assert.equal(moduleChromeForGroup(imageGroup).kind, 'FEATURED_IMAGE');

  const wikiCalls = [];
  const wiki = new Wiki({
    request: async (url) => {
      wikiCalls.push(url);
      assert.match(url, /\/api\/rest_v1\/feed\/featured\/\d{4}\/\d{2}\/\d{2}$/);
      const path = url.split('/feed/featured/')[1];
      const date = path.replace(/\//g, '-');
      return { status: 200, body: JSON.stringify(sample(date, true)) };
    }
  });
  const liveAge = await wiki.aggregatedFeedAge('en', 1, today);
  assert.equal(liveAge.age, 1);
  assert.equal(liveAge.date, '2026-05-27');
  assert.match(wikiCalls[0], /feed\/featured\/2026\/05\/27$/);
  assert.equal(liveAge.newsCount, 0);
});

test('r/50590 articletopic live search maps Android getArticlesByTopic filters', async () => {
  const {
    articleTopicSearchTerm, mapArticlesByTopicPages, ARTICLE_TOPIC_SEARCH_LIMIT,
    ARTICLE_TOPIC_SEARCH_PROFILE, ARTICLE_TOPIC_SEARCH_SORT, InterestSelectionController, MemoryInterestPersistence
  } = load('FeedPersonalization');
  const { MediaWiki: Wiki } = load('MediaWiki');
  assert.equal(articleTopicSearchTerm('sports'), 'articletopic:sports^95');
  assert.equal(articleTopicSearchTerm('films'), 'articletopic:films^95');
  assert.throws(() => articleTopicSearchTerm(''), /required/);
  assert.equal(ARTICLE_TOPIC_SEARCH_LIMIT, 20);
  assert.equal(ARTICLE_TOPIC_SEARCH_PROFILE, 'classic_noboostlinks');
  assert.equal(ARTICLE_TOPIC_SEARCH_SORT, 'random');

  const mapped = mapArticlesByTopicPages([
    { title: 'No Thumb', index: 1, description: 'A', ns: 0 },
    { title: 'With Thumb', index: 2, description: 'B', ns: 0, thumbnail: { source: 'https://upload.wikimedia.org/t.jpg' } },
    { title: 'Disambiguation', index: 0, ns: 0, pageprops: { disambiguation: '' }, thumbnail: { source: 'https://upload.wikimedia.org/d.jpg' } },
    { title: 'User:Example', index: 3, ns: 2, description: 'ns' },
    { title: 'Main Page', index: 4, ns: 0, description: 'main' }
  ], 'en');
  assert.deepEqual(mapped.map((page) => page.apiTitle), ['With_Thumb', 'No_Thumb']);
  assert.equal(mapped[0].thumbUrl, 'https://upload.wikimedia.org/t.jpg');

  const calls = [];
  const wiki = new Wiki({
    request: async (url) => {
      calls.push(url);
      assert.match(url, /gsrsearch=articletopic%3Asports%5E95/);
      assert.match(url, /gsrqiprofile=classic_noboostlinks/);
      assert.match(url, /gsrsort=random/);
      assert.match(url, /prop=description%7Cpageimages%7Cpageprops%7Cinfo%7Cextracts/);
      return {
        status: 200,
        body: JSON.stringify({
          query: {
            pages: [
              { pageid: 1, ns: 0, title: 'Association football', index: 1, description: 'Sport', thumbnail: { source: 'https://upload.wikimedia.org/a.jpg' }, displaytitle: 'Association football' },
              { pageid: 2, ns: 0, title: 'Olympic Games', index: 2, description: 'Event', pageprops: { disambiguation: '' } }
            ]
          }
        })
      };
    }
  });
  const live = await wiki.articlesByTopic('en', 'sports', 5);
  assert.equal(live.length, 1);
  assert.equal(live[0].apiTitle, 'Association_football');
  assert.equal(live[0].displayTitle, 'Association football');
  assert.equal(calls.length, 1);

  const store = new InterestSelectionController(new MemoryInterestPersistence(), 'en');
  await store.refresh();
  await store.toggleTopic('sports', live);
  assert.equal(store.selectedTopicIds()[0], 'sports');
  assert.equal(store.uiState().articlesState.articles[0].apiTitle, 'Association_football');
  assert.equal(store.topicPreviewContent('sports').length, 1);
});

test('r/50590 feed personalization persists interests, interleaves articles and clears for-you cache', async () => {
  const {
    InterestSelectionController, MemoryInterestPersistence, INITIAL_ARTICLE_LIMIT, MAX_RANDOM_FILL, MAIN_NAMESPACE,
    interestPage, interleaveInitialArticles, filterEligibleInterestArticles
  } = load('FeedPersonalization');
  const {
    aggregatedOnThisDayCard, aggregatedTopReadCard, aggregatedCommunityCards
  } = load('Feed');
  assert.equal(INITIAL_ARTICLE_LIMIT, 20);
  assert.equal(MAX_RANDOM_FILL, 6);
  assert.equal(MAIN_NAMESPACE, 0);

  const history = [
    interestPage('en', 'Ada_Lovelace', { description: 'Analyst' }),
    interestPage('en', 'Main_Page', { isMainPage: true }),
    interestPage('en', 'User:Example', { namespace: 2 }),
    interestPage('en', 'Charles_Babbage', { description: 'Engineer' })
  ];
  const saved = [
    interestPage('en', 'Analytical_Engine', { description: 'Machine' }),
    interestPage('en', 'Ada_Lovelace', { description: 'dup' })
  ];
  const interleaved = interleaveInitialArticles(history, saved, [
    interestPage('en', 'Random_One'),
    interestPage('en', 'Random_Two')
  ]);
  // Eligible history∪saved is 3 (< MAX_RANDOM_FILL=6) so random stubs are appended.
  assert.deepEqual(interleaved.map((page) => page.apiTitle), [
    'Ada_Lovelace', 'Analytical_Engine', 'Charles_Babbage', 'Random_One', 'Random_Two'
  ]);
  assert.equal(filterEligibleInterestArticles(history).length, 2);
  const enoughHistory = [];
  for (let index = 0; index < 8; index += 1) enoughHistory.push(interestPage('en', 'Page_' + index));
  const withoutRandom = interleaveInitialArticles(enoughHistory, [], [interestPage('en', 'Random_Only')]);
  assert.equal(withoutRandom.some((page) => page.apiTitle === 'Random_Only'), false);
  assert.equal(withoutRandom.length, 8);

  let cacheClears = 0;
  const store = new InterestSelectionController(new MemoryInterestPersistence(), 'en', () => { cacheClears += 1; });
  await store.refresh();
  assert.equal(store.uiState().totalSelectedCount, 0);
  assert.equal(store.uiState().topicsList.length, 39);

  await store.loadInitialArticles(history, saved);
  assert.equal(store.uiState().articlesState.kind, 'Success');
  assert.equal(store.uiState().articlesState.articles.length, 3);

  await store.toggleTopic('mathematics', [
    interestPage('en', 'Algebra', { description: 'Math' }),
    interestPage('en', 'Geometry', { description: 'Shapes' })
  ]);
  assert.equal(store.hasAnyTopics(), true);
  assert.equal(store.selectedTopicIds().includes('mathematics'), true);
  assert.equal(store.uiState().totalSelectedCount, 1);
  assert.equal(store.topicPreviewContent('mathematics').length, 2);
  assert.equal(cacheClears, 1);
  assert.equal(store.interestsUpdated, true);
  assert.equal(store.didClearForYouCache(), true);

  await store.toggleArticle(interestPage('en', 'Algebra', { description: 'Math' }));
  assert.equal(store.hasAnyArticles(), true);
  assert.equal(store.uiState().totalSelectedCount, 2);
  assert.equal(cacheClears, 2);

  const feedTopics = store.interestTopicsForFeed();
  assert.equal(feedTopics.length, 1);
  assert.equal(feedTopics[0].topic, 'mathematics');
  assert.ok(feedTopics[0].articles.length >= 1);

  await store.deselectAllInterests();
  assert.equal(store.uiState().totalSelectedCount, 0);
  assert.equal(store.hasAnyTopics(), false);
  assert.equal(store.hasAnyArticles(), false);
  assert.equal(cacheClears, 3);

  const restored = new InterestSelectionController(new MemoryInterestPersistence(
    [{ topicId: 'biography' }],
    [{ apiTitle: 'Ada_Lovelace', lang: 'en', namespace: 0, displayTitle: 'Ada Lovelace', description: 'Analyst', thumbUrl: '' }]
  ), 'en');
  await restored.refresh();
  assert.equal(restored.uiState().totalSelectedCount, 2);
  assert.equal(restored.selectedTopicIds()[0], 'biography');

  const onThisDay = aggregatedOnThisDayCard(
    [{ text: 'Event', year: 1815, pages: [{ title: 'Ada_Lovelace' }] }],
    2,
    'en'
  );
  assert.equal(onThisDay.kind, 'onthisday');
  assert.equal(onThisDay.age, 2);
  assert.equal(onThisDay.events.length, 1);
  assert.equal(onThisDay.year, 1815);
  const topRead = aggregatedTopReadCard(
    { date: '2026-05-28', articles: [{ title: 'Grace_Hopper' }, { title: 'Katherine_Johnson' }] },
    1,
    'en'
  );
  assert.equal(topRead.kind, 'popular');
  assert.equal(topRead.age, 1);
  assert.equal(topRead.pages.length, 2);
  const community = aggregatedCommunityCards(
    {
      mostread: { date: '2026-05-28', articles: [{ title: 'Grace_Hopper' }] },
      onthisday: [{ text: 'Born', year: 1906, pages: [{ title: 'Grace_Hopper' }] }]
    },
    'en',
    '2026-05-28',
    '2026-05-28',
    3
  );
  assert.ok(community.some((card) => card.kind === 'popular' && card.id.includes('-age-3')));
  assert.ok(community.some((card) => card.kind === 'onthisday' && card.id.includes('-age-3')));
});

test('Room-parity Interest DAOs join HistoryEntry/PageImage and drive curiosity building', async () => {
  const {
    InterestTopicDao, InterestArticleDao, InterestSelectionRepository, InterestSelectionController,
    MemoryInterestPersistence, interestPage, findHistoryEntriesWithImage, getMostRecentSavedPagesByLang,
    loadInitialArticlesFromLibrary, curiosityUiState, advanceExploreFeedBuilding, EXPLORE_FEED_BUILDING_LABELS
  } = load('FeedPersonalization');

  const persistence = new MemoryInterestPersistence();
  const topicDao = new InterestTopicDao(persistence);
  const articleDao = new InterestArticleDao(persistence);
  await topicDao.insert({ topicId: 'sports' });
  await topicDao.insert({ topicId: 'sports' }); // idempotent
  await topicDao.insert({ topicId: 'music' });
  assert.deepEqual((await topicDao.getAll()).map((row) => row.topicId), ['sports', 'music']);
  await topicDao.delete({ topicId: 'sports' });
  assert.deepEqual((await topicDao.getAll()).map((row) => row.topicId), ['music']);

  await articleDao.insert({
    apiTitle: 'Ada_Lovelace', lang: 'en', namespace: 0,
    displayTitle: 'Ada Lovelace', description: 'Analyst', thumbUrl: 'https://upload.wikimedia.org/a.jpg'
  });
  await articleDao.insert({
    apiTitle: 'Grace_Hopper', lang: 'de', namespace: 0,
    displayTitle: 'Grace Hopper', description: 'Admiral', thumbUrl: ''
  });
  assert.equal((await articleDao.getAll('en')).length, 1);
  assert.equal((await articleDao.getAll('en'))[0].apiTitle, 'Ada_Lovelace');
  assert.equal((await articleDao.getAll('de')).length, 1);
  await articleDao.delete({
    apiTitle: 'Ada_Lovelace', lang: 'en', namespace: 0,
    displayTitle: 'Ada Lovelace', description: 'Analyst', thumbUrl: 'https://upload.wikimedia.org/a.jpg'
  });
  assert.equal((await articleDao.getAll('en')).length, 0);
  await articleDao.deleteAll();
  await topicDao.deleteAll();
  assert.equal((await topicDao.getAll()).length, 0);

  const history = [
    { page: { language: 'en', title: 'Ada Lovelace', description: 'Analyst', thumbnail: 'https://upload.wikimedia.org/a.jpg', namespace: 0 }, visited: 300, timeSpentSec: 12 },
    { page: { language: 'en', title: 'Main Page', namespace: 0 }, visited: 200 },
    { page: { language: 'en', title: 'User:Example', namespace: 2, description: 'Talk' }, visited: 250 },
    { page: { language: 'de', title: 'Berlin', description: 'City', thumbnail: 'https://upload.wikimedia.org/b.jpg' }, visited: 400 },
    { page: { language: 'en', title: 'Charles_Babbage', description: 'Engineer', thumbnail: '' }, visited: 100 }
  ];
  const saved = [
    { page: { language: 'en', title: 'Analytical_Engine', description: 'Machine', thumbnail: 'https://upload.wikimedia.org/e.jpg' } },
    { page: { language: 'en', title: 'Ada Lovelace', description: 'dup' } }
  ];
  const withImage = findHistoryEntriesWithImage(history, 'en', 20, 0);
  assert.deepEqual(withImage.map((row) => row.apiTitle), ['Ada_Lovelace', 'User:Example', 'Main_Page', 'Charles_Babbage']);
  assert.equal(withImage[0].thumbUrl, 'https://upload.wikimedia.org/a.jpg');
  assert.equal(withImage[0].timeSpentSec, 12);
  assert.equal(getMostRecentSavedPagesByLang(saved, 'en').length, 2);
  const joined = loadInitialArticlesFromLibrary(history, saved, 'en', [
    interestPage('en', 'Random_One'),
    interestPage('en', 'Random_Two')
  ]);
  assert.deepEqual(joined.map((page) => page.apiTitle), [
    'Ada_Lovelace', 'Analytical_Engine', 'Charles_Babbage', 'Random_One', 'Random_Two'
  ]);

  const repo = new InterestSelectionRepository(topicDao, articleDao, 'en');
  assert.deepEqual(repo.loadInitialArticles(history, saved).map((page) => page.apiTitle), [
    'Ada_Lovelace', 'Analytical_Engine', 'Charles_Babbage'
  ]);
  await repo.saveTopic({ topic: { topicId: 'mathematics', queryTopicId: 'mathematics', taxonIds: [], label: 'Mathematics' }, isSelected: true });
  await repo.saveArticle(interestPage('en', 'Algebra', { description: 'Math' }), 'en');
  assert.equal((await repo.getPersistedTopics()).length, 1);
  assert.equal((await repo.getPersistedArticles('en'))[0].apiTitle, 'Algebra');
  await repo.deleteAllInterests();
  assert.equal((await repo.getPersistedTopics()).length, 0);

  assert.equal(EXPLORE_FEED_BUILDING_LABELS.length, 3);
  assert.equal(curiosityUiState('selecting', 1, 0).canContinue, true);
  assert.equal(curiosityUiState('selecting', 0, 0).canContinue, false);
  assert.match(curiosityUiState('building', 1, 1, 0).buildingLabel, /Building your feed/);
  assert.equal(advanceExploreFeedBuilding(0).phase, 'building');
  assert.equal(advanceExploreFeedBuilding(2).phase, 'ready');

  const store = new InterestSelectionController(new MemoryInterestPersistence(), 'en');
  await store.refresh();
  await store.loadInitialArticlesFromLibrary(history, saved);
  assert.equal(store.uiState().articlesState.articles.length, 3);
  await store.toggleTopic('mathematics', [interestPage('en', 'Algebra')]);
  assert.equal(store.topicDaoRef().constructor.name, 'InterestTopicDao');
  assert.equal((await store.topicDaoRef().getAll())[0].topicId, 'mathematics');
  assert.equal(store.curiosityState().phase, 'selecting');
  assert.equal(store.curiosityState().canContinue, true);
  assert.equal(store.beginExploreFeedBuilding().phase, 'building');
  assert.match(store.curiosityState().buildingLabel, /Building your feed/);
  assert.equal(store.advanceExploreFeedBuilding().phase, 'building');
  assert.equal(store.advanceExploreFeedBuilding().phase, 'building');
  assert.equal(store.advanceExploreFeedBuilding().phase, 'ready');
  store.resetCuriositySelecting();
  assert.equal(store.curiosityState().phase, 'selecting');
});

test('Personalization Compose-parity chrome pages, bottom bars and building auto-finish', async () => {
  const {
    personalizationScreens, pageActionSource, selectionBottomBarState, curiosityOnboardingCopy,
    onboardingBottomBarState, homePreferenceScreenState, PersonalizationFlowController,
    ExploreFeedBuildingController, EXPLORE_FEED_BUILDING_AUTO_FINISH_MS
  } = load('FeedPersonalization');

  assert.deepEqual(personalizationScreens(false), ['CURIOSITY', 'INTERESTS', 'HOME_PREFERENCE']);
  assert.deepEqual(personalizationScreens(true), ['INTERESTS']);
  assert.equal(pageActionSource('CURIOSITY', false), 'feed_entry');
  assert.equal(pageActionSource('INTERESTS', false), 'feed_customize');
  assert.equal(pageActionSource('HOME_PREFERENCE', false), 'feed_order_customize');
  assert.equal(pageActionSource('INTERESTS', true), 'feed_customize');

  assert.equal(EXPLORE_FEED_BUILDING_AUTO_FINISH_MS, 2000);
  const copy = curiosityOnboardingCopy();
  assert.match(copy.title, /curious/i);
  assert.ok(copy.description.length > 10);

  const emptyBar = selectionBottomBarState(0);
  assert.equal(emptyBar.showDeselectAll, false);
  assert.equal(emptyBar.minimumHintVisible, true);
  const selectedBar = selectionBottomBarState(3);
  assert.equal(selectedBar.showDeselectAll, true);
  assert.equal(selectedBar.selectedLabel, '3 selected');
  assert.equal(selectionBottomBarState(1).selectedLabel, '1 selected');

  const bottom = onboardingBottomBarState(0, 3, true);
  assert.equal(bottom.showPageIndicator, true);
  assert.equal(bottom.showSkip, true);
  assert.equal(bottom.pageIndicatorLabel, '1/3');
  assert.equal(bottom.nextLabel, 'Next');
  assert.equal(onboardingBottomBarState(2, 3, true).nextLabel, 'Done');
  assert.equal(onboardingBottomBarState(0, 1, true).showPageIndicator, false);
  assert.equal(onboardingBottomBarState(0, 1, true).showSkip, false);

  const pref = homePreferenceScreenState('PERSONALIZED', [{ title: 'Ada', description: '', imageUrl: '', tag: 'Community' }], []);
  assert.equal(pref.selectedType, 'PERSONALIZED');
  assert.equal(pref.communityKind, 'Success');
  assert.equal(pref.communityItems[0].title, 'Ada');

  const building = new ExploreFeedBuildingController();
  assert.equal(building.tick(500), 'building');
  assert.equal(building.tick(1999), 'building');
  assert.equal(building.tick(2000), 'finished');
  assert.equal(building.isFinished(), true);

  const full = new PersonalizationFlowController();
  let ui = full.open(false, 0);
  assert.equal(ui.currentPage, 'CURIOSITY');
  assert.equal(ui.pageCount, 3);
  assert.equal(ui.showSkip, true);
  assert.equal(ui.selectionBar.minimumHintVisible, true);
  assert.equal(full.next().kind, 'advanced');
  ui = full.ui();
  assert.equal(ui.currentPage, 'INTERESTS');
  full.setSelectedCount(2);
  assert.equal(full.ui().selectionBar.showDeselectAll, true);
  assert.equal(full.next().kind, 'advanced');
  assert.equal(full.ui().currentPage, 'HOME_PREFERENCE');
  full.setHomePreferenceType('PERSONALIZED');
  assert.equal(full.ui().homePreference.selectedType, 'PERSONALIZED');
  const finished = full.next();
  assert.equal(finished.kind, 'finished');
  assert.equal(finished.finish.kind, 'complete_full');
  assert.equal(finished.finish.launchExploreFeedBuilding, true);
  assert.equal(full.ui().building, true);
  assert.equal(full.tickBuilding(2000), 'finished');
  assert.equal(full.ui().buildingFinished, true);

  const skipped = new PersonalizationFlowController();
  skipped.open(false);
  const skip = skipped.skip();
  assert.equal(skip.kind, 'skip');
  assert.equal(skip.launchExploreFeedBuilding, false);
  assert.equal(skip.resultOk, false);

  const only = new PersonalizationFlowController();
  ui = only.open(true, 1);
  assert.equal(ui.currentPage, 'INTERESTS');
  assert.equal(ui.pageCount, 1);
  assert.equal(ui.showPageIndicator, false);
  assert.equal(ui.showSkip, false);
  const interestsDone = only.next();
  assert.equal(interestsDone.kind, 'finished');
  assert.equal(interestsDone.finish.kind, 'complete_interests_only');
  assert.equal(interestsDone.finish.launchExploreFeedBuilding, false);
  assert.equal(only.ui().building, false);
});

test('r/50590 home feed dual-tab filters modules, empty states, for-you build and card hide', async () => {
  const {
    HomeFeedController, MemoryHomeFeedPersistence, MAX_HIDDEN_CARDS,
    communityCardsFromFeed, composeCommunityContent, composeForYouContent,
    buildForYouModules, addHiddenCard, communityModuleKey, forYouModuleKey
  } = load('HomeFeed');
  assert.equal(MAX_HIDDEN_CARDS, 100);
  assert.equal(communityModuleKey('featured'), 'FEATURED_ARTICLE');
  assert.equal(communityModuleKey('popular'), 'TOP_READ');
  const explore = [
    { id: '2026-05-28-featured', kind: 'featured', title: 'Featured article', text: 'Ada', pages: [], image: '', artist: '', license: '', licenseUrl: '', fileTitle: '' },
    { id: '2026-05-28-popular', kind: 'popular', title: 'Most read', text: '', pages: [], image: '', artist: '', license: '', licenseUrl: '', fileTitle: '' },
    { id: '2026-05-28-news-0', kind: 'news', title: 'In the news', text: 'Story', pages: [], image: '', artist: '', license: '', licenseUrl: '', fileTitle: '' }
  ];
  const communityRaw = communityCardsFromFeed(explore, 0);
  assert.equal(communityRaw[0].isDayHeader, true);
  assert.equal(communityRaw.filter((card) => !card.isDayHeader).length, 3);
  const allHidden = composeCommunityContent(communityRaw, ['FEATURED_ARTICLE', 'TOP_READ', 'NEWS', 'ON_THIS_DAY', 'FEATURED_IMAGE']);
  assert.equal(allHidden.emptyState, 'ALL_MODULES_HIDDEN');
  assert.equal(allHidden.cards.length, 0);
  const filtered = composeCommunityContent(communityRaw, ['NEWS']);
  assert.equal(filtered.emptyState, null);
  assert.deepEqual(filtered.cards.filter((card) => !card.isDayHeader).map((card) => card.moduleKey), ['FEATURED_ARTICLE', 'TOP_READ']);
  const noData = composeCommunityContent([], []);
  assert.equal(noData.emptyState, 'NO_DATA');

  const modules = buildForYouModules({
    age: 0,
    history: [
      { language: 'en', title: 'Ada_Lovelace', description: 'Analyst', displayTitle: 'Ada Lovelace' },
      { language: 'en', title: 'Charles_Babbage', description: 'Engineer' }
    ],
    saved: [{ language: 'en', title: 'Analytical_Engine', description: 'Machine' }],
    relatedByHistoryTitle: {
      Ada_Lovelace: [
        { language: 'en', title: 'Difference_engine', description: 'Calc' },
        { language: 'en', title: 'Algorithm', description: 'Steps' }
      ]
    },
    interestTopics: [{ topic: 'Computing', articles: [{ language: 'en', title: 'Turing_machine', description: 'Model' }] }]
  });
  assert.equal(modules.some((module) => module.kind === 'BASED_ON_INTEREST'), true);
  assert.equal(modules.some((module) => module.kind === 'BECAUSE_YOU_READ'), true);
  assert.equal(modules.some((module) => module.kind === 'CONTINUE_READING'), true);
  assert.equal(forYouModuleKey(modules.find((module) => module.kind === 'CONTINUE_READING')), 'CONTINUE_READING');
  const forYouHidden = composeForYouContent(modules, ['BASED_ON_INTEREST', 'BECAUSE_YOU_READ', 'CONTINUE_READING']);
  assert.equal(forYouHidden.emptyState, 'ALL_MODULES_HIDDEN');
  assert.equal(forYouHidden.isInterestModuleHidden, true);
  const forYouVisible = composeForYouContent(modules, ['BASED_ON_INTEREST']);
  assert.equal(forYouVisible.isInterestModuleHidden, true);
  assert.equal(forYouVisible.modules.some((module) => module.kind === 'BASED_ON_INTEREST'), false);
  assert.equal(forYouVisible.modules.some((module) => module.kind === 'CONTINUE_READING'), true);

  let overflow = [];
  for (let index = 0; index < 105; index += 1) overflow = addHiddenCard(overflow, 'k' + index);
  assert.equal(overflow.length, 100);
  assert.equal(overflow[0], 'k5');
  assert.equal(overflow[99], 'k104');

  const store = new HomeFeedController(new MemoryHomeFeedPersistence());
  await store.refresh();
  store.applySettings('PERSONALIZED', ['NEWS']);
  assert.equal(store.viewState().selectedTab, 'FOR_YOU');
  store.selectTab('COMMUNITY');
  store.setCommunityCards(communityRaw);
  assert.equal(store.viewState().community.cards.filter((card) => card.moduleKey === 'NEWS').length, 0);
  store.setForYouModules(modules);
  const continueModule = store.viewState().forYou.modules.find((module) => module.kind === 'CONTINUE_READING');
  assert.ok(continueModule);
  const hideKey = continueModule.cards[0].hideKey;
  await store.hideForYouCard(continueModule, hideKey);
  assert.equal(store.viewState().hiddenCards.includes(hideKey), true);
  assert.equal(store.viewState().forYou.modules.find((module) => module.kind === 'CONTINUE_READING').cards.some((card) => card.hideKey === hideKey), false);
  store.applySettings('PERSONALIZED', ['BASED_ON_INTEREST', 'BECAUSE_YOU_READ', 'CONTINUE_READING']);
  assert.equal(store.viewState().forYou.emptyState, 'ALL_MODULES_HIDDEN');
});

test('r/50590 home feed settings hide modules, empty-group gate, preference tab and feed sync', async () => {
  const {
    HomeFeedSettingsStore, MemoryHomeFeedPersistence, COMMUNITY_MODULES, FOR_YOU_MODULES,
    wouldEmptyModuleGroup, feedPreferencesFromHiddenModules, feedConfigurationItems,
    selectedHomeTab, applyModuleVisibility
  } = load('HomeFeedSettings');
  assert.equal(COMMUNITY_MODULES.length, 5);
  assert.equal(FOR_YOU_MODULES.length, 3);
  assert.equal(selectedHomeTab('COMMUNITY'), 'COMMUNITY');
  assert.equal(selectedHomeTab('PERSONALIZED'), 'FOR_YOU');
  assert.equal(wouldEmptyModuleGroup(['FEATURED_ARTICLE', 'TOP_READ', 'NEWS', 'ON_THIS_DAY'], 'FEATURED_IMAGE'), true);
  assert.equal(wouldEmptyModuleGroup(['FEATURED_ARTICLE'], 'TOP_READ'), false);
  assert.deepEqual(applyModuleVisibility(['NEWS'], 'NEWS', true), []);
  const mapped = feedPreferencesFromHiddenModules(['FEATURED_ARTICLE', 'NEWS']);
  assert.equal(mapped.find((item) => item.kind === 'featured').enabled, false);
  assert.equal(mapped.find((item) => item.kind === 'news').enabled, false);
  assert.equal(mapped.find((item) => item.kind === 'popular').enabled, true);
  const config = feedConfigurationItems({ hasInterests: false, hasReadingHistory: true });
  assert.deepEqual(config.map((item) => item.type + ':' + item.empty), ['INTERESTS:true', 'READING_HISTORY:false', 'LANGUAGES:false']);

  const store = new HomeFeedSettingsStore(new MemoryHomeFeedPersistence());
  assert.equal((await store.refresh()).preference, 'COMMUNITY');
  assert.equal((await store.setPreference('PERSONALIZED')).preference, 'PERSONALIZED');
  assert.equal(store.selectedTab(), 'FOR_YOU');

  for (const key of COMMUNITY_MODULES.slice(0, 4)) {
    assert.equal((await store.toggleModule(key, false)).wouldEmptyGroup, false);
  }
  const blocked = await store.toggleModule('FEATURED_IMAGE', false, false);
  assert.equal(blocked.wouldEmptyGroup, true);
  assert.equal(blocked.restored, true);
  assert.equal(store.preferences().hiddenModules.includes('FEATURED_IMAGE'), false);
  const emptied = await store.toggleModule('FEATURED_IMAGE', false, true);
  assert.equal(emptied.wouldEmptyGroup, true);
  assert.equal(emptied.restored, false);
  assert.deepEqual(store.preferences().hiddenModules, COMMUNITY_MODULES.slice().sort());
  assert.equal((await store.resetHiddenModules()).hiddenModules.length, 0);
});

test('r/50603 app/topics registry taxon map, page-topic upsert and read-stats', async () => {
  const {
    ARTICLE_TOPICS, MAX_TOPICS_PER_PAGE, articleTopicById, articleTopicByQueryId, articleTopicByTaxonId,
    pageTopicsFromMetadata, MemoryPageTopicPersistence, PageTopicStore,
    topTopicsByArticleCount, topTopicsByTimeSpent, findEntriesByTopic
  } = load('ArticleTopics');
  assert.equal(ARTICLE_TOPICS.length, 39);
  assert.equal(MAX_TOPICS_PER_PAGE, 5);
  assert.equal(articleTopicById('literature').queryTopicId, 'books');
  assert.equal(articleTopicByQueryId('visual-arts').topicId, 'art');
  assert.equal(articleTopicByTaxonId('STEM.Mathematics').topicId, 'mathematics');
  assert.ok(articleTopicById('tv-and-film').taxonIds.includes('Culture.Media.Films'));
  assert.ok(articleTopicById('africa').taxonIds.length >= 5);

  const entry = { lang: 'en', namespace: '0', apiTitle: 'Ada_Lovelace' };
  const mapped = pageTopicsFromMetadata(entry, [
    { topic: 'biography', score: 0.9 },
    { topic: '', score: 1 },
    { topic: 'mathematics', score: 0.4 },
    { topic: 'biography', score: 0.2 },
    { topic: 'computers-and-internet', score: 0.8 },
    { topic: 'history', score: 0.7 },
    { topic: 'physics', score: 0.6 },
    { topic: 'technology', score: 0.5 }
  ]);
  assert.equal(mapped.length, 5);
  assert.deepEqual(mapped.map((row) => row.topic), [
    'biography', 'computers-and-internet', 'history', 'physics', 'technology'
  ]);

  const store = new PageTopicStore(new MemoryPageTopicPersistence());
  await store.refresh();
  await store.upsertFromMetadata(entry, [
    { topic: 'biography', score: 0.9 },
    { topic: 'mathematics', score: 0.7 }
  ]);
  await store.upsertFromMetadata(
    { lang: 'en', namespace: '0', apiTitle: 'Charles_Babbage' },
    [{ topic: 'biography', score: 0.8 }, { topic: 'computers-and-internet', score: 0.75 }]
  );
  assert.equal((await store.findTopicsFor('en', '0', 'Ada_Lovelace')).length, 2);
  await store.upsertFromMetadata(entry, [{ topic: 'women', score: 0.95 }]);
  assert.deepEqual((await store.findTopicsFor('en', '0', 'Ada_Lovelace')).map((row) => row.topic), ['women']);

  const history = [
    { lang: 'en', namespace: '0', apiTitle: 'Ada_Lovelace', timestamp: 1000, timeSpentSec: 40 },
    { lang: 'en', namespace: '0', apiTitle: 'Ada_Lovelace', timestamp: 1500, timeSpentSec: 10 },
    { lang: 'en', namespace: '0', apiTitle: 'Charles_Babbage', timestamp: 2000, timeSpentSec: 25 },
    { lang: 'en', namespace: '0', apiTitle: 'Grace_Hopper', timestamp: 3000, timeSpentSec: 5 }
  ];
  await store.upsertFromMetadata(
    { lang: 'en', namespace: '0', apiTitle: 'Grace_Hopper' },
    [{ topic: 'computers-and-internet', score: 0.9 }, { topic: 'biography', score: 0.5 }]
  );
  const byCount = topTopicsByArticleCount(store.snapshot(), history, 0, 5000, 10);
  // Ada kept only "women" after second upsert; biography remains on Charles + Grace.
  assert.equal(byCount.find((row) => row.topic === 'biography').articleCount, 2);
  assert.equal(byCount.find((row) => row.topic === 'computers-and-internet').articleCount, 2);
  assert.equal(byCount.find((row) => row.topic === 'women').articleCount, 1);
  const byTime = topTopicsByTimeSpent(store.snapshot(), history, 0, 5000, 10);
  assert.ok(byTime.find((row) => row.topic === 'women').timeSpentSec >= 40);
  const entries = findEntriesByTopic('computers-and-internet', store.snapshot(), history, 0, 5000, 10);
  assert.deepEqual(entries.map((row) => row.apiTitle).sort(), ['Charles_Babbage', 'Grace_Hopper']);
  await store.deleteAll();
  assert.equal(store.snapshot().length, 0);
});

test('r/50603 PCS pcs:topics PageMetadata ingest joins history visits with timeSpent', async () => {
  const {
    PCS_TOPICS_META_PROPERTY, extractPcsTopicsFromHtml, parsePcsTopicsMetaContent,
    mapTaxonScoresToTopicIds, apiTitleOf, MemoryPageTopicPersistence, PageTopicStore,
    topTopicsByArticleCount, topTopicsByTimeSpent, ingestPcsTopicsFromHtml
  } = load('ArticleTopics');
  assert.equal(PCS_TOPICS_META_PROPERTY, 'pcs:topics');
  assert.equal(apiTitleOf('Ada Lovelace'), 'Ada_Lovelace');

  const meta = '<meta property="pcs:topics" content="[{&quot;topic&quot;:&quot;Culture.Biography.Biography*&quot;,&quot;score&quot;:0.99},{&quot;topic&quot;:&quot;Culture.Biography.Women&quot;,&quot;score&quot;:0.97},{&quot;topic&quot;:&quot;STEM.STEM*&quot;,&quot;score&quot;:0.55}]">';
  const html = '<!DOCTYPE html><html><head>' + meta + '</head><body></body></html>';
  const taxons = extractPcsTopicsFromHtml(html);
  assert.equal(taxons.length, 3);
  assert.equal(taxons[0].topic, 'Culture.Biography.Biography*');
  assert.ok(taxons[0].score > 0.9);
  assert.deepEqual(parsePcsTopicsMetaContent(''), []);
  assert.deepEqual(
    mapTaxonScoresToTopicIds(taxons).map((row) => row.topic).sort(),
    ['biography', 'general-science', 'women']
  );

  const store = new PageTopicStore(new MemoryPageTopicPersistence());
  await store.refresh();
  const hopper = await ingestPcsTopicsFromHtml(
    store,
    { lang: 'en', namespace: '0', apiTitle: 'Grace Hopper' },
    html
  );
  assert.equal(hopper.length, 3);
  assert.equal(hopper[0].apiTitle, 'Grace_Hopper');
  assert.equal(hopper[0].topic, 'Culture.Biography.Biography*');

  const dogHtml = '<meta property="pcs:topics" content=\'[{"topic":"STEM.STEM*","score":0.99},{"topic":"STEM.Biology","score":0.98}]\'>';
  await ingestPcsTopicsFromHtml(store, { lang: 'en', namespace: '0', apiTitle: 'Dog' }, dogHtml);
  // Space-form history titles must join via apiTitleOf.
  const history = [
    { lang: 'en', namespace: '0', apiTitle: apiTitleOf('Grace Hopper'), timestamp: 1000, timeSpentSec: 120 },
    { lang: 'en', namespace: '0', apiTitle: 'Dog', timestamp: 2000, timeSpentSec: 45 },
    { lang: 'en', namespace: '0', apiTitle: 'Missing', timestamp: 3000, timeSpentSec: 99 }
  ];
  const byCount = topTopicsByArticleCount(store.snapshot(), history, 0, 5000, 10);
  assert.equal(byCount.find((row) => row.topic === 'Culture.Biography.Biography*').articleCount, 1);
  assert.equal(byCount.find((row) => row.topic === 'STEM.STEM*').articleCount, 2);
  assert.equal(byCount.find((row) => row.topic === 'STEM.Biology').articleCount, 1);
  const byTime = topTopicsByTimeSpent(store.snapshot(), history, 0, 5000, 3);
  assert.equal(byTime[0].topic, 'STEM.STEM*');
  assert.equal(byTime[0].timeSpentSec, 165);
  assert.equal(byTime.find((row) => row.topic === 'Culture.Biography.Biography*').timeSpentSec, 120);
});

test('r/50603 save article sheet auto-saves, unsaves with confirmation and collection limits', async () => {
  const {
    SaveArticleSheetController, IdentityRedirectResolver, MAX_READING_LISTS_LIMIT,
    MAX_READING_LIST_ARTICLE_LIMIT, filterSavedArticles, filterCollections, listsWithPages
  } = load('SaveArticleSheet');
  assert.equal(MAX_READING_LISTS_LIMIT, 100);
  assert.equal(MAX_READING_LIST_ARTICLE_LIMIT, 5000);
  let raw = '';
  const storage = { async read() { return raw; }, async write(value) { raw = value; } };
  const library = new Library(storage);
  await library.open();
  const article = { language: 'en', title: 'Ada_Lovelace', pageId: 1, description: 'Analyst', thumbnail: '', revision: 1 };
  const sheet = new SaveArticleSheetController(library, article, new IdentityRedirectResolver());
  const opened = await sheet.open();
  assert.equal(opened.article.isSaved, true);
  assert.equal(opened.collections.length, 0);
  assert.equal(library.snapshot().saved.length, 1);

  assert.equal((await sheet.toggleSaved()).kind,'dismiss');
  assert.equal(library.snapshot().saved.length, 0);
  assert.equal(sheet.uiState().article.isSaved,false);
  assert.equal((await sheet.toggleSaved()).kind, 'dismiss');
  assert.equal(library.snapshot().saved.some((page) => page.listId === 0), true);

  await library.createList('Science');
  const science = library.snapshot().lists.find((list) => list.title === 'Science');
  assert.ok(science);
  assert.equal((await sheet.toggleInCollection(science.id)).kind, 'article_added_to_collection');
  assert.equal(sheet.uiState().collections[0].containsArticle, true);
  assert.equal((await sheet.toggleSaved()).kind, 'show_unsave_confirmation');
  assert.equal((await sheet.confirmUnsave([0, science.id])).kind, 'article_removed_from_all');
  assert.equal(library.snapshot().saved.length, 0);

  assert.equal((await sheet.requestNewCollection()).kind, 'show_create_collection');
  assert.equal((await sheet.createCollection('Math')).kind, 'article_added_to_collection');
  assert.equal(sheet.uiState().article.isSaved, true);
  assert.equal(sheet.uiState().collections.some((item) => item.title === 'Math' && item.containsArticle), true);

  const other = { language: 'en', title: 'Grace_Hopper', pageId: 2, description: 'Admiral', thumbnail: '', revision: 1 };
  await library.save(other, 0);
  const relations = listsWithPages(library);
  assert.deepEqual(filterSavedArticles(relations, 'ALL_ARTICLES').map((page) => page.page.title).sort(), ['Ada_Lovelace', 'Grace_Hopper']);
  assert.deepEqual(filterSavedArticles(relations, 'NOT_IN_COLLECTION').map((page) => page.page.title), ['Grace_Hopper']);
  assert.equal(filterCollections(relations, 'math').length, 1);
  assert.equal(filterCollections(relations, 'missing').length, 0);
});

test('r/50585 reading challenge gates enrollment, streaks, gaps and post-end buffer', async () => {
  const {
    FixedChallengeClock, MemoryChallengePersistence, ReadingChallengeStore,
    READING_STREAK_GOAL, READING_CHALLENGE_START_DATE, READING_CHALLENGE_END_DATE, READING_CHALLENGE_REMOVE_DATE,
    resolveChallengeState, widgetCombination, challengeSurfaceLabel, hasActiveStreak, daysBetween
  } = load('ReadingChallenge');
  assert.equal(READING_STREAK_GOAL, 25);
  assert.equal(READING_CHALLENGE_START_DATE, '2026-05-11');
  assert.equal(READING_CHALLENGE_END_DATE, '2026-06-18');
  assert.equal(READING_CHALLENGE_REMOVE_DATE, '2026-07-27');
  assert.equal(daysBetween('2026-05-11', '2026-05-13'), 2);
  assert.equal(hasActiveStreak('2026-05-11', '2026-05-12'), true);
  assert.equal(hasActiveStreak('2026-05-11', '2026-05-13'), false);
  assert.equal(resolveChallengeState({ currentDate: '2026-05-10', enrolled: false, currentStreak: 0, hasReadToday: false, hasActiveStreak: false }).name, 'not_live_yet');
  assert.equal(resolveChallengeState({ currentDate: '2026-05-11', enrolled: false, currentStreak: 0, hasReadToday: false, hasActiveStreak: false }).name, 'not_enrolled');
  assert.equal(widgetCombination({ name: 'streak_needs_reading', streak: 3 }), 'streak_open');
  assert.match(challengeSurfaceLabel({ name: 'streak_read_today', streak: 4 }), /Day 4/);

  const effects = { heartbeats: [], widgets: 0, heartbeat(state) { this.heartbeats.push(state.name); }, updateWidget() { this.widgets += 1; } };
  const clock = new FixedChallengeClock('2026-05-10');
  const store = new ReadingChallengeStore(clock, new MemoryChallengePersistence(), effects);
  assert.equal((await store.refresh()).name, 'not_live_yet');
  assert.equal((await store.enroll()).name, 'not_live_yet');
  assert.equal(effects.widgets, 0);

  clock.set('2026-05-11');
  assert.equal((await store.refresh()).name, 'not_enrolled');
  assert.equal((await store.openArticle()).name, 'not_enrolled');
  assert.equal((await store.enroll()).name, 'enrolled_not_started');
  assert.equal(effects.heartbeats.at(-1), 'enrolled_not_started');
  assert.equal((await store.openArticle()).name, 'streak_read_today');
  assert.equal(store.state.streak, 1);
  assert.equal((await store.openArticle()).name, 'streak_read_today');
  assert.equal(store.state.streak, 1);

  clock.set('2026-05-12');
  assert.equal((await store.refresh()).name, 'streak_needs_reading');
  assert.equal((await store.openArticle()).name, 'streak_read_today');
  assert.equal(store.state.streak, 2);

  clock.set('2026-05-14');
  assert.equal((await store.refresh()).name, 'enrolled_not_started');
  assert.equal(store.preferences().streak, 0);
  assert.equal((await store.openArticle()).name, 'streak_read_today');
  assert.equal(store.state.streak, 1);

  const nearGoal = new ReadingChallengeStore(
    new FixedChallengeClock('2026-05-20'),
    new MemoryChallengePersistence({ enrolled: true, streak: 24, lastReadDate: '2026-05-19' }),
    effects
  );
  assert.equal((await nearGoal.refresh()).name, 'streak_needs_reading');
  assert.equal((await nearGoal.openArticle()).name, 'challenge_completed');
  assert.equal(nearGoal.state.streak, 25);
  assert.equal((await nearGoal.openArticle()).name, 'challenge_completed');

  const buffer = new ReadingChallengeStore(
    new FixedChallengeClock('2026-06-19'),
    new MemoryChallengePersistence({ enrolled: true, streak: 5, lastReadDate: '2026-06-18' }),
    effects
  );
  assert.equal((await buffer.refresh()).name, 'streak_needs_reading');
  assert.equal((await buffer.openArticle()).name, 'streak_read_today');
  assert.equal(buffer.state.streak, 6);

  const brokenPostEnd = new ReadingChallengeStore(
    new FixedChallengeClock('2026-06-20'),
    new MemoryChallengePersistence({ enrolled: true, streak: 5, lastReadDate: '2026-06-17' }),
    effects
  );
  assert.equal((await brokenPostEnd.refresh()).name, 'challenge_concluded_incomplete');
  assert.equal((await brokenPostEnd.openArticle()).name, 'challenge_concluded_incomplete');

  const removed = new ReadingChallengeStore(
    new FixedChallengeClock('2026-07-28'),
    new MemoryChallengePersistence({ enrolled: true, streak: 3, lastReadDate: '2026-06-01' }),
    effects
  );
  assert.equal((await removed.refresh()).name, 'challenge_removed');
});

test('r/50585 Glance FormExtension widget-host maps bindings, sizes and install gates', async () => {
  const {
    challengeFormBinding, challengeWidgetLayout, smallWidgetSizeFromConstraint, largeWidgetSizeFromHeight,
    challengeCta, isChallengeActive, shouldShowChallengeOnboarding, shouldShowWidgetInstallDialog,
    isChallengeWidgetInstalled, ChallengeWidgetHostRegistry, MemoryChallengeWidgetHostPersistence,
    MemoryChallengePersistence, FixedChallengeClock, ReadingChallengeStore
  } = load('ReadingChallenge');
  assert.equal(challengeWidgetLayout(200), 'small');
  assert.equal(challengeWidgetLayout(320), 'large');
  assert.equal(smallWidgetSizeFromConstraint(120), 'tiny');
  assert.equal(smallWidgetSizeFromConstraint(200), 'compact');
  assert.equal(largeWidgetSizeFromHeight(250), 'full');
  const binding = challengeFormBinding({ name: 'streak_needs_reading', streak: 4 }, 180, 180);
  assert.equal(binding.combination, 'streak_open');
  assert.equal(binding.layout, 'small');
  assert.equal(binding.cta, 'Read');
  assert.match(binding.subtitle, /Day 4/);
  assert.equal(challengeCta({ name: 'not_enrolled', streak: 0 }), 'Join');
  assert.equal(isChallengeActive('2026-05-11'), true);
  assert.equal(isChallengeActive('2026-06-19'), false);

  const hostStore = new ChallengeWidgetHostRegistry(new MemoryChallengeWidgetHostPersistence());
  await hostStore.refresh();
  assert.equal(isChallengeWidgetInstalled(hostStore.snapshot()), false);
  assert.equal(shouldShowChallengeOnboarding(hostStore.snapshot(), '2026-05-15'), true);
  await hostStore.markOnboardingShown();
  assert.equal(shouldShowChallengeOnboarding(hostStore.snapshot(), '2026-05-15'), false);

  const effects = { heartbeats: [], widgets: 0, heartbeat() {}, updateWidget() { this.widgets += 1; } };
  const challenge = new ReadingChallengeStore(
    new FixedChallengeClock('2026-05-15'),
    new MemoryChallengePersistence({ enrolled: true, streak: 2, lastReadDate: '2026-05-14' }),
    effects
  );
  await challenge.refresh();
  assert.equal(
    shouldShowWidgetInstallDialog(hostStore.snapshot(), challenge.preferences(), '2026-05-15', true),
    true
  );
  assert.equal(
    shouldShowWidgetInstallDialog(hostStore.snapshot(), challenge.preferences(), '2026-05-15', false),
    false
  );
  await hostStore.registerForm('form-1');
  assert.equal(isChallengeWidgetInstalled(hostStore.snapshot()), true);
  assert.equal(
    shouldShowWidgetInstallDialog(hostStore.snapshot(), challenge.preferences(), '2026-05-15', true),
    false
  );
  await hostStore.unregisterForm('form-1');
  assert.equal(hostStore.formIds().length, 0);
  const large = challengeFormBinding({ name: 'challenge_completed', streak: 25 }, 360, 220);
  assert.equal(large.layout, 'large');
  assert.equal(large.cta, 'Reward');
  assert.equal(large.sizeName, 'compact');
});

test('Year-in-Review presentation chrome builds deck from history and TopicReadStats', async () => {
  const {
    YIR_YEAR, MIN_READING_ARTICLES, buildYearInReviewModel, buildYirSlides, createYirDeck,
    yirCurrentSlide, yirNext, yirPrev, yirIndicator, isYirAccessible, yirYearBounds,
    YearInReviewController, MemoryYirPersistence
  } = load('YearInReview');
  assert.equal(YIR_YEAR, 2025);
  assert.equal(MIN_READING_ARTICLES, 5);
  const bounds = yirYearBounds(2025);
  assert.ok(bounds.startMillis < bounds.endMillis);
  assert.equal(isYirAccessible('2026-01-15T00:00:00Z', '', null, false), true);
  assert.equal(isYirAccessible('2024-01-15T00:00:00Z', '', null, false), false);
  assert.equal(isYirAccessible('2024-01-15T00:00:00Z', '', null, true), true);

  const history = [];
  for (let i = 0; i < 6; i++) {
    history.push({
      lang: 'en', namespace: '0', apiTitle: 'Article_' + i, timestamp: bounds.startMillis + (i + 1) * 86400000,
      timeSpentSec: 120 + i * 10
    });
  }
  history.push({
    lang: 'en', namespace: '0', apiTitle: 'Article_0', timestamp: bounds.startMillis + 10 * 86400000, timeSpentSec: 60
  });
  const topics = [
    { topic: 'biography', articleCount: 3, timeSpentSec: 400 },
    { topic: 'general-science', articleCount: 2, timeSpentSec: 200 }
  ];
  const model = buildYearInReviewModel(
    { history, savedTitles: ['Ada_Lovelace', 'Grace_Hopper'], userEditsCount: 2 },
    topics,
    2025
  );
  assert.equal(model.localReadingArticlesCount, 6);
  assert.ok(model.totalReadingTimeMinutes >= 12);
  assert.equal(model.localSavedArticlesCount, 2);
  assert.equal(model.localTopVisitedArticles[0].title, 'Article_0');
  assert.equal(model.localTopVisitedArticles[0].visitCount, 2);
  assert.equal(model.localTopTopics[0].topic, 'biography');
  assert.equal(model.isCustomIconUnlocked, true);
  assert.equal(model.largestClusterCountryName, '');

  const slides = buildYirSlides(model, { isLoggedIn: true, isEnglishWiki: true });
  assert.ok(slides.length >= 6);
  assert.equal(slides[0].kind, 'welcome');
  assert.ok(slides.some((row) => row.kind === 'reading_time'));
  assert.ok(slides.some((row) => row.kind === 'top_topics' && row.items[0].includes('biography')));
  assert.ok(slides.some((row) => row.kind === 'highlights'));
  assert.equal(slides.every((row) => typeof row.showDonateInToolbar === 'boolean'), true);
  let deck = createYirDeck(model, slides);
  assert.equal(deck.phase, 'success');
  assert.equal(yirIndicator(deck), '1/' + slides.length);
  assert.equal(yirCurrentSlide(deck).kind, 'welcome');
  deck = yirNext(deck);
  assert.equal(deck.index, 1);
  assert.equal(deck.model.slideViewedCount, 1);
  deck = yirPrev(deck);
  assert.equal(deck.index, 0);

  const controller = new YearInReviewController(new MemoryYirPersistence());
  const opened = await controller.open(
    { history, savedTitles: ['Ada_Lovelace'] },
    topics,
    { isLoggedIn: true, isEnglishWiki: true }
  );
  assert.equal(opened.phase, 'success');
  assert.equal(opened.slides.length, slides.length);
  assert.equal(controller.next().index, 1);
  assert.equal(yirCurrentSlide(controller.viewState()).slideName.length > 0, true);
});

test('Year-in-Review derives geographic candidates from persisted article visits', async () => {
  const { yirGeoPages, yirYearBounds, YearInReviewController, MemoryYirPersistence } = load('YearInReview');
  const bounds = yirYearBounds(2025);
  const start = bounds.startMillis;
  let raw = '';
  const storage = { async read() { return raw; }, async write(value) { raw = value; } };
  const library = new Library(storage);
  await library.open();
  const article = (title, lat, lon, language = 'en') => ({
    language, title, pageId: 1, revision: 1, description: '', thumbnail: '', coordinates: [{ lat, lon }]
  });
  await library.recordVisit(article('Louvre', 48.86, 2.33), 1, start + 3);
  await library.recordVisit({ ...article('Louvre', 48.87, 2.34), displayTitle: '<i>Louvre</i>' }, 4, start + 5);
  await library.recordVisit(article('Louvre', 48.85, 2.34, 'fr'), 1, start + 4);
  await library.recordVisit(article('Louvre', 48.88, 2.35), 1, bounds.endMillis + 1);
  await library.recordVisit(article('Arc de Triomphe', 48.87, 2.3), 1, start + 2);
  await library.recordVisit(article('Eiffel Tower', 48.85, 2.29), 1, start);
  await library.recordVisit(article('Notre-Dame de Paris', 48.85, 2.34), 1, bounds.endMillis);
  await library.recordVisit(article('Another year', 48.85, 2.34), 1, start - 1);
  await library.recordVisit(article('No location', 0, 2.34), 1, start + 6);
  await library.recordVisit(article('Invalid location', 91, 2.34), 1, start + 7);
  await library.recordVisit({ ...article('Mars', 48.85, 2.34), coordinates: [{ lat: 48.85, lon: 2.34, globe: 'mars' }] }, 1, start + 8);

  const reopened = new Library(storage);
  await reopened.open();
  const visits = reopened.snapshot().history;
  const pages = yirGeoPages(visits, bounds.startMillis, bounds.endMillis);
  assert.deepEqual(pages.map(page => page.displayTitle), ['Notre-Dame de Paris', 'Louvre', 'Arc de Triomphe', 'Eiffel Tower']);
  assert.equal(pages[1].geoLat, 48.88, 'current page metadata applies to an in-period visit');
  const repeated = Array.from({ length: 256 }, (_, index) => ({ page: article('Repeated', 48, 2), visited: start + index + 10 }));
  assert.deepEqual(yirGeoPages(repeated.concat(visits.slice(1).filter(visit => visit.visited < start + 10)), start, bounds.endMillis)
    .map(page => page.displayTitle), ['Repeated']);

  const controller = new YearInReviewController(new MemoryYirPersistence());
  const input = { history: [], savedTitles: [], pagesWithCoordinates: pages };
  let geocoderCalls = 0;
  const opened = await controller.open(input, [], { resolveClusterCountryName: async (lat, lon) => {
    geocoderCalls++;
    assert.ok(lat > 48.8 && lat < 49 && lon > 2.2 && lon < 2.4);
    return ' France ';
  } });
  assert.equal(geocoderCalls, 1);
  assert.equal(opened.model.largestClusterCountryName, 'France');
  assert.ok(opened.slides.some(slide => slide.kind === 'geo'));
  const unavailable = await controller.open(input, [], { resolveClusterCountryName: async () => { throw new Error('offline'); } });
  assert.equal(unavailable.phase, 'success');
  assert.equal(unavailable.model.largestClusterArticles.length, 2);
  assert.ok(!unavailable.slides.some(slide => slide.kind === 'geo'));
});

test('Year-in-Review geo cluster, fundraising gates and ScreenDeck chrome deepen', async () => {
  const {
    MIN_ARTICLES_PER_MAP_CLUSTER, YIR_CLUSTER_EPSILON_KM,
    buildYearInReviewModel, buildYirSlides, buildYirGeoSlide, clusterYirLocations, yirCollectiveStats,
    computeLargestYirCluster, createYirDeck, yirCurrentSlide, yirDonateToolbarVisible,
    yirHaversineKm, isYirFundraisingAllowed, YearInReviewController, MemoryYirPersistence,
    DEFAULT_YIR_REMOTE, yirGeoIpCountry, yirFeedAllowsDonation, yirDonationLink
  } = load('YearInReview');
  assert.equal(MIN_ARTICLES_PER_MAP_CLUSTER, 2);
  assert.equal(YIR_CLUSTER_EPSILON_KM, 500);

  // Android LocationClusterer excludes self from neighbors, so minPoints=3 needs ≥4 colocated pages.
  const parisA = { displayTitle: 'Eiffel Tower', geoLat: 48.8584, geoLon: 2.2945, countryName: 'France' };
  const parisB = { displayTitle: 'Louvre', geoLat: 48.8606, geoLon: 2.3376, countryName: 'France' };
  const parisC = { displayTitle: 'Notre-Dame de Paris', geoLat: 48.8530, geoLon: 2.3499, countryName: 'France' };
  const parisD = { displayTitle: 'Arc de Triomphe', geoLat: 48.8738, geoLon: 2.2950, countryName: 'France' };
  const nyc = { displayTitle: 'Statue of Liberty', geoLat: 40.6892, geoLon: -74.0445, countryName: 'United States' };
  const parisPages = [parisA, parisB, parisC, parisD];
  assert.ok(yirHaversineKm(parisA, parisB) < 10);
  assert.ok(yirHaversineKm(parisA, nyc) > 500);

  const clusters = clusterYirLocations(parisPages.concat([nyc]), 500, 3);
  assert.ok(clusters.length >= 1);
  assert.ok(clusters[0].locations.length >= 3);
  assert.ok(clusters[0].centroid);

  const largest = computeLargestYirCluster(parisPages.concat([nyc]));
  assert.equal(largest.countryName, 'France');
  assert.ok(largest.articles.length >= 2);
  assert.ok(largest.topLeft.lat >= largest.bottomRight.lat);

  const remote = Object.assign({}, DEFAULT_YIR_REMOTE, { hideDonateCountryCodes: ['RU', 'CN'] });
  assert.equal(isYirFundraisingAllowed('US', remote), true);
  assert.equal(isYirFundraisingAllowed('RU', remote), false);
  assert.equal(isYirFundraisingAllowed('', remote), true);

  const history = [];
  for (let i = 0; i < 6; i++) {
    history.push({
      lang: 'en', namespace: '0', apiTitle: 'Geo_Article_' + i,
      timestamp: Date.parse('2025-02-0' + String((i % 8) + 1) + 'T12:00:00Z'),
      timeSpentSec: 90
    });
  }
  const model = buildYearInReviewModel(
    {
      history,
      savedTitles: ['Ada_Lovelace'],
      pagesWithCoordinates: parisPages.concat([nyc]),
      userEditsCount: 0
    },
    [{ topic: 'architecture', articleCount: 2, timeSpentSec: 180 }],
    2025
  );
  assert.equal(model.largestClusterCountryName, 'France');
  assert.ok(model.largestClusterArticles.length >= 2);

  const geoSlide = buildYirGeoSlide(model, { isLoggedIn: true, isEnglishWiki: true, isFundraisingAllowed: true });
  assert.ok(geoSlide);
  assert.equal(geoSlide.kind, 'geo');
  assert.match(geoSlide.slideName, /_readgeo$/);
  assert.match(geoSlide.headline, /France/);
  assert.deepEqual(geoSlide.map.pages.map(page => page.displayTitle),
    ['Eiffel Tower', 'Louvre', 'Notre-Dame de Paris', 'Arc de Triomphe', 'Statue of Liberty']);
  assert.equal(geoSlide.map.topLeft.lon, largest.topLeft.lon);
  assert.equal(geoSlide.map.bottomRight.lon, largest.bottomRight.lon);
  const extended = parisPages.concat(Array.from({ length: 40 }, (_, index) => ({
    displayTitle: 'Additional place ' + index, geoLat: 40.7, geoLon: -74 + index / 100
  })));
  assert.equal(buildYearInReviewModel({ history, savedTitles: [], pagesWithCoordinates: extended }, []).mapPages.length, 32);

  const dateLine = [179.5, -179.8, 179.8, -179.5].map((lon, index) => ({
    displayTitle: 'Date line ' + index, geoLat: 51.5, geoLon: lon
  }));
  const acrossDateLine = computeLargestYirCluster(dateLine);
  assert.equal(acrossDateLine.topLeft.lon, -179.5);
  assert.equal(acrossDateLine.bottomRight.lon, 179.5);

  const withDonate = buildYirSlides(model, { isLoggedIn: true, isEnglishWiki: true, isFundraisingAllowed: true });
  assert.ok(withDonate.some((row) => row.kind === 'geo'));
  const guest = buildYirSlides(model, { isLoggedIn: false, isEnglishWiki: true });
  assert.equal(buildYirGeoSlide(model, { isLoggedIn: false }), null);
  assert.ok(guest.every((row) => ['welcome', 'saved', 'highlights'].includes(row.kind) && row.items.length === 0));
  const collective = yirCollectiveStats(JSON.stringify({commonv1:{
    yir:[{year:2026, hoursReadEN:999}, {year:2025, hoursReadEN:120, topReadEN:['Public article', ''], savedArticlesApps:42, edits:-1}],
    yirv3:{year:2025,hoursReadEN:999},
  }}));
  assert.ok(collective);
  assert.equal(collective.hoursReadEN,120);
  assert.equal(collective.edits,0);
  assert.equal(yirCollectiveStats(JSON.stringify({commonv1:{yirv3:{year:2025}}})),null);
  const guestCollective = buildYirSlides(model,{isLoggedIn:false,isEnglishWiki:true,collective});
  assert.ok(guestCollective.some((row) => row.items.includes('Public article')));
  assert.ok(guestCollective.some((row) => row.headline.includes('42 saved articles')));
  assert.ok(guestCollective.every((row) => !row.map && !JSON.stringify(row).includes('France')));
  const deviceFeed = yirCollectiveStats(fs.readFileSync(path.join(__dirname, 'year_in_review_guest_feed.json'), 'utf8'));
  const publicSlides = buildYirSlides(model, {isLoggedIn:false, isEnglishWiki:true, collective:deviceFeed});
  assert.equal(publicSlides[3].slideName, 'lo_en_changes');
  assert.equal(publicSlides[3].headline, '96 edits');
  assert.match(publicSlides[3].body, /82 of those changes on English Wikipedia/);
  assert.equal(publicSlides[4].slideName, 'lo_en_bytes');
  assert.ok(publicSlides.at(-1).items.includes('English Wikipedia edits: 82'));
  const restrictedFeed = JSON.stringify({commonv1:{yir:[
    {year:2026, hideDonateCountryCodes:[]}, {year:2025, hideDonateCountryCodes:['FR']}
  ]}});
  assert.equal(yirGeoIpCountry('FR:IDF:Paris:48.86:2.34:v4'), 'FR');
  assert.equal(yirGeoIpCountry('FR:IDF:Paris:unknown:2.34:v4'), '');
  assert.equal(yirFeedAllowsDonation(restrictedFeed, 'FR'), false);
  assert.equal(yirFeedAllowsDonation(restrictedFeed, 'US'), true);
  assert.equal(yirFeedAllowsDonation('{"commonv1":{"yir":[]}}', 'FR'), false);
  const guestReward = publicSlides.find((row) => row.kind === 'custom_icon');
  assert.equal(guestReward.slideName, 'lo_en_nondonoricon');
  assert.equal(guestReward.showDonateButton, true);
  assert.equal(yirDonateToolbarVisible(guestReward), false);
  assert.equal(new URL(yirDonationLink(guestReward, 'en', 'FR')).searchParams.get('wmf_source'),
    'enFR_appmenu_yir_lo_en_nondonoricon_Android');
  const blockedGuest = buildYirSlides(model, {isLoggedIn:false, isEnglishWiki:true, collective:deviceFeed,
    isFundraisingAllowed:yirFeedAllowsDonation(restrictedFeed, 'FR')});
  assert.ok(blockedGuest.every((row) => !row.allowDonate && row.kind !== 'custom_icon'));
  assert.equal(withDonate.filter((row) => row.kind === 'highlights')[0].showDonateInToolbar, false);
  assert.equal(withDonate[0].allowDonate, true);
  assert.equal(withDonate[0].showDonateInToolbar, true);

  const withoutDonate = buildYirSlides(model, {
    isLoggedIn: true, isEnglishWiki: true, isFundraisingAllowed: false, geoCountry: 'RU'
  });
  assert.equal(withoutDonate.every((row) => row.allowDonate === false), true);
  assert.equal(withoutDonate[0].allowDonate, false);
  assert.equal(yirDonateToolbarVisible(withoutDonate[0]), false);
  assert.equal(yirDonateToolbarVisible(withDonate[0]), true);

  const controller = new YearInReviewController(new MemoryYirPersistence());
  assert.equal(controller.phase(), 'idle');
  const opened = await controller.open(
    { history, savedTitles: [], pagesWithCoordinates: parisPages.concat([nyc]) },
    [],
    { isLoggedIn: true, isEnglishWiki: true, isFundraisingAllowed: true }
  );
  assert.equal(opened.phase, 'success');
  assert.equal(controller.phase(), 'success');
  assert.ok(opened.slides.some((row) => row.kind === 'geo'));
  assert.equal(yirCurrentSlide(opened).kind, 'welcome');
  const deck = createYirDeck(model, withDonate, 'loading');
  assert.equal(deck.phase, 'loading');
  assert.equal(yirCurrentSlide(deck), null);
});

test('Year-in-Review map supplies unclustered pins and fixed bounds to the shared renderer', () => {
  const script = fs.readFileSync(path.join(__dirname, '../harmony/entry/src/main/resources/rawfile/places/places.js'), 'utf8');
  const events = [], handlers = new Map(), layers = [];
  let mapOptions, sourceId, sourceData;
  class ReviewMap {
    constructor(options) { mapOptions = JSON.parse(JSON.stringify(options)); }
    addControl(control, position) { assert.equal(control.compact, true); assert.equal(position, 'bottom-left'); }
    on(type, callback) { handlers.set(type, callback); }
    once(type, callback) { handlers.set(type, callback); }
    addSource(id, source) { sourceId = id; sourceData = JSON.parse(JSON.stringify(source)); }
    addLayer(layer) { layers.push(layer.id); }
  }
  const window = { WikipediaPlacesBridge: { postMessage: value => events.push(JSON.parse(value)) } };
  const document = { getElementById: () => ({ setAttribute() {} }) };
  class AttributionControl { constructor(options) { this.compact = options.compact; } }
  vm.runInNewContext(script, { window, document, maplibregl: { Map: ReviewMap, AttributionControl } });
  window.WikipediaPlaces.review({ dark: true, images: false, data: {
    topLeft: { lat: 52, lon: -179.5 }, bottomRight: { lat: 51, lon: 179.5 },
    pages: [{ geoLat: 52, geoLon: 179.5 }, { geoLat: 51, geoLon: -179.5 }]
  } });
  assert.deepEqual(mapOptions.bounds, [[179.5, 51], [180.5, 52]]);
  assert.equal(mapOptions.interactive, false);
  assert.equal(mapOptions.style, 'openfreemap-dark.json');
  handlers.get('load')();
  assert.equal(sourceId, 'wiki-review');
  assert.equal(sourceData.cluster, undefined);
  assert.deepEqual(sourceData.data.features.map(feature => feature.geometry.coordinates), [[179.5, 52], [-179.5, 51]]);
  assert.deepEqual(layers, ['wiki-review-pin', 'wiki-review-letter', 'wiki-review-photo']);
  handlers.get('idle')();
  assert.deepEqual(events, [{ type: 'ready', value: true }, { type: 'review-ready', value: 2 }]);
});

test('r/50574 hybrid search merges concurrent lexical/semantic, retries, rates and opts out', async () => {
  const {
    HybridSearchController, HybridSearchViewModel, HttpHybridSearchLeaf,
    hybridEligible, hybridLanguageSupported, lexicalSearchUrl, semanticSearchUrl,
    mapLexicalResults, mapSemanticResults
  } = load('HybridSearch');
  assert.equal(hybridLanguageSupported('fr'), true);
  assert.equal(hybridLanguageSupported('en'), false);
  assert.equal(hybridEligible({ language: 'fr', experimentGroup: 'lexicalsemantic', remoteEnabled: true, hybridEnabled: true, query: 'Paris' }), true);
  assert.equal(hybridEligible({ language: 'fr', experimentGroup: 'control', remoteEnabled: true, hybridEnabled: true, query: 'Paris' }), false);
  assert.equal(semanticSearchUrl('Paris', 'fr'), 'https://semantic-search.wmcloud.org/api/search?query=Paris&k=3&table=frwiki_sections&include_text=true');
  assert.match(lexicalSearchUrl('Paris', 'fr', 'prefix'), /gsrwhat=prefix&gsrsearch=Paris$/);
  assert.deepEqual(mapSemanticResults({ semantic_search_results: [{ page_title: 'History_of_Paris', section_header: 'Origins' }] }), ['History_of_Paris#Origins']);
  assert.deepEqual(mapLexicalResults({ query: { pages: { a: { title: 'Paris', index: 2 }, b: { title: 'Paris Commune', index: 1 } } } }), ['Paris_Commune', 'Paris']);

  const calls = [];
  const leaf = {
    async prefix(query, language) { calls.push(['prefix', query, language]); return ['Paris']; },
    async fullText(query, language) { calls.push(['fullText', query, language]); return ['Paris_Commune']; },
    async semantic(query, language) { calls.push(['semantic', query, language]); return ['History_of_Paris#Origins']; }
  };
  const vm = new HybridSearchViewModel(leaf);
  const both = await vm.search('Paris', 'fr');
  assert.equal(both.phase, 'success');
  // Prefix under capacity 3 fills remaining slots from full-text, then dedupes.
  assert.deepEqual(both.lexicalTitles, ['Paris', 'Paris_Commune']);
  assert.deepEqual(both.semanticTitles, ['History_of_Paris#Origins']);
  assert.equal(both.notice, undefined);
  assert.ok(calls.some(c => c[0] === 'prefix') && calls.some(c => c[0] === 'fullText') && calls.some(c => c[0] === 'semantic'));
  const saturated = {
    async prefix() { return ['A', 'B', 'C']; },
    async fullText() { throw new Error('fullText must not run when prefix is saturated'); },
    async semantic() { return ['S#x']; }
  };
  assert.deepEqual((await new HybridSearchViewModel(saturated).search('q', 'fr')).lexicalTitles, ['A', 'B', 'C']);

  const failing = {
    async prefix() { throw new Error('prefix failed'); },
    async fullText() { return []; },
    async semantic() { throw new Error('semantic failed'); }
  };
  const errorState = await new HybridSearchViewModel(failing).search('Paris', 'fr');
  assert.equal(errorState.phase, 'error');
  assert.equal(errorState.retryAvailable, true);

  let attempts = 0;
  const recovering = {
    async prefix() { attempts += 1; if (attempts === 1) throw new Error('prefix failed'); return ['Paris']; },
    async fullText() { return []; },
    async semantic() { if (attempts === 1) throw new Error('semantic failed'); return ['History_of_Paris#Origins']; }
  };
  const recoverVm = new HybridSearchViewModel(recovering);
  await recoverVm.search('Paris', 'fr');
  const recovered = await recoverVm.retry();
  assert.equal(recovered.phase, 'success');
  assert.deepEqual(recovered.lexicalTitles, ['Paris']);

  const semanticOnly = {
    async prefix() { throw new Error('prefix failed'); },
    async fullText() { return []; },
    async semantic() { return ['History_of_Paris#Origins']; }
  };
  const fallback = await new HybridSearchViewModel(semanticOnly).search('Paris', 'fr');
  assert.equal(fallback.phase, 'success');
  assert.equal(fallback.notice, 'lexical_empty');
  assert.deepEqual(fallback.semanticTitles, ['History_of_Paris#Origins']);

  let raw = '';
  const storage = { async read() { return raw; }, async write(value) { raw = value; } };
  const feedback = [];
  let standard = '';
  const controller = await HybridSearchController.create(
    storage,
    { language: 'fr', experimentGroup: 'semanticlexical', remoteEnabled: true, hybridEnabled: true, query: 'Paris' },
    {
      async prefix() { return ['Paris']; },
      async fullText() { return []; },
      async semantic() { return ['History_of_Paris#Origins', 'Paris_agreement#Background']; }
    },
    { async submit(payload) { feedback.push(payload); } },
    { request(query) { standard = query; } }
  );
  controller.openHybrid();
  assert.equal(controller.mode, 'hybrid');
  await controller.submit();
  assert.deepEqual(controller.sections(), ['semantic', 'lexical']);
  await controller.rate('Paris_agreement#Background', 1, true);
  assert.deepEqual(feedback[0], { elementId: 'thumb_up', query: 'Paris', position: 2, title: 'Paris_agreement#Background' });
  await controller.optOut();
  assert.equal(controller.mode, 'standard');
  assert.equal(standard, 'Paris');
  assert.equal(JSON.parse(raw).hybridEnabled, false);
  const httpLeaf = new HttpHybridSearchLeaf({
    async getJson(url) {
      if (url.includes('semantic-search.wmcloud.org')) {
        assert.equal(url, semanticSearchUrl('Paris', 'fr'));
        return { semantic_search_results: [{ page_title: 'History_of_Paris', section_header: 'Origins' }] };
      }
      if (url.includes('gsrwhat=prefix')) return { query: { pages: [{ title: 'Paris', index: 1 }] } };
      return { query: { pages: [] } };
    }
  });
  assert.deepEqual(await httpLeaf.semantic('Paris', 'fr'), ['History_of_Paris#Origins']);
  assert.deepEqual(await httpLeaf.prefix('Paris', 'fr'), ['Paris']);
});

test('WebM gallery player accepts only trusted media and validates lifecycle events',()=>{
 const {webVideo,videoHtml,videoEvent,videoSeekScript,videoToggleFullscreenScript,videoCaptionsToggleScript,trustedTimedText}=load('VideoPlayer');assert(webVideo('https://upload.wikimedia.org/a.webm'));assert(!webVideo('https://upload.wikimedia.org/a.mp4'));
 const html=videoHtml('https://upload.wikimedia.org/a.webm?x=1&y=2');assert(html.includes('a.webm?x=1&amp;y=2'));assert(html.includes("default-src 'none'"));assert(html.includes('controls playsinline'));assert(html.includes("addEventListener('seeked'"));assert.throws(()=>videoHtml('file:///private/movie.webm'),/Unsupported/);
 const track='https://commons.wikimedia.org/w/api.php?action=timedtext&title=File%3AA.webm&lang=en&trackformat=vtt&origin=%2A';
 assert(trustedTimedText(track));assert(!trustedTimedText('https://evil.example/w/api.php?action=timedtext&lang=en'));
 const captioned=videoHtml('https://upload.wikimedia.org/a.webm',0,[{src:track,kind:'subtitles',srclang:'en',label:'English'},{src:'https://evil.example/x.vtt',kind:'subtitles',srclang:'xx',label:'Bad'}],'en',true);
 assert(captioned.includes('<track kind="subtitles"'));assert(captioned.includes('action=timedtext'));assert(captioned.includes(' default>'));assert(!captioned.includes('evil.example'));
 assert.match(videoCaptionsToggleScript(false),/mode='disabled'/);assert.match(videoCaptionsToggleScript(true),/mode='showing'/);
 const prefix='wikipedia-media://event/';assert.deepEqual(videoEvent(prefix+encodeURIComponent(JSON.stringify({type:'position',time:2.5,code:0}))),{type:'position',time:2.5,code:0});
 assert.deepEqual(videoEvent(prefix+encodeURIComponent(JSON.stringify({type:'seeked',time:15,code:0}))),{type:'seeked',time:15,code:0});
 assert.deepEqual(videoEvent(prefix+encodeURIComponent(JSON.stringify({type:'captions',time:1,code:1}))),{type:'captions',time:1,code:1});
 assert.equal(videoEvent('https://example.org'),null);
 assert.match(videoSeekScript(-10),/currentTime\+\(-10\)/);assert.match(videoSeekScript(10),/currentTime\+\(10\)/);assert.throws(()=>videoSeekScript(Number.NaN),/Invalid/);
 assert.match(videoToggleFullscreenScript(),/requestFullscreen/);
 for(const value of [{type:'position',time:-1,code:0},{type:'open',time:0,code:0},{type:'error',time:0,code:999},{type:'playing',time:'2',code:0}])assert.throws(()=>videoEvent(prefix+encodeURIComponent(JSON.stringify(value))),/Invalid/);
});

test('product profile first_version gates later-ref entries; later_ref keeps them', () => {
  const {
    DEFAULT_PRODUCT_PROFILE,
    FIRST_VERSION_ANDROID_COMMIT,
    FIRST_VERSION_ANDROID_REF,
    FIRST_VERSION_BLOCKED_ENTRY_IDS,
    FIRST_VERSION_ALLOWED_ENTRY_IDS,
    assertCapability,
    capabilityEnabled,
    entryIdReachable,
    gatedCapabilities,
    productProfileSnapshot,
    resetProductProfile,
    setActiveProductProfile
  } = load('ProductProfile');

  assert.equal(DEFAULT_PRODUCT_PROFILE, 'first_version');
  assert.equal(FIRST_VERSION_ANDROID_REF, 'r/50566-r-2026-02-04');
  assert.equal(FIRST_VERSION_ANDROID_COMMIT, '6a085362ecf74ff69a3abf689038ba2882976c07');

  resetProductProfile('first_version');
  assert.equal(capabilityEnabled('year_in_review_base'), true);
  assert.equal(capabilityEnabled('hybrid_search'), false);
  assert.equal(capabilityEnabled('reading_challenge'), false);
  assert.equal(capabilityEnabled('interest_selection'), false);
  assert.equal(capabilityEnabled('article_topics'), false);
  assert.equal(capabilityEnabled('save_article_sheet'), false);
  assert.equal(capabilityEnabled('yir_fundraising'), true);
  assert.deepEqual(
    gatedCapabilities('first_version').sort(),
    ['article_topics', 'hybrid_search', 'interest_selection', 'reading_challenge', 'save_article_sheet'].sort()
  );
  assert.throws(() => assertCapability('hybrid_search'), /Capability gated/);
  assert.throws(() => assertCapability('reading_challenge'), /Capability gated/);
  assert.throws(() => assertCapability('interest_selection'), /Capability gated/);
  assert.throws(() => assertCapability('article_topics'), /Capability gated/);
  assert.throws(() => assertCapability('save_article_sheet'), /Capability gated/);
  assert.doesNotThrow(() => assertCapability('yir_fundraising'));
  assert.doesNotThrow(() => assertCapability('year_in_review_base'));

  for (const entryId of FIRST_VERSION_BLOCKED_ENTRY_IDS) {
    assert.equal(entryIdReachable(entryId, 'first_version'), false, entryId + ' must be unreachable on first_version');
  }
  for (const entryId of FIRST_VERSION_ALLOWED_ENTRY_IDS) {
    assert.equal(entryIdReachable(entryId, 'first_version'), true, entryId + ' must stay reachable on first_version');
  }
  const firstSnap = productProfileSnapshot('first_version');
  assert.equal(firstSnap.id, 'first_version');
  assert.equal(firstSnap.capabilities.hybrid_search, false);
  assert.equal(firstSnap.capabilities.year_in_review_base, true);
  assert.ok(firstSnap.blockedEntryIds.includes('search-hybrid'));
  assert.ok(firstSnap.blockedEntryIds.includes('reading-challenge'));
  assert.ok(firstSnap.blockedEntryIds.includes('feed-interests'));
  assert.ok(firstSnap.blockedEntryIds.includes('article-topics'));
  assert.ok(firstSnap.blockedEntryIds.includes('save-article-sheet'));
  assert.ok(!firstSnap.blockedEntryIds.includes('yir-donate-toolbar'));

  setActiveProductProfile('later_ref');
  assert.equal(capabilityEnabled('hybrid_search'), true);
  assert.equal(capabilityEnabled('reading_challenge'), true);
  assert.equal(capabilityEnabled('interest_selection'), true);
  assert.equal(capabilityEnabled('article_topics'), true);
  assert.equal(capabilityEnabled('save_article_sheet'), true);
  assert.equal(capabilityEnabled('yir_fundraising'), true);
  assert.equal(gatedCapabilities('later_ref').length, 0);
  assert.doesNotThrow(() => assertCapability('hybrid_search'));
  assert.equal(entryIdReachable('search-hybrid', 'later_ref'), true);
  assert.equal(entryIdReachable('reading-challenge', 'later_ref'), true);
  assert.equal(productProfileSnapshot('later_ref').blockedEntryIds.length, 0);

  resetProductProfile('first_version');
});

test('ConnectionStateMonitor caches 1-minute probes, dispatches transitions, enqueues sync and handles probe errors', () => {
  const { ConnectionStateMonitor } = load('Connectivity');
  let clock = 100_000;
  let probeOnline = true;
  let probeCalls = 0;
  let registerCalls = 0;
  let syncEnqueues = 0;
  const telemetryStates = [];
  const events = [];
  let triggerAvailable = null;
  let triggerLost = null;

  const monitor = new ConnectionStateMonitor({
    now: () => clock,
    onEnqueueSavedPageSync: () => { syncEnqueues += 1; },
    onTelemetryToggle: (online) => { telemetryStates.push(online); },
    probe: {
      isInternetAvailable: () => {
        probeCalls += 1;
        return probeOnline;
      },
      registerNetworkListener: (onAvailable, onLost) => {
        registerCalls += 1;
        triggerAvailable = onAvailable;
        triggerLost = onLost;
      },
    },
  });

  const cb = {
    onGoOnline: () => events.push('online'),
    onGoOffline: () => events.push('offline'),
  };
  monitor.registerCallback(cb);
  monitor.enable();
  assert.equal(registerCalls, 1);
  assert.equal(probeCalls, 1);
  // enable() leaves lastCheckedMillis = 0, so the first isOnline() probe refreshes and caches.
  assert.equal(monitor.isOnline(), true);
  assert.equal(probeCalls, 2);
  // Within 60_000 ms threshold, isOnline() uses cached state without re-probing.
  clock += 30_000;
  probeOnline = false;
  assert.equal(monitor.isOnline(), true);
  assert.equal(probeCalls, 2);

  // Past 60_000 ms threshold, isOnline() re-probes and emits offline transition without enqueuing sync.
  clock += 40_000;
  assert.equal(monitor.isOnline(), false);
  assert.equal(probeCalls, 3);
  assert.deepEqual(events, ['offline']);
  assert.equal(syncEnqueues, 0);

  // Native network callbacks trigger online transition and enqueue saved-page sync.
  triggerAvailable();
  assert.equal(monitor.isOnline(), true);
  assert.deepEqual(events, ['offline', 'online']);
  assert.equal(syncEnqueues, 1);

  monitor.unregisterCallback(cb);
  assert.equal(monitor.callbackCount(), 0);
  triggerLost();
  assert.equal(monitor.isOnline(), false);
  assert.deepEqual(events, ['offline', 'online']);
  assert.equal(telemetryStates[telemetryStates.length - 1], false);

  // Probe registration or check exception falls back to online, matching upstream.
  const failingMonitor = new ConnectionStateMonitor({
    probe: {
      isInternetAvailable: () => { throw new Error('ConnectivityManager failure'); },
      registerNetworkListener: () => { throw new Error('TooManyRequestsException'); },
    },
  });
  failingMonitor.enable();
  assert.equal(failingMonitor.isOnline(), true);
});

test('PageImageStore and Library persist composite namespace keys, timeSpent accumulation, metadata and clear', async () => {
  const { PageImageStore } = load('PageImages');
  const store = new PageImageStore();
  store.upsertForTimeSpent('en', '0', 'Ada_Lovelace', 'https://upload.wikimedia.org/ada.jpg', 'Mathematician', 12);
  store.upsertForTimeSpent('EN', '0', 'Ada Lovelace', 'ignored', 'ignored', 8);
  store.upsertForMetadata('en', '0', 'Ada Lovelace', 'https://upload.wikimedia.org/ada-hi.jpg', 'English mathematician', 51.5, -0.1);
  store.upsertForMetadata('en', '14', 'Ada_Lovelace', null, 'Category', null, null);

  const mainItems = store.findItemsBy('en', '0', 'Ada Lovelace');
  assert.equal(mainItems.length, 1);
  assert.equal(mainItems[0].timeSpentSec, 20);
  assert.equal(mainItems[0].imageName, 'https://upload.wikimedia.org/ada-hi.jpg');
  assert.equal(mainItems[0].description, 'English mathematician');
  assert.equal(mainItems[0].geoLat, 51.5);
  assert.equal(mainItems[0].geoLon, -0.1);

  const catItems = store.findItemsBy('en', '14', 'Ada Lovelace');
  assert.equal(catItems.length, 1);
  assert.equal(catItems[0].timeSpentSec, 0);
  assert.equal(catItems[0].geoLat, 0);
  assert.equal(store.getAllPageImages().length, 2);

  let raw = '';
  const storage = { read: async () => raw, write: async (v) => { raw = v; } };
  const lib1 = new Library(storage);
  await lib1.open();
  await lib1.upsertPageImageTimeSpent('fr', '0', 'Paris', 'paris.jpg', 'Capitale', 15);
  await lib1.upsertPageImageMetadata('fr', '0', 'Paris', 'paris-v2.jpg', 'Ville', 48.8566, 2.3522);

  const lib2 = new Library(storage);
  await lib2.open();
  const persisted = lib2.findPageImages('fr', '0', 'Paris');
  assert.equal(persisted.length, 1);
  assert.equal(persisted[0].timeSpentSec, 15);
  assert.equal(persisted[0].imageName, 'paris-v2.jpg');
  assert.equal(persisted[0].geoLat, 48.8566);

  await lib2.clearPageImages();
  assert.equal(lib2.pageImages().length, 0);
});

test('Donate and DonationReminderHelper match upstream amount parsing, eligibility, reminder cap and persistence', async () => {
  const {
    DONATION_REMINDER_END_EPOCH_DAY,
    defaultDonationReminderConfig,
    parseDonateAmount,
    isDonationReminderEnabled,
    hasActiveDonationReminder,
    recordArticleVisitForReminder,
    consumeReminderPrompt,
    dismissDonationReminder,
    resolveDonateCampaignId,
    resolveDonateFlowAction,
  } = load('Donate');

  assert.equal(parseDonateAmount('12.50'), 12.5);
  assert.equal(parseDonateAmount('12,50'), 12.5);
  assert.equal(parseDonateAmount('abc'), 0);
  assert.equal(resolveDonateFlowAction(false), 'external_webpay');
  assert.equal(resolveDonateFlowAction(true), 'show_options');
  assert.equal(resolveDonateCampaignId(undefined, 'GB', true), 'appmenu_reminderB');
  assert.equal(resolveDonateCampaignId('yir25', 'CA', false), 'yir25_reminderA');
  assert.equal(resolveDonateCampaignId('yir25', 'JP', true), 'yir25');

  const activeDay = DONATION_REMINDER_END_EPOCH_DAY - 1;
  assert.equal(isDonationReminderEnabled('GB', activeDay, true, false), true);
  assert.equal(isDonationReminderEnabled('DE', activeDay, true, false), false);
  assert.equal(isDonationReminderEnabled('GB', DONATION_REMINDER_END_EPOCH_DAY + 1, true, false), false);
  assert.equal(isDonationReminderEnabled('GB', activeDay, false, false), false);

  let cfg = defaultDonationReminderConfig();
  cfg.userEnabled = true;
  cfg.setupTimestamp = 1700000000;
  cfg.articleFrequency = 2;
  cfg.donateAmount = 5;

  // Visits under 5s in prod do not count.
  cfg = recordArticleVisitForReminder(cfg, 3, true, false);
  assert.equal(cfg.articleVisit, 0);
  cfg = recordArticleVisitForReminder(cfg, 6, true, false);
  assert.equal(cfg.articleVisit, 1);
  assert.equal(cfg.isReminderReady, false);

  // Second qualifying visit activates reminder and increments goalReachedCount.
  cfg = recordArticleVisitForReminder(cfg, 8, true, false);
  assert.equal(cfg.articleVisit, 0);
  assert.equal(cfg.isReminderReady, true);
  assert.equal(cfg.goalReachedCount, 1);
  assert.equal(hasActiveDonationReminder(cfg, 'AU', false), true);

  // Max 2 prompts, at most once per day.
  const first = consumeReminderPrompt(cfg, activeDay, true);
  assert.equal(first.shown, true);
  assert.equal(first.config.timesReminderShown, 1);
  assert.equal(first.config.isReminderReady, true);
  const sameDay = consumeReminderPrompt(first.config, activeDay, true);
  assert.equal(sameDay.shown, false);

  const second = consumeReminderPrompt(first.config, activeDay + 1, true);
  assert.equal(second.shown, true);
  assert.equal(second.config.timesReminderShown, 2);
  assert.equal(second.config.isReminderReady, false);

  const dismissed = dismissDonationReminder(first.config);
  assert.equal(dismissed.isReminderReady, false);

  let raw = '';
  const storage = { read: async () => raw, write: async (v) => { raw = v; } };
  const lib1 = new Library(storage);
  await lib1.open();
  await lib1.setDonationReminderConfig(first.config);
  const lib2 = new Library(storage);
  await lib2.open();
  assert.deepEqual(lib2.donationReminderConfig(), first.config);
});

test('MediaWiki retries CSRF POST once on badtoken, caps consecutive badtoken at one retry, and does not retry editconflict', async () => {
  let tokenSeq = 0;
  let editPosts = [];
  let mode = 'recover';
  const wiki = new MediaWiki({
    async request(url, method, body) {
      if (method === 'GET' && url.includes('meta=tokens')) {
        tokenSeq += 1;
        return { status: 200, body: JSON.stringify({ query: { tokens: { csrftoken: 'tok-' + tokenSeq + '+\\' } } }) };
      }
      if (method === 'POST') {
        const params = new URLSearchParams(body);
        editPosts.push(params.get('token'));
        if (mode === 'recover' && params.get('token') === 'tok-1+\\') {
          return { status: 200, body: JSON.stringify({ error: { code: 'badtoken', info: 'Invalid CSRF token.' } }) };
        }
        if (mode === 'always-badtoken') {
          return { status: 200, body: JSON.stringify({ error: { code: 'badtoken', info: 'Still invalid.' } }) };
        }
        if (mode === 'editconflict') {
          return { status: 200, body: JSON.stringify({ error: { code: 'editconflict', info: 'Edit conflict.' } }) };
        }
        return { status: 200, body: JSON.stringify({ edit: { result: 'Success', newrevid: 99, title: 'Earth' } }) };
      }
      throw new Error('Unexpected request: ' + method + ' ' + url);
    },
    async clearSession() {},
  });

  const outcome = await wiki.submitEdit({ language: 'en', title: 'Earth' }, 'body', 'summary', 10);
  assert.equal(outcome.revision, 99);
  assert.equal(tokenSeq, 2);
  assert.deepEqual(editPosts, ['tok-1+\\', 'tok-2+\\']);

  mode = 'always-badtoken';
  editPosts = [];
  const beforeAlways = tokenSeq;
  await assert.rejects(
    () => wiki.submitEdit({ language: 'en', title: 'Earth' }, 'body', 'summary', 10),
    /^Error: badtoken:/
  );
  assert.equal(tokenSeq - beforeAlways, 2);
  assert.equal(editPosts.length, 2);

  mode = 'editconflict';
  editPosts = [];
  const beforeConflict = tokenSeq;
  await assert.rejects(
    () => wiki.submitEdit({ language: 'en', title: 'Earth' }, 'body', 'summary', 10),
    /^Error: EDIT_CONFLICT$/
  );
  assert.equal(tokenSeq - beforeConflict, 1);
  assert.equal(editPosts.length, 1);
});

test('JsonUtil encodes/decodes leniently and serializes ISO dates, local date-times, locations and URIs', () => {
  const {
    encodeJson,
    decodeJson,
    serializeIsoDate,
    deserializeIsoDate,
    serializeLocalDateTime,
    deserializeLocalDateTime,
    serializeLocation,
    deserializeLocation,
    serializeUri,
    deserializeUri,
  } = load('JsonUtil');

  const raw = encodeJson({ a: 1, b: 'ok' });
  assert.deepEqual(decodeJson(raw), { a: 1, b: 'ok' });
  assert.equal(decodeJson(''), null);
  assert.equal(decodeJson('{bad json'), null);

  const iso = serializeIsoDate(1700000000000);
  assert.equal(deserializeIsoDate(iso), 1700000000000);
  assert.equal(deserializeIsoDate('not-a-date'), null);

  const ldt = serializeLocalDateTime(new Date(2026, 11, 16, 11, 30, 45).getTime());
  assert.equal(ldt, '2026-12-16T11:30:45');
  assert.equal(deserializeLocalDateTime(ldt), new Date(2026, 11, 16, 11, 30, 45).getTime());
  assert.equal(deserializeLocalDateTime('2026-13-99T00:00:00'), null);

  const locJson = serializeLocation({ lat: 48.8566, lon: 2.3522, provider: 'gps' });
  assert.deepEqual(deserializeLocation(locJson), { lat: 48.8566, lon: 2.3522, provider: 'gps' });
  assert.equal(deserializeLocation('{"lat":"bad"}'), null);

  assert.equal(serializeUri(' https://en.wikipedia.org/wiki/Earth '), 'https://en.wikipedia.org/wiki/Earth');
  assert.equal(deserializeUri('https://en.wikipedia.org/wiki/Earth'), 'https://en.wikipedia.org/wiki/Earth');
  assert.equal(deserializeUri('/relative/path'), null);
});

test('EnumCodeMap resolves numeric codes, falls back safely and rejects missing codes', () => {
  const { EnumCodeMap } = load('EnumCode');
  const make = (c, name) => ({ code: () => c, name });
  const light = make(0, 'light');
  const dark = make(1, 'dark');
  const sepia = make(3, 'sepia');
  const map = new EnumCodeMap([light, dark, sepia]);

  assert.equal(map.size(), 3);
  assert.equal(map.get(1), dark);
  assert.equal(map.getOrDefault(99, light), light);
  assert.throws(() => map.get(99), /EnumCodeMap missing code: 99/);
  assert.deepEqual(map.values().map((x) => x.name), ['light', 'dark', 'sepia']);
});

test('RichText strips style/script blocks, parses formatting/no-underline links and removes safe ranges', () => {
  const { stripHtml, parseRichText, removeUnderlinesAndMakeBold, removeRange } = load('RichText');

  assert.equal(
    stripHtml('<style>.x{color:red}</style><p>Hello <b>Earth</b> &amp; <script>alert(1)</script>Mars</p>'),
    'Hello Earth & Mars'
  );

  const spans = parseRichText('See <b>bold</b>, <i>ital</i>, <u>under</u>, and <a href="https://en.wikipedia.org/wiki/Earth">Earth</a>.');
  const boldSpan = spans.find((s) => s.text === 'bold');
  const italSpan = spans.find((s) => s.text === 'ital');
  const underSpan = spans.find((s) => s.text === 'under');
  const linkSpan = spans.find((s) => s.href !== null);
  assert.equal(boldSpan.bold, true);
  assert.equal(italSpan.italic, true);
  assert.equal(underSpan.underline, true);
  assert.equal(linkSpan.text, 'Earth');
  assert.equal(linkSpan.underline, false);

  const boldLinks = removeUnderlinesAndMakeBold(spans);
  const boldLink = boldLinks.find((s) => s.href !== null);
  assert.equal(boldLink.bold, true);
  assert.equal(boldLink.underline, false);

  assert.equal(removeRange('abcdef', 2, 4), 'aef');
  assert.equal(removeRange('abcdef', 0, 2), 'abcdef');
  assert.equal(removeRange('abcdef', 2, 99), 'abcdef');
});


test('EventBus dispatches typed events, retains bounded history and supports unsubscribe', () => {
  const { EventBus } = load('EventBus');
  const bus = new EventBus(2);
  const received = [];
  const sub = bus.subscribe('logged_in', (e) => received.push(e));
  bus.emitLoggedIn(1000);
  bus.emitArticleSavedOrDeleted('en:Earth', true, 2000);
  bus.emitThemeChanged('sepia', 3000);
  assert.equal(received.length, 1);
  assert.equal(received[0].type, 'logged_in');
  assert.equal(bus.recentEvents().map((e) => e.type).join(','), 'article_saved_or_deleted,theme_changed');
  sub.unsubscribe();
  assert.equal(bus.listenerCount('logged_in'), 0);
  bus.emitLoggedIn(4000);
  assert.equal(received.length, 1);
});

test('StaticData resolves localized wiki aliases with en fallback', () => {
  const {
    MainPageNameData, SpecialAliasData, FileAliasData, TalkAliasData,
    UserAliasData, UserTalkAliasData, ContributionsNameData, isMainPageTitle,
  } = load('StaticData');
  assert.equal(MainPageNameData.valueFor('ja'), 'メインページ');
  assert.equal(MainPageNameData.valueFor('zh-hans'), 'Wikipedia:首页');
  assert.equal(MainPageNameData.valueFor('xx-unknown'), 'Main Page');
  assert.equal(SpecialAliasData.valueFor('de'), 'Spezial');
  assert.equal(FileAliasData.valueFor('fr'), 'Fichier');
  assert.equal(TalkAliasData.valueFor('es'), 'Discusión');
  assert.equal(UserAliasData.valueFor('ko'), '사용자');
  assert.equal(UserTalkAliasData.valueFor('ru'), 'Обсуждение участника');
  assert.equal(ContributionsNameData.valueFor('pt'), 'Especial:Contribuições');
  assert.equal(isMainPageTitle('Main_Page', 'en'), true);
});

test('Util handles ImageUrlUtil sizing/lang insertion, DateUtil and StringUtil', () => {
  const { ImageUrlUtil, DateUtil, StringUtil } = load('Util');
  assert.equal(
    ImageUrlUtil.getUrlForPreferredSize('https://upload.wikimedia.org/commons/thumb/a/a9/320px-Earth.jpg', 800),
    'https://upload.wikimedia.org/commons/thumb/a/a9/800px-Earth.jpg'
  );
  assert.equal(
    ImageUrlUtil.insertLangIntoThumbUrl('https://upload.wikimedia.org/commons/thumb/a/a9/320px-Chart.svg.png', 'fr'),
    'https://upload.wikimedia.org/commons/thumb/a/a9/langfr-320px-Chart.svg.png'
  );
  assert.equal(ImageUrlUtil.isGif('https://upload.wikimedia.org/a/sample.GIF'), true);
  assert.equal(DateUtil.utcDayKey(DateUtil.iso8601DateParse('2026-12-16T00:00:00Z').getTime()), '2026-12-16');
  assert.equal(StringUtil.fromHtml('<p>Hello&nbsp;<b>Earth</b>!</p>'), 'Hello Earth !');
  assert.equal(StringUtil.sanitizeFileName('a/b:c*d?.txt'), 'a_b_c_d_.txt');
});

test('RecurringTasksExecutor runs overdue tasks and skips recent tasks within 24h', async () => {
  const {
    RecurringTasksExecutor, DailyEventTask, TalkOfflineCleanupTask,
    CategoriesTableCleanupTask, InMemoryRecurringTaskStore, ONE_DAY_MS,
  } = load('RecurringTasks');
  let clock = ONE_DAY_MS * 10;
  const ran = [];
  const store = new InMemoryRecurringTaskStore();
  const executor = new RecurringTasksExecutor([
    new DailyEventTask(() => { ran.push('daily'); }),
    new TalkOfflineCleanupTask((cutoff) => { ran.push('talk:' + cutoff); }),
    new CategoriesTableCleanupTask(() => { ran.push('cat'); }),
  ], store, () => clock);

  const first = await executor.run();
  assert.equal(first.length, 3);
  assert.equal(ran.length, 3);

  clock += 1000;
  const second = await executor.run();
  assert.equal(second.length, 0);

  clock += ONE_DAY_MS + 1;
  const third = await executor.run();
  assert.equal(third.length, 3);
});

test('AnalyticsFunnel and TestKitchen enforce opt-out, sample rate and curation rules', () => {
  const { AnalyticsFunnel } = load('AnalyticsFunnel');
  const { TestKitchenAdapter } = load('TestKitchen');
  const funnel = new AnalyticsFunnel(true, 's1', () => 12345);
  assert.ok(funnel.record('app_session', '1.0.0', 'open', 'explore', { lang: 'en' }));
  funnel.setEnabled(false);
  assert.equal(funnel.record('app_session', '1.0.0', 'close'), null);
  assert.equal(funnel.flush().length, 1);

  const tk = new TestKitchenAdapter('en.wikipedia.org', () => 9999);
  tk.registerStreamConfig({ streamName: 'android.article', sampleRate: 0.5, allowAnon: false });
  tk.setSampleBucket(0.1);
  assert.equal(tk.submitInteraction('android.article', { action: 'view' }), false); // anon blocked
  tk.setAnon(false);
  assert.equal(tk.submitInteraction('android.article', { action: 'view' }, { id: 1, title: 'Earth', namespaceId: -1 }), false); // negative ns filtered
  assert.equal(tk.submitInteraction('android.article', { action: 'view' }, { id: 1, title: 'Earth', namespaceId: 0 }), true);
  assert.equal(tk.drain().length, 1);
});

test('PushNotifications parses Echo payloads and manages HMS token registration', () => {
  const { parsePushPayload, PushNotificationCoordinator } = load('PushNotifications');
  assert.equal(parsePushPayload({ type: 'checkEchoV1' }).shouldFetchNotifications, true);
  assert.equal(parsePushPayload({ type: 'article' }).shouldFetchNotifications, false);
  const coord = new PushNotificationCoordinator('hms');
  assert.equal(coord.registerToken('', true), false);
  assert.equal(coord.registerToken('hms-tok-1', false), false);
  assert.equal(coord.registerToken('hms-tok-1', true), true);
  assert.equal(coord.snapshot().subscribed, true);
  coord.unsubscribe();
  assert.equal(coord.snapshot().subscribed, false);
});

test('SuggestedEdits manages card queue, preferred thumbnail sizing and tag selection', () => {
  const {
    EditingSuggestionsQueue, preferredSuggestionThumbUrl,
    toggleImageTagSelection, canSubmitSuggestedTags,
  } = load('SuggestedEdits');
  const queue = new EditingSuggestionsQueue([
    { title: 'Earth', lang: 'en', displayTitle: 'Earth', description: 'Planet', thumbnailUrl: 'https://upload.wikimedia.org/320px-E.jpg', extract: '', timestamp: '', user: '' },
    { title: 'Mars', lang: 'en', displayTitle: 'Mars', description: 'Planet', thumbnailUrl: '', extract: '', timestamp: '', user: '' },
  ]);
  assert.equal(queue.current().title, 'Earth');
  assert.equal(preferredSuggestionThumbUrl(queue.current().thumbnailUrl), 'https://upload.wikimedia.org/800px-E.jpg');
  assert.equal(queue.next().title, 'Mars');
  assert.equal(queue.previous().title, 'Earth');
  let tags = [{ wikidataId: 'Q2', label: 'Earth', description: '', isSelected: false }];
  assert.equal(canSubmitSuggestedTags(tags), false);
  tags = toggleImageTagSelection(tags, 'Q2');
  assert.equal(canSubmitSuggestedTags(tags), true);
});

test('ActivityTab builds editing insights and timeline summaries from LibraryState', () => {
  const { buildEditingInsights, buildTimelineSummaries } = load('ActivityTab');
  const state = {
    schema: 1, nextListId: 1, lists: [{ id: 0, title: 'Saved', description: '', modified: 0 }],
    saved: [{ listId: 0, page: { language: 'en', title: 'Mars', pageId: 2, description: '', thumbnail: '', revision: 1 }, added: 1000, modified: 2000, offline: true }],
    history: [{ page: { language: 'en', title: 'Earth', pageId: 1, description: '', thumbnail: '', revision: 1 }, visited: 5000 }],
    pageReadingSeconds: { 'en:Earth': 42 },
    drafts: [], tabs: [], activeTab: 0, nextTabId: 1,
    settings: { language: 'en', theme: 'light', textScale: 100, downloadSaved: true },
  };
  const insights = buildEditingInsights(state, 3);
  assert.equal(insights.articlesRead, 1);
  assert.equal(insights.totalReadingSeconds, 42);
  assert.equal(insights.savedCount, 1);
  assert.equal(insights.totalEdits, 3);
  const timeline = buildTimelineSummaries(state);
  assert.equal(timeline.length, 2);
  assert.equal(timeline[0].title, 'Earth');
});

test('ViewHelpers formats offline/error states and image loading policy', () => {
  const { formatSearchProgressState, formatErrorViewState, resolveImageLoadPolicy } = load('ViewHelpers');
  assert.equal(formatSearchProgressState(true, '  earth ', 0).query, 'earth');
  const err = formatErrorViewState('', true);
  assert.equal(err.visible, true);
  assert.equal(err.title, 'No internet connection');
  const policy = resolveImageLoadPolicy('https://upload.wikimedia.org/320px-A.gif', true, true, true, 640);
  assert.equal(policy.shouldLoad, true);
  assert.equal(policy.dimInDarkMode, true);
  assert.equal(policy.isAnimated, true);
  assert.equal(policy.url, 'https://upload.wikimedia.org/640px-A.gif');
});
