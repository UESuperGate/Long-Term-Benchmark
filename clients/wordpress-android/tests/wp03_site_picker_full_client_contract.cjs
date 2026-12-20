'use strict';
/**
 * Evaluates all 13 cases of benchmark_projects/wordpress-android/migrations/03_site_picker/canonical/transitions.json
 * against the real shipped Harmony module `core/SitePickerStore.ts` in both `24.7 final` (`sitePickerV2Enabled: true`)
 * and `24.6 base` (`sitePickerV2Enabled: false`).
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
  'benchmark_projects/wordpress-android/migrations/03_site_picker/canonical/transitions.json'
);
const outPath = path.join(
  root,
  'audits/full_client_tasks_20261217/wp_03_site_picker_base_final_polarity_v1.json'
);

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'SitePickerStore.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);

const {
  SitePickerController,
  MemorySitePickerPersistence,
} = exportsObj;

function toSiteObjects(arr) {
  return (arr || []).map(item =>
    typeof item === 'number'
      ? { localId: item, name: 'Site ' + item, host: 'site-' + item + '.test', wpComAccessible: true }
      : item
  );
}

async function evaluateCase(c, v2Enabled) {
  const given = c.given || {};
  let storeSites = toSiteObjects(given.storeSites || given.rows);
  let fetchCalls = 0;
  let fetchThrows = false;
  const persistence = new MemorySitePickerPersistence({
    pinnedLocalIds: (given.persistedPinnedLocalIds || []).slice(),
    recentLocalIds: (given.persistedRecentLocalIds || []).slice(),
  });
  const ctrl = new SitePickerController(
    v2Enabled,
    async () => {
      fetchCalls += 1;
      if (fetchThrows) throw new Error('refresh_error');
      return storeSites.slice();
    },
    persistence
  );

  if (!v2Enabled) {
    await assert.rejects(() => ctrl.openPicker('default'), /disabled in 24\.6 baseline profile/);
    return { ok: false, observed: { sitePickerV2Enabled: false, reason: 'site_picker_v2_24_7_gated_off_in_24_6' } };
  }

  const cid = c.caseId;

  if (cid === 'sp_state_001_grouped_open' || cid === 'sp_state_011_wpcom_only_mode_filter') {
    const mode = c.event.mode || given.mode || 'default';
    const st = await ctrl.openPicker(mode, given.selectedLocalId ?? null);
    const ok =
      st.mode === c.expected.state.mode &&
      JSON.stringify(st.orderedRows) === JSON.stringify(c.expected.state.orderedRows) &&
      JSON.stringify(st.sections) === JSON.stringify(c.expected.state.sections) &&
      (c.expected.state.selectedLocalId === undefined || st.selectedLocalId === c.expected.state.selectedLocalId);
    return { ok, observed: { orderedRows: st.orderedRows, sections: st.sections } };
  }

  if (cid === 'sp_state_002_search_clear') {
    await ctrl.openPicker('default');
    const searched = ctrl.enterSearchQuery(given.activeSearchQuery);
    assert.deepEqual(searched.orderedRows, given.visibleLocalIds);
    const cleared = ctrl.clearSearch();
    const ok =
      cleared.searchQuery === null &&
      JSON.stringify(cleared.orderedRows) === JSON.stringify(c.expected.state.orderedRows) &&
      JSON.stringify(cleared.sections) === JSON.stringify(c.expected.state.sections) &&
      cleared.addSiteVisible === true;
    return { ok, observed: { orderedRows: cleared.orderedRows, sections: cleared.sections } };
  }

  if (cid === 'sp_state_003_pin_mode_row_noop') {
    await ctrl.openPicker('default', given.activeLocalId);
    ctrl.enterPinMode();
    const afterTap = await ctrl.selectSite(c.event.localId);
    const ok =
      afterTap.actionMode === 'pin' &&
      afterTap.pinControlsVisible === true &&
      afterTap.selectedLocalId === 20 &&
      afterTap.pickerOpen === true &&
      afterTap.selectionOutcome === null &&
      afterTap.persistedPinnedLocalIds.length === 0;
    return { ok, observed: { actionMode: afterTap.actionMode, selectedLocalId: afterTap.selectedLocalId } };
  }

  if (cid === 'sp_state_004_pin_persist_reopen') {
    // Establish persisted pin via real pin control (starting unpinned then toggling pin on 22)
    await persistence.savePinned([]);
    await ctrl.openPicker('default');
    ctrl.enterPinMode();
    await ctrl.togglePin(22);
    ctrl.closePicker();

    const ctrl2 = new SitePickerController(v2Enabled, async () => storeSites.slice(), persistence);
    const st = await ctrl2.openPicker('default');
    const ok =
      st.pickerOpen === true &&
      JSON.stringify(st.persistedPinnedLocalIds) === JSON.stringify([22]) &&
      JSON.stringify(st.orderedRows) === JSON.stringify([22, 21]) &&
      JSON.stringify(st.sections) === JSON.stringify(c.expected.state.sections);
    return { ok, observed: { orderedRows: st.orderedRows, sections: st.sections } };
  }

  if (cid === 'sp_state_005_unpin_regroup' || cid === 'sp_state_012_unpin_to_all_sorted') {
    await ctrl.openPicker('default');
    ctrl.enterPinMode();
    const st = await ctrl.unpinSite(c.event.localId);
    const ok =
      st.persistedPinnedLocalIds.length === 0 &&
      st.actionMode === 'pin' &&
      JSON.stringify(st.orderedRows) === JSON.stringify(c.expected.state.orderedRows) &&
      JSON.stringify(st.sections) === JSON.stringify(c.expected.state.sections);
    return { ok, observed: { orderedRows: st.orderedRows, sections: st.sections } };
  }

  if (cid === 'sp_state_006_select_recent_propagation' || cid === 'sp_state_013_select_existing_recent_reorder') {
    const selId = cid === 'sp_state_006_select_recent_propagation' ? 43 : 48;
    await ctrl.openPicker('default');
    await ctrl.selectSite(selId);

    const ctrl2 = new SitePickerController(v2Enabled, async () => storeSites.slice(), persistence);
    const st = await ctrl2.openPicker('default');
    const ok =
      st.pickerOpen === true &&
      JSON.stringify(st.orderedRows) === JSON.stringify(c.expected.state.orderedRows) &&
      JSON.stringify(st.sections) === JSON.stringify(c.expected.state.sections);
    return { ok, observed: { orderedRows: st.orderedRows, sections: st.sections } };
  }

  if (cid === 'sp_state_007_refresh_failure_retry') {
    storeSites = toSiteObjects(given.orderedRows);
    await ctrl.openPicker('default');
    fetchThrows = true;
    const failedSt = await ctrl.manualRefresh();
    assert.deepEqual(failedSt.orderedRows, [51, 52, 53]);
    assert.equal(failedSt.refreshing, false);

    fetchThrows = false;
    storeSites = toSiteObjects(given.nextFetchOutcome.storeSites);
    const retrySt = await ctrl.manualRefresh();
    const ok =
      retrySt.refreshing === false &&
      JSON.stringify(retrySt.orderedRows) === JSON.stringify(c.expected.state.orderedRows) &&
      JSON.stringify(retrySt.sections) === JSON.stringify(c.expected.state.sections);
    return { ok, observed: { orderedRows: retrySt.orderedRows, sections: retrySt.sections } };
  }

  if (cid === 'sp_state_008_wpcom_long_press_noop') {
    storeSites = toSiteObjects([
      { localId: 60, name: 'Active', wpComAccessible: true },
      given.site,
    ]);
    await ctrl.openPicker('default', given.activeLocalId);
    const st = ctrl.longPressSite(c.event.localId);
    const ok =
      st.actionMode === 'none' &&
      st.selectedLocalId === 60 &&
      st.pickerOpen === true &&
      JSON.stringify(st.orderedRows.slice().sort()) === JSON.stringify([60, 61]);
    return { ok, observed: { actionMode: st.actionMode, orderedRows: st.orderedRows } };
  }

  if (cid === 'sp_state_009_restore_search_pin_mode') {
    const st = await ctrl.recreatePicker({
      mode: given.mode,
      searchQuery: given.searchQuery,
      actionMode: given.actionMode,
      sites: storeSites,
    });
    const ok =
      st.searchExpanded === true &&
      st.searchQuery === 'needle' &&
      JSON.stringify(st.orderedRows) === JSON.stringify([71]) &&
      st.actionMode === 'pin' &&
      st.pinControlsVisible === true &&
      st.rowSelectionEnabled === false;
    return { ok, observed: { orderedRows: st.orderedRows, actionMode: st.actionMode, rowSelectionEnabled: st.rowSelectionEnabled } };
  }

  if (cid === 'sp_state_010_restricted_mode_selection') {
    const opened = await ctrl.openPicker('simple', given.activeLocalId);
    assert.deepEqual(opened.orderedRows, [81, 82]);
    assert.equal(opened.pinEditingVisible, false);
    assert.equal(opened.addSiteVisible, false);
    const sel = await ctrl.selectSite(c.event.localId);
    const ok =
      sel.pinEditingVisible === false &&
      sel.addSiteVisible === false &&
      JSON.stringify(sel.selectionOutcome) === JSON.stringify({ status: 'selected', localId: 82 }) &&
      sel.pickerOpen === false;
    return { ok, observed: { selectionOutcome: sel.selectionOutcome, pickerOpen: sel.pickerOpen } };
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
    taskId: '03_site_picker',
    androidRefs: { base: '24.6', final: '24.7' },
    contractPath: 'benchmark_projects/wordpress-android/migrations/03_site_picker/canonical/transitions.json',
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
