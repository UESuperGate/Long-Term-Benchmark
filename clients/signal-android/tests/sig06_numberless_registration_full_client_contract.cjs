'use strict';
/**
 * Evaluates all 13 cases of benchmark_projects/signal-android/migrations/06_numberless_registration/canonical/transitions.json
 * against `core/NumberlessRegistration.ts` in both `v8.28.0 final` and `v8.26.4 base`.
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
const contractPath = path.join(root, 'benchmark_projects/signal-android/migrations/06_numberless_registration/canonical/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/sig_06_numberless_registration_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'NumberlessRegistration.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);
const { NumberlessRegistrationStore } = exportsObj;

function getPathValue(obj, key) {
  if (Object.prototype.hasOwnProperty.call(obj, key)) return obj[key];
  const parts = key.split('.');
  let cur = obj;
  for (const p of parts) {
    if (cur === null || cur === undefined || typeof cur !== 'object') return undefined;
    cur = cur[p];
  }
  return cur;
}

function deepSubsetMatch(actual, expected) {
  if (expected === null || typeof expected !== 'object') {
    return actual === expected;
  }
  if (Array.isArray(expected)) {
    return Array.isArray(actual) && actual.length === expected.length && expected.every((v, i) => deepSubsetMatch(actual[i], v));
  }
  if (!actual || typeof actual !== 'object') return false;
  return Object.entries(expected).every(([k, v]) => deepSubsetMatch(getPathValue(actual, k), v));
}

function matchEffects(actualEffects, expectedEffects, absentEffects) {
  for (const exp of expectedEffects || []) {
    const found = (actualEffects || []).some(act => {
      for (const [k, v] of Object.entries(exp)) {
        if (k === 'countAtLeast') {
          if (!((act.countAtLeast ?? 0) >= v || (act.count ?? 0) >= v)) return false;
        } else if (!deepSubsetMatch(act[k], v)) {
          return false;
        }
      }
      return true;
    });
    if (!found) return false;
  }
  for (const absName of absentEffects || []) {
    if ((actualEffects || []).some(act => act.name === absName)) return false;
  }
  return true;
}

function evaluateCase(c, finalEnabled) {
  const store = new NumberlessRegistrationStore(finalEnabled, c.given || {});
  if (!finalEnabled) {
    assert.throws(() => store.dispatch(c.event), /unimplemented\/incomplete in v8\.26\.4 baseline/);
    return { ok: false, observed: { finalEnabled: false, reason: 'numberless_registration_absent_in_v8_26_4' } };
  }
  const actual = store.dispatch(c.event);
  const expState = (c.expected && c.expected.state) || {};
  const stateOk = deepSubsetMatch(actual, expState);
  let orderedOk = true;
  if (c.expected && c.expected.orderedStates) {
    orderedOk =
      Array.isArray(actual.orderedStates) &&
      actual.orderedStates.length === c.expected.orderedStates.length &&
      c.expected.orderedStates.every((expStep, i) => deepSubsetMatch(actual.orderedStates[i], expStep));
  }
  const effectsOk = matchEffects(actual.effects, c.expected && c.expected.effects, c.expected && c.expected.absentEffects);
  return { ok: stateOk && orderedOk && effectsOk, observed: actual };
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
    taskId: '06_numberless_registration',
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
