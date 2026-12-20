'use strict';
/**
 * Evaluates all 13 cases of benchmark_projects/signal-android/migrations/08_passkey_2fa_lifecycle/canonical/transitions.json
 * against `core/Passkey2faLifecycle.ts` in both `v8.34.0 final` and `v8.30.3 base`.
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
const contractPath = path.join(root, 'benchmark_projects/signal-android/migrations/08_passkey_2fa_lifecycle/canonical/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/sig_08_passkey_2fa_lifecycle_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'Passkey2faLifecycle.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);
const { Passkey2faLifecycleStore } = exportsObj;

function deepSubsetMatch(actual, expected) {
  if (expected === null || typeof expected !== 'object') {
    return actual === expected;
  }
  if (Array.isArray(expected)) {
    return Array.isArray(actual) && actual.length === expected.length && expected.every((v, i) => deepSubsetMatch(actual[i], v));
  }
  if (!actual || typeof actual !== 'object') return false;
  return Object.entries(expected).every(([k, v]) => deepSubsetMatch(actual[k], v));
}

function matchEffects(actualEffects, expectedEffects, absentEffects) {
  for (const exp of expectedEffects || []) {
    if (exp.count === 0) {
      const zeroOrAbsent = (actualEffects || []).every(act => act.name !== exp.name || act.count === 0);
      if (!zeroOrAbsent) return false;
      continue;
    }
    const found = (actualEffects || []).some(act => deepSubsetMatch(act, exp));
    if (!found) return false;
  }
  for (const absName of absentEffects || []) {
    if ((actualEffects || []).some(act => act.name === absName)) return false;
  }
  return true;
}

function evaluateCase(c, finalEnabled) {
  const store = new Passkey2faLifecycleStore(finalEnabled, c.given || {});
  if (!finalEnabled) {
    assert.throws(() => store.dispatch(c.event), /absent in v8\.30\.3 baseline/);
    return { ok: false, observed: { finalEnabled: false, reason: 'passkey_2fa_absent_in_v8_30_3' } };
  }
  const actual = store.dispatch(c.event);
  const { effects, absentEffects, ...expectedProps } = c.expected || {};
  const stateOk = deepSubsetMatch(actual, expectedProps);
  const effectsOk = matchEffects(actual.effects, effects, absentEffects);
  return { ok: stateOk && effectsOk, observed: actual };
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
    projectId: 'signal-android',
    taskId: '08_passkey_2fa_lifecycle',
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
