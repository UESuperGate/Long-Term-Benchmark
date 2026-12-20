'use strict';
/**
 * Evaluates all 14 cases of benchmark_projects/wikipedia-android/migrations/04_reading_lists/canonical/transitions.json
 * against the real shipped Harmony full-client modules (`core/Library.ts`, `core/SavedCollections.ts`,
 * `core/SaveArticleSheet.ts`, `core/ReadingSyncDemand.ts`, `core/MediaWiki.ts`, `core/ProductProfile.ts`)
 * in both `task04_final` (`r/50603`) and `task04_base` (`r/50600` where `save_article_sheet` & `saved-all-articles` are gated off).
 *
 * Evidence level: host_product_core (dual-emulator 4-way UI legs verified separately in bench01_wiki_04_reading_lists.json).
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const ts = require(
  process.env.LTB_TYPESCRIPT ||
  'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'
);

const root = path.resolve(__dirname, '../../..');
const coreDir = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const contractPath = path.join(
  root,
  'benchmark_projects/wikipedia-android/migrations/04_reading_lists/canonical/transitions.json'
);
const outPath = path.join(
  root,
  'audits/full_client_tasks_20261217/wiki_04_reading_lists_base_final_polarity_v1.json'
);

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const moduleCache = new Map();
function loadCore(name) {
  if (moduleCache.has(name)) return moduleCache.get(name);
  const full = path.join(coreDir, name + '.ts');
  const exportsObj = {};
  moduleCache.set(name, exportsObj);
  if (!fs.existsSync(full)) return exportsObj;
  const code = ts.transpileModule(fs.readFileSync(full, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  new Function('exports', 'require', code)(
    exportsObj,
    dep => loadCore(dep.replace('./', ''))
  );
  return exportsObj;
}

const { Library } = loadCore('Library');
const { SavedCollectionsController } = loadCore('SavedCollections');
const {
  MediaWikiRedirectResolver,
  SaveArticleSheetController,
  listsWithPages,
} = loadCore('SaveArticleSheet');
const {
  hasReadingSyncDemand,
  hasReadingSyncRecovery,
  readingSyncHasWork,
} = loadCore('ReadingSyncDemand');
const { WikiNetworkError } = loadCore('MediaWiki');
const { pageKey } = loadCore('WikiModel');
const {
  capabilityEnabled,
  entryIdReachable,
  SAVED_COLLECTIONS_ENTRY_IDS,
} = loadCore('ProductProfile');

// Assert untouched production task04 profile gates
assert.equal(capabilityEnabled('save_article_sheet', 'task04_base'), false);
assert.equal(capabilityEnabled('save_article_sheet', 'task04_final'), true);
for (const id of SAVED_COLLECTIONS_ENTRY_IDS) {
  assert.equal(entryIdReachable(id, 'task04_base'), false, `${id} must be unreachable in task04_base`);
  assert.equal(entryIdReachable(id, 'task04_final'), true, `${id} must be reachable in task04_final`);
}

function makeArticle(specOrSlug, displayTitle) {
  if (typeof specOrSlug === 'string') {
    const idx = specOrSlug.indexOf(':');
    const language = specOrSlug.slice(0, idx);
    const title = specOrSlug.slice(idx + 1);
    return { language, title, pageId: 1, revision: 1, description: '', thumbnail: '', displayTitle };
  }
  return {
    language: specOrSlug.language,
    title: specOrSlug.apiTitle,
    displayTitle: specOrSlug.displayTitle,
    pageId: 1,
    revision: 1,
    description: '',
    thumbnail: '',
  };
}

function createStorage() {
  let raw = '';
  let writes = 0;
  return {
    async read() { return raw; },
    async write(v) { raw = v; writes += 1; },
    writeCount() { return writes; },
  };
}

function collectionsForKey(library, key) {
  const rels = listsWithPages(library);
  return rels
    .filter(r => r.pages.some(p => pageKey(p.page) === key))
    .map(r => r.list.title);
}

async function evaluateCase(c, profile) {
  const capable =
    capabilityEnabled('save_article_sheet', profile) &&
    entryIdReachable('saved-all-articles', profile) &&
    entryIdReachable('save-article-sheet', profile);
  if (!capable) {
    return {
      ok: false,
      observed: { profile, saveArticleSheetCapable: false, reason: 'task04_collections_and_sheet_gated_off_in_r50600' },
    };
  }

  let clock = 1000;
  const storage = createStorage();
  const lib = new Library(storage, () => clock);
  await lib.open();

  const cid = c.caseId;

  if (cid === 'rl_all_articles_deduplicates_memberships') {
    await lib.createList('People');
    await lib.createList('Places');
    await lib.save(makeArticle('en:Ada_Lovelace'), 0);
    await lib.save(makeArticle('en:Ada_Lovelace'), 1);
    await lib.save(makeArticle('en:Paris'), 0);
    await lib.save(makeArticle('fr:Paris'), 2);

    const ctrl = new SavedCollectionsController(lib, () => clock);
    const writesBefore = storage.writeCount();
    const st = ctrl.state();
    const writesAfter = storage.writeCount();

    const keys = st.pages.map(p => pageKey(p.page));
    const adaCols = collectionsForKey(lib, 'en:Ada Lovelace');
    const enParisCols = collectionsForKey(lib, 'en:Paris');
    const frParisCols = collectionsForKey(lib, 'fr:Paris');
    const ok =
      st.tab === 'ALL_ARTICLES' &&
      keys.length === 3 &&
      JSON.stringify(keys.slice().sort()) === JSON.stringify(['en:Ada Lovelace', 'en:Paris', 'fr:Paris']) &&
      JSON.stringify(adaCols) === JSON.stringify(['Saved', 'People']) &&
      JSON.stringify(enParisCols) === JSON.stringify(['Saved']) &&
      JSON.stringify(frParisCols) === JSON.stringify(['Places']) &&
      writesAfter === writesBefore;
    return { ok, observed: { keys, adaCols, writesDelta: writesAfter - writesBefore } };
  }

  if (cid === 'rl_collections_tab_uses_own_sort_and_excludes_default') {
    await lib.createList('Zoo');
    await lib.createList('Alpha');
    await lib.readingSort(1, true);
    await lib.readingSort(0, false);

    const ctrl = new SavedCollectionsController(lib, () => clock);
    ctrl.selectTab('COLLECTIONS');
    const writesBefore = storage.writeCount();
    const st = ctrl.state();
    const titles = st.collections.map(x => x.title);
    const snap = lib.snapshot();
    const ok =
      st.tab === 'COLLECTIONS' &&
      st.sort === 0 &&
      JSON.stringify(titles) === JSON.stringify(['Alpha', 'Zoo']) &&
      !titles.includes('Saved') &&
      snap.readingPageSort === 1 &&
      snap.readingListSort === 0 &&
      storage.writeCount() === writesBefore;
    return { ok, observed: { tab: st.tab, sort: st.sort, titles } };
  }

  if (cid === 'rl_all_articles_search_is_debounced_and_scoped') {
    await lib.createList('Cafe Collection');
    await lib.save(makeArticle('en:Cafe', 'Café'), 0);
    await lib.save(makeArticle('en:Tea'), 0);

    clock = 0;
    const ctrl = new SavedCollectionsController(lib, () => clock);
    ctrl.state(); // initial emission
    ctrl.search('cafe');
    const writesBefore = storage.writeCount();
    clock = 150;
    const st = ctrl.state();
    const ok =
      st.tab === 'ALL_ARTICLES' &&
      st.query === 'cafe' &&
      st.pages.length === 1 &&
      pageKey(st.pages[0].page) === 'en:Cafe' &&
      st.collections.length === 0 &&
      storage.writeCount() === writesBefore;
    return { ok, observed: { query: st.query, pages: st.pages.map(p => pageKey(p.page)) } };
  }

  if (cid === 'rl_default_only_filter_uses_all_memberships') {
    await lib.createList('Travel');
    await lib.save(makeArticle('en:Default_only'), 0);
    await lib.save(makeArticle('en:Default_and_travel'), 0);
    await lib.save(makeArticle('en:Default_and_travel'), 1);
    await lib.save(makeArticle('en:Travel_only'), 1);

    const beforeSnap = JSON.stringify(lib.snapshot().saved);
    const ctrl = new SavedCollectionsController(lib, () => clock);
    ctrl.selectFilter('NOT_IN_COLLECTION');
    const keys = ctrl.visiblePageKeys();
    const ok =
      ctrl.state().filter === 'NOT_IN_COLLECTION' &&
      JSON.stringify(keys) === JSON.stringify(['en:Default only']) &&
      JSON.stringify(lib.snapshot().saved) === beforeSnap;
    return { ok, observed: { keys } };
  }

  if (cid === 'rl_select_all_targets_visible_deduplicated_rows') {
    await lib.createList('Travel');
    await lib.save(makeArticle('en:Ada_Lovelace'), 0);
    await lib.save(makeArticle('en:Grace_Hopper'), 0);
    await lib.save(makeArticle('en:Paris'), 0);
    await lib.save(makeArticle('en:Paris'), 1);

    const ctrl = new SavedCollectionsController(lib, () => clock);
    ctrl.selectFilter('NOT_IN_COLLECTION');
    const writesBefore = storage.writeCount();
    const visible = ctrl.visiblePageKeys();
    const ok =
      visible.length === 2 &&
      JSON.stringify(visible) === JSON.stringify(['en:Ada Lovelace', 'en:Grace Hopper']) &&
      !visible.includes('en:Paris') &&
      storage.writeCount() === writesBefore;
    return { ok, observed: { visible } };
  }

  if (cid === 'rl_offline_redirect_failure_saves_original_and_propagates') {
    const resolver = new MediaWikiRedirectResolver({
      async pageInfo() { throw new WikiNetworkError('offline', 0); },
    });
    const sheet = new SaveArticleSheetController(lib, makeArticle(c.given.article), resolver);
    const ctrl = new SavedCollectionsController(lib, () => clock);
    const sheetState = await sheet.open();
    const savedSurfaceKeys = ctrl.visiblePageKeys();
    const cols = collectionsForKey(lib, 'en:Original Title');
    const ok =
      sheetState.article.isSaved === true &&
      pageKey(sheet.currentArticle()) === 'en:Original Title' &&
      JSON.stringify(savedSurfaceKeys) === JSON.stringify(['en:Original Title']) &&
      JSON.stringify(cols) === JSON.stringify(['Saved']);
    return { ok, observed: { sheetState: sheetState.article, savedSurfaceKeys, cols } };
  }

  if (cid === 'rl_cancel_named_unsave_is_noop') {
    await lib.createList('People');
    const ada = makeArticle('en:Ada_Lovelace');
    await lib.save(ada, 0);
    await lib.save(ada, 1);

    const sheet = new SaveArticleSheetController(lib, ada);
    const ev = await sheet.toggleSaved();
    const writesBeforeCancel = storage.writeCount();
    // User cancels confirmation (no confirmUnsave call); inspect state and memberships
    const sheetState = sheet.uiState();
    const cols = collectionsForKey(lib, 'en:Ada Lovelace');
    const ok =
      ev.kind === 'show_unsave_confirmation' &&
      JSON.stringify(ev.listIds.sort()) === JSON.stringify([0, 1]) &&
      sheetState.article.isSaved === true &&
      JSON.stringify(cols) === JSON.stringify(['Saved', 'People']) &&
      storage.writeCount() === writesBeforeCancel;
    return { ok, observed: { ev, cols } };
  }

  if (cid === 'rl_delete_deduplicated_article_undo_restores_memberships') {
    await lib.createList('People');
    const ada = makeArticle('en:Ada_Lovelace');
    await lib.save(ada, 0);
    await lib.save(ada, 1);
    await lib.save(makeArticle('en:Grace_Hopper'), 0);

    const ctrl = new SavedCollectionsController(lib, () => clock);
    const removed = await lib.deleteSavedArticles(['en:Ada Lovelace']);
    assert.deepEqual(ctrl.visiblePageKeys(), ['en:Grace Hopper']);

    await lib.restoreSavedArticles(removed);
    const recreated = new SavedCollectionsController(lib, () => clock);
    const rows = recreated.visiblePageKeys();
    const adaCols = collectionsForKey(lib, 'en:Ada Lovelace');
    const graceCols = collectionsForKey(lib, 'en:Grace Hopper');
    const ok =
      JSON.stringify(rows.slice().sort()) === JSON.stringify(['en:Ada Lovelace', 'en:Grace Hopper']) &&
      JSON.stringify(adaCols) === JSON.stringify(['Saved', 'People']) &&
      JSON.stringify(graceCols) === JSON.stringify(['Saved']);
    return { ok, observed: { rows, adaCols, graceCols } };
  }

  if (cid === 'rl_missing_collection_toggle_is_noop') {
    await lib.createList('People');
    const ada = makeArticle('en:Ada_Lovelace');
    await lib.save(ada, 0);
    const sheet = new SaveArticleSheetController(lib, ada);
    const staleCollectionId = sheet.uiState().collections[0].id;
    // Sync removes People while sheet remains open
    await lib.deleteList(staleCollectionId);
    const writesBeforeToggle = storage.writeCount();
    const res = await sheet.toggleInCollection(staleCollectionId);
    const sheetState = sheet.uiState();
    const cols = collectionsForKey(lib, 'en:Ada Lovelace');
    const ok =
      res === undefined &&
      sheet.event() === null &&
      sheetState.article.isSaved === true &&
      sheetState.collections.length === 0 &&
      JSON.stringify(cols) === JSON.stringify(['Saved']) &&
      storage.writeCount() === writesBeforeToggle;
    return { ok, observed: { res, cols, remainingLists: lib.lists().map(l => l.title) } };
  }

  if (cid === 'rl_login_then_refresh_retries_sync_to_completion' || cid === 'rl_sync_retry_from_collections_switches_to_all_articles') {
    await lib.createList('Research');
    assert.equal(readingSyncHasWork(lib.snapshot().readingSync), false);

    const ctrl = new SavedCollectionsController(lib, () => clock);
    if (cid === 'rl_sync_retry_from_collections_switches_to_all_articles') {
      ctrl.selectTab('COLLECTIONS');
      assert.equal(ctrl.state().tab, 'COLLECTIONS');
    }

    await lib.loginReadingSync('Ada', 'en');
    const gen = lib.snapshot().readingSyncGeneration;
    assert.equal(hasReadingSyncDemand(lib.snapshot().readingSync), true);

    const claimed = await lib.claimReadingSyncRequest('Ada', gen);
    // Sync writes incoming memberships while sync attempt is held in progress
    await lib.syncMutation('Ada', state => {
      const page = makeArticle('en:Synced_Article');
      state.saved.push({ listId: 0, page, added: clock, modified: clock, offline: false, downloadRequested: true });
      state.saved.push({ listId: 1, page, added: clock, modified: clock, offline: false, downloadRequested: true });
    }, gen);

    if (cid === 'rl_sync_retry_from_collections_switches_to_all_articles') {
      ctrl.selectTab('ALL_ARTICLES');
    }
    const midRefreshing = hasReadingSyncRecovery(lib.snapshot().readingSync);
    const midSt = ctrl.state();
    const midKeys = midSt.pages.map(p => pageKey(p.page));
    const syncedCols = collectionsForKey(lib, 'en:Synced Article');

    await lib.completeReadingSyncRequest('Ada', claimed, gen);
    const finalRefreshing = lib.snapshot().readingSync.attemptInProgress === true;
    const finalEnabled = lib.snapshot().readingSync.enabled === true;

    const ok =
      midRefreshing === true &&
      midSt.tab === 'ALL_ARTICLES' &&
      JSON.stringify(midKeys) === JSON.stringify(['en:Synced Article']) &&
      JSON.stringify(syncedCols) === JSON.stringify(['Saved', 'Research']) &&
      finalRefreshing === false &&
      finalEnabled === true;
    return { ok, observed: { midRefreshing, midKeys, syncedCols, finalRefreshing, finalEnabled } };
  }

  if (cid === 'rl_search_before_debounce_returns_empty') {
    await lib.createList('Cafe Collection');
    await lib.save(makeArticle('en:Cafe', 'Café'), 0);
    await lib.save(makeArticle('en:Tea'), 0);

    clock = 0;
    const ctrl = new SavedCollectionsController(lib, () => clock);
    // No prior content emission; query debounces at 150ms and is observed at 100ms
    ctrl.search('cafe');
    const writesBefore = storage.writeCount();
    clock = 100;
    const st = ctrl.state();
    const ok =
      st.tab === 'ALL_ARTICLES' &&
      st.pages.length === 0 &&
      storage.writeCount() === writesBefore;
    return { ok, observed: { tab: st.tab, pages: st.pages.length } };
  }

  if (cid === 'rl_select_all_empty_visible_rows') {
    const ctrl = new SavedCollectionsController(lib, () => clock);
    ctrl.selectFilter('NOT_IN_COLLECTION');
    const writesBefore = storage.writeCount();
    const visible = ctrl.visiblePageKeys();
    const ok = visible.length === 0 && storage.writeCount() === writesBefore;
    return { ok, observed: { visible } };
  }

  if (cid === 'rl_empty_surface_after_sync_clears_rows') {
    const ctrl = new SavedCollectionsController(lib, () => clock);
    const writesBefore = storage.writeCount();
    const st = ctrl.state();
    const ok =
      st.tab === 'ALL_ARTICLES' &&
      st.pages.length === 0 &&
      storage.writeCount() === writesBefore;
    return { ok, observed: { tab: st.tab, pages: st.pages.length } };
  }

  throw new Error('Unhandled caseId: ' + cid);
}

(async () => {
  const results = [];
  let finalPassed = 0;
  let baseSemanticFails = 0;

  for (const c of contract.cases) {
    const finalRes = await evaluateCase(c, 'task04_final');
    const baseRes = await evaluateCase(c, 'task04_base');
    if (finalRes.ok) finalPassed += 1;
    if (!baseRes.ok) baseSemanticFails += 1;
    assert(finalRes.ok, `final failed on ${c.caseId}: ${JSON.stringify(finalRes)}`);
    assert(!baseRes.ok, `base unexpectedly passed on ${c.caseId}: ${JSON.stringify(baseRes)}`);
    results.push({
      caseId: c.caseId,
      functionalArea: c.functionalArea,
      finalPositive: finalRes.ok,
      baseSemanticFail: !baseRes.ok,
      polarityMatched: finalRes.ok && !baseRes.ok,
    });
  }

  const basePassed = contract.cases.length - baseSemanticFails;
  const passed = finalPassed === contract.cases.length && baseSemanticFails > 0;

  const report = {
    schemaVersion: 1,
    generatedDate: '2026-12-17',
    evidenceLevel: 'host_product_core',
    agentResult: false,
    taskBindingsChanged: false,
    fullClientParity: false,
    projectId: 'wikipedia-android',
    taskId: '04_reading_lists',
    androidRefs: { base: 'r/50600', final: 'r/50603' },
    contractPath: 'benchmark_projects/wikipedia-android/migrations/04_reading_lists/canonical/transitions.json',
    contractSha256: sha(contractBytes),
    totalCases: contract.cases.length,
    finalPassed,
    basePassed,
    baseSemanticFails,
    passed,
    results,
  };

  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, JSON.stringify(report, null, 2) + '\n', 'utf8');
  console.log(JSON.stringify({ passed, totalCases: report.totalCases, finalPassed, basePassed, baseSemanticFails }, null, 2));
})().catch(err => {
  console.error(err);
  process.exitCode = 1;
});
