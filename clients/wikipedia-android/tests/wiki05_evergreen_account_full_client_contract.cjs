'use strict';
/**
 * Evaluates all 14 cases of benchmark_projects/wikipedia-android/migrations/05_evergreen_account/canonical/transitions.json
 * against the real shipped Harmony module `core/EvergreenAccount.ts` in both `beta/50604 final` and `r/50603 base`.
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
const contractPath = path.join(root, 'benchmark_projects/wikipedia-android/migrations/05_evergreen_account/canonical/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/wiki_05_evergreen_account_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'EvergreenAccount.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);

const { EvergreenAccountController, MemoryEvergreenPrefsPersistence } = exportsObj;

async function evaluateCase(c, enabled) {
  const given = c.given || {};
  const clockDate = given.clockDate || '2026-09-02';
  const prefs = new MemoryEvergreenPrefsPersistence({
    impressions: given.impressions || 0,
    lastImpressionDate: given.lastImpressionDate || '',
  });
  const ctrl = new EvergreenAccountController(enabled, clockDate, prefs);

  if (!enabled) {
    await assert.rejects(() => ctrl.evaluateShouldShow(), /disabled in r\/50603 baseline/);
    return { ok: false, observed: { evergreenAccountEnabled: false, reason: 'evergreen_account_50604_gated_off_in_50603' } };
  }

  if (given.account === 'registered') ctrl.setRegisteredAccount(true);
  const days =
    given.distinctReadingDays ||
    given.distinctReadingDaysAfterLastImpression ||
    given.distinctRecentReadingDays ||
    [];
  ctrl.setReadingDays(days);

  const ev = c.event.name;

  if (ev === 'resumeApplication') {
    const res = await ctrl.resumeApplication();
    const expDec = c.expected.decision;
    const expState = c.expected.state;
    const expPers = c.expected.persistence;
    const ok =
      res.decision.evaluated === expDec.evaluated &&
      res.decision.shouldShow === expDec.shouldShow &&
      res.surface === expState.surface &&
      res.persistence.impressions === expPers.impressions &&
      res.persistence.lastImpressionDate === expPers.lastImpressionDate;
    return { ok, observed: { decision: res.decision, surface: res.surface, persistence: res.persistence } };
  }

  if (ev === 'openExternalArticleDeepLink') {
    const res = await ctrl.openExternalArticleDeepLink(c.expected.state.article);
    const ok =
      res.routing.externalArticleLinkDetected === true &&
      res.routing.encouragementConsidered === false &&
      res.surface === 'article' &&
      res.visible === false &&
      res.persistence.impressions === 0 &&
      res.persistence.lastImpressionDate === '';
    return { ok, observed: res };
  }

  if (ev === 'pressPermanentCloseAndRelaunch') {
    const res = await ctrl.pressPermanentCloseAndRelaunch();
    const ok =
      res.decisionAfterRelaunch.shouldShow === false &&
      res.surface === 'main' &&
      res.visible === false &&
      res.persistence.impressions === 100 &&
      res.persistence.lastImpressionDate === '2026-09-02';
    return { ok, observed: res };
  }

  if (ev === 'maybeLater') {
    const res = await ctrl.maybeLater();
    const ok =
      res.surface === 'main' &&
      res.visible === false &&
      res.persistence.impressions === 1 &&
      res.persistence.lastImpressionDate === '2026-09-02';
    return { ok, observed: res };
  }

  if (ev === 'createAccountAndCompleteSuccessfully') {
    const res = await ctrl.completeCreateAccount(c.event.authenticationLeafResult);
    const expAcc = c.expected.state.account || 'logged_out';
    const ok =
      res.decisionAfterRelaunch.shouldShow === c.expected.decisionAfterRelaunch.shouldShow &&
      res.account === expAcc &&
      res.surface === c.expected.state.surface &&
      res.visible === false &&
      res.persistence.impressions === c.expected.persistence.impressions;
    return { ok, observed: { account: res.account, decisionAfterRelaunch: res.decisionAfterRelaunch, persistence: res.persistence } };
  }

  throw new Error('Unhandled event: ' + ev);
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
    projectId: 'wikipedia-android',
    taskId: '05_evergreen_account',
    androidRefs: { base: 'r/50603', final: 'beta/50604' },
    contractPath: 'benchmark_projects/wikipedia-android/migrations/05_evergreen_account/canonical/transitions.json',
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
