'use strict';
/**
 * Evaluates all 13 cases of benchmark_projects/wordpress-android/migrations/01_pages_list/canonical/transitions.json
 * against the real shipped Harmony module `core/ModernPagesList.ts` in both `26.9 final` (`modernPagesEnabled: true`)
 * and `26.8 base` (`modernPagesEnabled: false`).
 *
 * Evidence level: host_product_core (dual-emulator calibration tracked separately).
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
  'benchmark_projects/wordpress-android/migrations/01_pages_list/canonical/transitions.json'
);
const outPath = path.join(
  root,
  'audits/full_client_tasks_20261217/wp_01_pages_list_base_final_polarity_v1.json'
);

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'ModernPagesList.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);

const {
  ModernPagesListController,
  MemoryModernAuthorPrefPersistence,
} = exportsObj;

async function evaluateCase(c, modernEnabled) {
  let now = 0;
  let fetchCalls = 0;
  let trashCalls = 0;
  let fetchImpl = async () => [];
  let mediaImpl = async ids => {
    const out = {};
    for (const id of ids) {
      if (c.given.mediaUrls && c.given.mediaUrls[String(id)]) out[String(id)] = c.given.mediaUrls[String(id)];
    }
    return out;
  };
  let trashImpl = async () => {};

  const service = {
    async fetchPages(req) { fetchCalls += 1; return fetchImpl(req, fetchCalls); },
    async resolveMediaUrls(ids) { return mediaImpl(ids); },
    async trashPage(id) { trashCalls += 1; return trashImpl(id, trashCalls); },
  };
  const prefs = new MemoryModernAuthorPrefPersistence();
  const ctrl = new ModernPagesListController(modernEnabled, service, prefs, c.given.site || {}, () => now);

  if (!modernEnabled) {
    assert.throws(() => ctrl.requestTrash(1), /disabled in 26\.8 baseline profile/);
    return { ok: false, observed: { modernPagesEnabled: false, reason: 'modern_pages_26_9_gated_off_in_26_8' } };
  }

  const cid = c.caseId;

  if (cid === 'pl_state_001_open_published' || cid === 'pl_state_011_scheduled_date_order') {
    fetchImpl = async () => c.given.servicePages;
    const st = await ctrl.openTab(c.given.selectedTab);
    const exp = c.expected;
    let ok =
      st.surface === exp.surface &&
      st.selectedTab === exp.selectedTab &&
      st.loading === false &&
      JSON.stringify(st.lastRequest) === JSON.stringify(exp.request);
    if (cid === 'pl_state_001_open_published') {
      ok = ok &&
        JSON.stringify(st.tabs) === JSON.stringify(exp.tabs) &&
        st.rows.length === 1 &&
        st.rows[0].id === 1 &&
        st.rows[0].thumbnailUrl === 'https://media.test/301.jpg';
    } else {
      ok = ok &&
        st.rows.length === 2 &&
        st.rows.every(r => r.indent === 0 && r.statusLabel === 'scheduled');
    }
    return { ok, observed: { selectedTab: st.selectedTab, rows: st.rows, request: st.lastRequest } };
  }

  if (cid === 'pl_state_002_refresh_retry') {
    ctrl.seedState({
      selectedTab: c.given.selectedTab,
      rows: c.given.rows.map(id => ({ id, title: 'P' + id, statusLabel: 'published', indent: 0 })),
    });
    fetchImpl = async (_req, n) => {
      if (n === 1) throw new Error('network_error');
      return c.given.refreshOutcomes[1].pages.map(id => ({ id, title: 'P' + id, status: 'published' }));
    };
    const failSt = await ctrl.refreshTab();
    assert.equal(failSt.feedback, 'network_error');
    assert.equal(failSt.retryAvailable, true);
    assert.deepEqual(failSt.rows.map(r => r.id), [1]);

    const okSt = await ctrl.refreshTab();
    const ok =
      fetchCalls === 2 &&
      okSt.refreshing === false &&
      okSt.error === null &&
      JSON.stringify(okSt.rows.map(r => r.id)) === JSON.stringify([1, 2]);
    return { ok, observed: { fetchCalls, rows: okSt.rows.map(r => r.id) } };
  }

  if (cid === 'pl_state_003_short_search') {
    ctrl.seedState({
      selectedTab: c.given.selectedTab,
      rows: c.given.rows.map(id => ({ id, title: 'P' + id, statusLabel: 'published', indent: 0 })),
    });
    const st1 = ctrl.onSearchQueryChanged(c.given.query);
    now = c.event.elapsedMs;
    const st2 = await ctrl.advanceSearchClock();
    const ok =
      st1.searchActive === true &&
      st2.query === 'ab' &&
      st2.rows.length === 0 &&
      fetchCalls === 0;
    return { ok, observed: { query: st2.query, rows: st2.rows, fetchCalls } };
  }

  if (cid === 'pl_state_004_debounced_search') {
    ctrl.seedState({ selectedTab: c.given.selectedTab });
    fetchImpl = async () => c.given.servicePages;
    for (const upd of c.given.queryUpdates) {
      now = upd.atMs;
      ctrl.onSearchQueryChanged(upd.value);
    }
    now = c.event.elapsedMs;
    const st = await ctrl.advanceSearchClock();
    const ok =
      fetchCalls === 1 &&
      st.query === 'hello' &&
      st.rows.length === 1 &&
      st.rows[0].id === 7 &&
      st.rows[0].statusLabel === 'scheduled' &&
      JSON.stringify(st.lastRequest.statuses) === JSON.stringify(c.expected.request.statuses);
    return { ok, observed: { fetchCalls, query: st.query, rows: st.rows } };
  }

  if (cid === 'pl_state_005_close_search') {
    ctrl.seedState({
      selectedTab: c.given.selectedTab,
      searchActive: true,
      query: c.given.query,
      rows: c.given.searchRows.map(id => ({ id, title: 'S' + id, statusLabel: 'draft', indent: 0 })),
    });
    fetchImpl = async () => c.given.tabPages.map(id => ({ id, title: 'T' + id, status: 'draft' }));
    const st = await ctrl.closeSearch();
    const ok =
      st.searchActive === false &&
      st.query === '' &&
      st.selectedTab === 'drafts' &&
      JSON.stringify(st.rows.map(r => r.id)) === JSON.stringify([3]);
    return { ok, observed: { searchActive: st.searchActive, rows: st.rows.map(r => r.id) } };
  }

  if (cid === 'pl_state_006_author_filter') {
    fetchImpl = async () => [];
    const st = await ctrl.setAuthorSelection(c.event.selection, c.given.signedInAuthorId);
    const persisted = await prefs.loadSelection();
    const ok =
      st.authorSelection === 'me' &&
      persisted === 'me' &&
      JSON.stringify(st.lastRequest.authorIds) === JSON.stringify([42]) &&
      fetchCalls === 1;
    return { ok, observed: { selection: st.authorSelection, persisted, request: st.lastRequest } };
  }

  if (cid === 'pl_state_007_hierarchy') {
    ctrl.seedState({ selectedTab: c.given.selectedTab });
    const rendered = ctrl.renderHierarchy(c.given.pages.map(p => ({ ...p, status: 'published' })));
    const simplified = rendered.map(r => ({ id: r.id, indent: r.indent }));
    const ok = JSON.stringify(simplified) === JSON.stringify(c.expected.rows);
    return { ok, observed: { simplified } };
  }

  if (cid === 'pl_state_008_menu_eligibility' || cid === 'pl_state_013_trashed_page_menu') {
    const actions = ctrl.openPageMenu(c.given.page);
    const ok =
      JSON.stringify(actions) === JSON.stringify(c.expected.actions) &&
      c.expected.excludedActions.every(a => !actions.includes(a));
    return { ok, observed: { actions } };
  }

  if (cid === 'pl_state_009_trash_success') {
    ctrl.seedState({
      rows: c.given.publishedRows.map(id => ({ id, title: 'P' + id, statusLabel: 'published', indent: 0 })),
    });
    const reqSt = ctrl.requestTrash(c.given.page.id);
    assert.equal(reqSt.confirmationShown, true);
    assert.equal(trashCalls, 0);
    const doneSt = await ctrl.confirmTrash();
    const ok =
      trashCalls === 1 &&
      doneSt.rows.length === 0 &&
      JSON.stringify(doneSt.trashedRows.map(r => r.id)) === JSON.stringify([12]) &&
      doneSt.feedback === 'moved_to_trash';
    return { ok, observed: { trashCalls, feedback: doneSt.feedback, trashed: doneSt.trashedRows.map(r => r.id) } };
  }

  if (cid === 'pl_state_010_trash_failure_retry') {
    ctrl.seedState({
      rows: c.given.publishedRows.map(id => ({ id, title: 'P' + id, statusLabel: 'published', indent: 0 })),
    });
    trashImpl = async (_id, n) => { if (n === 1) throw new Error('service_error'); };
    ctrl.requestTrash(c.given.page.id);
    const failSt = await ctrl.confirmTrash();
    assert.deepEqual(failSt.rows.map(r => r.id), [13]);
    assert.equal(failSt.feedback, 'status_change_error');

    const okSt = await ctrl.confirmTrash();
    const ok =
      trashCalls === 2 &&
      okSt.rows.length === 0 &&
      JSON.stringify(okSt.trashedRows.map(r => r.id)) === JSON.stringify([13]) &&
      okSt.feedback === 'moved_to_trash';
    return { ok, observed: { trashCalls, feedback: okSt.feedback } };
  }

  if (cid === 'pl_state_012_blank_search_clears_results') {
    ctrl.seedState({
      selectedTab: c.given.selectedTab,
      searchActive: true,
      query: c.given.initialQuery,
      rows: c.given.searchRows.map(id => ({ id, title: 'S' + id, statusLabel: 'draft', indent: 0 })),
    });
    ctrl.onSearchQueryChanged(c.event.query);
    now = c.event.elapsedMs;
    const st = await ctrl.advanceSearchClock();
    const ok =
      st.searchActive === true &&
      st.query === '' &&
      st.selectedTab === 'drafts' &&
      st.rows.length === 0 &&
      fetchCalls === 0;
    return { ok, observed: { query: st.query, rows: st.rows.length, fetchCalls } };
  }

  throw new Error('Unhandled caseId: ' + cid);
}

(async () => {
  const results = [];
  let finalPassed = 0;
  let baseSemanticFails = 0;

  for (const c of contract.cases) {
    const finalRes = await evaluateCase(c, true);
    const baseRes = await evaluateCase(c, false);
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
    projectId: 'wordpress-android',
    taskId: '01_pages_list',
    androidRefs: { base: '26.8', final: '26.9' },
    contractPath: 'benchmark_projects/wordpress-android/migrations/01_pages_list/canonical/transitions.json',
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
