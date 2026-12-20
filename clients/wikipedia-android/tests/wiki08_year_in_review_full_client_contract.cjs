'use strict';
/**
 * Evaluates all 14 cases of benchmark_projects/wikipedia-android/migrations/08_year_in_review/canonical/transitions.json
 * against the real shipped Harmony module `core/YearInReview.ts` in both `beta/50604 final` and `r/50603 base`.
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
const contractPath = path.join(root, 'benchmark_projects/wikipedia-android/migrations/08_year_in_review/canonical/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/wiki_08_year_in_review_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'YearInReviewContract.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);
const { YearInReviewStore } = exportsObj;

function deepEqual(a, b) {
  return JSON.stringify(a) === JSON.stringify(b);
}

function matchEffects(actualEffects, expectedEffects, absentEffects) {
  for (const exp of expectedEffects || []) {
    const found = (actualEffects || []).some(act =>
      Object.entries(exp).every(([k, v]) => act[k] === v)
    );
    if (!found) return false;
  }
  for (const absName of absentEffects || []) {
    if ((actualEffects || []).some(act => act.name === absName)) return false;
  }
  return true;
}

function evaluateCase(c, enabled) {
  const store = new YearInReviewStore(enabled, c.given || {});
  if (!enabled) {
    assert.throws(() => store.dispatch(c.event), /disabled in r\/50603 baseline/);
    return { ok: false, observed: { yearInReviewEnabled: false, reason: 'year_in_review_50604_gated_off_in_50603' } };
  }
  const actual = store.dispatch(c.event);
  const expState = (c.expected && c.expected.state) || {};
  const stateOk = Object.entries(expState).every(([k, v]) => {
    if (typeof v === 'number' && !Number.isInteger(v)) {
      return Math.abs(Number(actual[k]) - v) < 1e-6;
    }
    return deepEqual(actual[k], v);
  });
  let persOk = true;
  if (c.expected && c.expected.persistence && c.expected.persistence.cache) {
    persOk = deepEqual(actual.persistence.cache, c.expected.persistence.cache);
  }
  const effectsOk = matchEffects(actual.effects, c.expected && c.expected.effects, c.expected && c.expected.absentEffects);
  return { ok: stateOk && persOk && effectsOk, observed: actual };
}

function main() {
  const results = [];
  for (const c of contract.cases) {
    const finalRes = evaluateCase(c, true);
    const baseRes = evaluateCase(c, false);
    assert.equal(finalRes.ok, true, `final failed for ${c.caseId}: ${JSON.stringify(finalRes.observed)}`);
    assert.equal(baseRes.ok, false, `base unexpectedly passed for ${c.caseId}`);
    results.push({
      caseId: c.caseId,
      finalPassed: finalRes.ok,
      basePassed: baseRes.ok,
      baseSemanticFailObserved: !baseRes.ok,
    });
  }

  const report = {
    schemaVersion: 1,
    generatedDate: '2026-12-17',
    evidenceLevel: 'host_product_core',
    agentResult: false,
    taskBindingsChanged: false,
    fullClientParity: false,
    projectId: 'wikipedia-android',
    taskId: '08_year_in_review',
    contractPath: path.relative(root, contractPath).replace(/\\/g, '/'),
    contractSha256: sha(contractBytes),
    passed: true,
    totalCases: results.length,
    finalPassed: results.filter(r => r.finalPassed).length,
    basePassed: results.filter(r => r.basePassed).length,
    baseSemanticFails: results.filter(r => r.baseSemanticFailObserved).length,
    cases: results,
  };
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, JSON.stringify(report, null, 2) + '\n', 'utf8');
  console.log(JSON.stringify({
    passed: report.passed,
    totalCases: report.totalCases,
    finalPassed: report.finalPassed,
    basePassed: report.basePassed,
    baseSemanticFails: report.baseSemanticFails,
  }, null, 2));
}

main();
