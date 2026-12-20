'use strict';
/**
 * Evaluates all 13 cases of benchmark_projects/wordpress-android/migrations/04_new_stats/canonical/transitions.json
 * against the real shipped Harmony module `core/NewStatsStore.ts` in both `27.6 final` (`newStatsEnabled: true`)
 * and `27.1 base` (`newStatsEnabled: false`).
 *
 * Evidence level: host_product_core.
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
const contractPath = path.join(root, 'benchmark_projects/wordpress-android/migrations/04_new_stats/canonical/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/wp_04_new_stats_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'NewStatsStore.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);

const { NewStatsController, MemoryNewStatsConfigPersistence } = exportsObj;

async function evaluateCase(c, enabled) {
  const given = c.given || {};
  let fetchPeriodImpl = async () => ({ views: 2500, previousViews: 2000 });
  let regionImpl = async () => ({ status: 200, items: [] });
  const prefs = new MemoryNewStatsConfigPersistence(
    given.siteId || 123,
    given.persistedPeriod
      ? { selectedMetric: 'views', committedPeriod: given.persistedPeriod, originPeriod: given.persistedOrigin }
      : undefined
  );
  const service = {
    async fetchPeriodStats(p, f) { return fetchPeriodImpl(p, f); },
    async fetchRegionViews(s) { return regionImpl(s); },
  };

  const ctrl = new NewStatsController(enabled, given.siteId || 123, service, prefs);
  if (!enabled) {
    await assert.rejects(() => ctrl.selectMetric('visitors'), /disabled in 27\.1 baseline profile/);
    return { ok: false, observed: { newStatsEnabled: false, reason: 'new_stats_27_6_gated_off_in_27_1' } };
  }

  const cid = c.caseId;

  if (cid === 'ns_state_001_metric_replot_persist') {
    ctrl.seed({
      period: given.period,
      selectedMetric: given.selectedMetric,
      totals: given.loadedPeriodData.totals,
      currentPoints: given.loadedPeriodData.points,
      periodFetchCount: given.periodFetchCount,
    });
    const st = await ctrl.selectMetric('visitors');
    const saved = await prefs.load(123);
    const ok =
      st.selectedMetric === 'visitors' &&
      st.chartTotal === 700 &&
      JSON.stringify(st.chartPointValues) === JSON.stringify([300, 400]) &&
      saved.selectedMetric === 'visitors' &&
      st.periodFetchCount === 1;
    return { ok, observed: { chartTotal: st.chartTotal, chartPointValues: st.chartPointValues, periodFetchCount: st.periodFetchCount } };
  }

  if (cid === 'ns_state_002_hourly_fallback_restore') {
    ctrl.seed({
      period: given.period,
      selectedMetric: given.displayedMetric,
      persistedMetric: given.persistedMetric,
      chartState: given.chartState,
    });
    const st = await ctrl.selectPeriod(c.event.period);
    const ok =
      st.period === 'last_7_days' &&
      st.selectedMetric === 'visitors' &&
      st.persistedMetric === 'visitors' &&
      st.chartState === 'loaded';
    return { ok, observed: { period: st.period, selectedMetric: st.selectedMetric, persistedMetric: st.persistedMetric } };
  }

  if (cid === 'ns_state_003_explicit_hourly_unavailable') {
    ctrl.seed({
      period: given.period,
      selectedMetric: given.selectedMetric,
      chartState: given.chartState,
      periodFetchCount: given.periodFetchCount,
    });
    const st = await ctrl.selectMetric(c.event.metric);
    const saved = await prefs.load(123);
    const ok =
      st.selectedMetric === 'visitors' &&
      st.chartState === 'unavailable' &&
      saved.selectedMetric === 'visitors' &&
      st.periodFetchCount === 1;
    return { ok, observed: { chartState: st.chartState, persisted: saved.selectedMetric } };
  }

  if (cid === 'ns_state_004_bar_soft_select') {
    ctrl.seed({
      period: given.committedPeriod,
      selectedMetric: given.selectedMetric,
      currentPoints: given.currentPoints,
      previousPoints: given.previousPoints,
      periodFetchCount: given.periodFetchCount,
    });
    const st = ctrl.tapChartBucket(c.event.index);
    const ok =
      st.committedPeriod === 'last_7_days' &&
      JSON.stringify(st.effectivePeriod) === JSON.stringify(c.expected.state.effectivePeriod) &&
      JSON.stringify(st.selectedBar) === JSON.stringify(c.expected.state.selectedBar) &&
      JSON.stringify(st.chartHeader) === JSON.stringify(c.expected.state.chartHeader) &&
      JSON.stringify(st.bottomValues) === JSON.stringify(c.expected.state.bottomValues) &&
      st.periodFetchCount === 1;
    return { ok, observed: { effectivePeriod: st.effectivePeriod, chartHeader: st.chartHeader } };
  }

  if (cid === 'ns_state_005_bar_drill_commit') {
    ctrl.seed({
      period: given.committedPeriod,
      currentPoints: [{ period: '2024-01-14', views: 1000 }],
    });
    ctrl.tapChartBucket(0);
    const st = await ctrl.drillIntoSelectedBucket();
    const saved = await prefs.load(123);
    const ok =
      JSON.stringify(st.committedPeriod) === JSON.stringify(c.expected.state.committedPeriod) &&
      JSON.stringify(st.effectivePeriod) === JSON.stringify(c.expected.state.effectivePeriod) &&
      st.selectedBar === null &&
      saved.originPeriod === 'custom';
    return { ok, observed: { committedPeriod: st.committedPeriod, originPeriod: saved.originPeriod } };
  }

  if (cid === 'ns_state_006_future_bucket_noop') {
    ctrl.seed({
      period: given.period,
      currentPoints: given.points,
      periodFetchCount: given.periodFetchCount,
    });
    const st = ctrl.tapChartBucket(c.event.index);
    const ok =
      st.selectedBar === null &&
      st.effectivePeriod === 'this_week' &&
      st.committedPeriod === 'this_week' &&
      st.periodFetchCount === 1 &&
      st.effects.length === 0;
    return { ok, observed: { selectedBar: st.selectedBar, effectivePeriod: st.effectivePeriod } };
  }

  if (cid === 'ns_state_007_period_origin_restore') {
    const res = await ctrl.restoreAndNavigateForward();
    const ok =
      JSON.stringify(res.restoredPeriod) === JSON.stringify(c.expected.state.restoredPeriod) &&
      res.restoredOrigin === 'last_30_days' &&
      res.selectedPeriodAfterNavigation === 'last_30_days' &&
      res.canNavigateForwardAfterNavigation === false;
    return { ok, observed: res };
  }

  if (cid === 'ns_state_008_cached_revalidation_recovery') {
    ctrl.seed({
      period: given.period,
      cachedViews: given.displayedCachedResult.views,
      needsRevalidation: true,
    });
    fetchPeriodImpl = async () => ({ views: given.nextRevalidationOutcome.views });
    const st = await ctrl.retryBackgroundRevalidation();
    const ok = st.chartState === 'loaded' && st.views === 7100 && st.needsRevalidation === false;
    return { ok, observed: { views: st.views, needsRevalidation: st.needsRevalidation } };
  }

  if (cid === 'ns_state_009_pull_refresh_inflight_isolation') {
    ctrl.seed({ period: given.period, cachedViews: given.displayedCachedResult.views });
    let releaseOlder;
    const olderPromise = new Promise(res => {
      releaseOlder = () => res(given.olderRequest.resultWhenReleased);
    });
    fetchPeriodImpl = async () => given.refreshRequestResult;
    const p = ctrl.pullToRefresh(olderPromise);
    releaseOlder();
    const res = await p;
    const ok =
      res.refreshingAfterCompletion === false &&
      res.visibleViews === 7200 &&
      res.cachedViewsForNextVisit === 7200;
    return { ok, observed: res };
  }

  if (cid === 'ns_state_010_plan_gate_presentation') {
    ctrl.seed({ countriesState: given.countriesState });
    regionImpl = async () => ({ status: 403, errorCode: 'unauthorized' });
    const res = await ctrl.selectLocationType('regions', given.userCanViewStats);
    const ok =
      res.selectedLocationType === 'regions' &&
      res.regions.type === 'plan_gated' &&
      res.regions.isPlanGated === true &&
      res.regions.isAuthError === false &&
      res.regions.primaryAction === 'explore_plans' &&
      res.regions.ordinaryRetryVisible === false &&
      JSON.stringify(res.countriesStatePreserved) === JSON.stringify(given.countriesState);
    return { ok, observed: res };
  }

  if (cid === 'ns_state_011_metric_reselect_same_noop') {
    ctrl.seed({
      period: given.period,
      selectedMetric: given.displayedMetric,
      persistedMetric: given.persistedMetric,
      chartState: given.chartState,
      periodFetchCount: 1,
    });
    const st = await ctrl.selectMetric('views', false);
    const ok =
      st.period === 'today' &&
      st.chartState === 'loaded' &&
      st.persistedMetric === 'visitors' &&
      st.periodFetchCount === 1 &&
      st.effects.length === 0;
    return { ok, observed: { persistedMetric: st.persistedMetric, effects: st.effects.length } };
  }

  if (cid === 'ns_state_012_bar_tap_toggle_clear') {
    ctrl.seed({
      period: given.committedPeriod,
      selectedMetric: given.selectedMetric,
      currentPoints: [
        { period: '2024-01-14', views: 1000, visitors: 300, likes: 3, comments: 1, posts: 1 },
        { period: '2024-01-15', views: 1500, visitors: 400, likes: 4, comments: 2, posts: 1 },
      ],
      previousPoints: [
        { period: '2024-01-07', views: 800, visitors: 250, likes: 2, comments: 0, posts: 1 },
        { period: '2024-01-08', views: 1200, visitors: 350, likes: 3, comments: 1, posts: 1 },
      ],
      selectedBar: given.selectedBar,
      periodFetchCount: given.periodFetchCount,
    });
    const st = ctrl.tapChartBucket(c.event.index);
    const ok =
      st.committedPeriod === 'last_7_days' &&
      st.effectivePeriod === 'last_7_days' &&
      st.selectedBar === null &&
      JSON.stringify(st.chartHeader) === JSON.stringify(c.expected.state.chartHeader) &&
      JSON.stringify(st.bottomValues) === JSON.stringify(c.expected.state.bottomValues) &&
      st.periodFetchCount === 1;
    return { ok, observed: { selectedBar: st.selectedBar, chartHeader: st.chartHeader } };
  }

  if (cid === 'ns_state_013_foreground_error_retry_recovery') {
    ctrl.seed({
      period: given.period,
      chartState: given.initialChartState,
      bottomStatsState: given.initialBottomStatsState,
      periodFetchCount: 1,
    });
    fetchPeriodImpl = async () => ({ views: 2500, previousViews: 2000 });
    const st = await ctrl.retryLoad();
    const ok =
      st.chartState === 'loaded' &&
      st.bottomStatsState === 'loaded' &&
      st.views === 2500 &&
      st.previousViews === 2000 &&
      st.periodFetchCount === 2;
    return { ok, observed: { chartState: st.chartState, views: st.views, fetchCount: st.periodFetchCount } };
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
    taskId: '04_new_stats',
    androidRefs: { base: '27.1', final: '27.6' },
    contractPath: 'benchmark_projects/wordpress-android/migrations/04_new_stats/canonical/transitions.json',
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
