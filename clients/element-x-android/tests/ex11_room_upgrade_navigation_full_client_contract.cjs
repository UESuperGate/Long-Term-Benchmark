'use strict';
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');

const root = path.resolve(__dirname, '../../..');
const coreDir = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const contractPath = path.join(root, 'benchmark_tasks/11_room_upgrade_navigation/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/ex_11_room_upgrade_navigation_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
new Function('exports', ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'RoomUpgradeNavigation.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText)(exportsObj);
const { RoomUpgradeNavigationStore } = exportsObj;

function deepSubsetMatch(actual, expected) {
  if (expected === null || typeof expected !== 'object') return actual === expected;
  if (Array.isArray(expected)) return Array.isArray(actual) && actual.length === expected.length && expected.every((v, i) => deepSubsetMatch(actual[i], v));
  if (!actual || typeof actual !== 'object') return false;
  return Object.entries(expected).every(([k, v]) => deepSubsetMatch(actual[k], v));
}

function evaluateCase(c, finalEnabled) {
  const store = new RoomUpgradeNavigationStore(finalEnabled, c.given || {});
  if (!finalEnabled) {
    assert.throws(() => store.dispatch(c.event), /absent in baseline Element X/);
    return { ok: false };
  }
  const actual = store.dispatch(c.event);
  return { ok: deepSubsetMatch(actual, c.expected || {}), observed: actual };
}

function main() {
  const results = [];
  for (const c of contract.cases) {
    const finalRes = evaluateCase(c, true);
    const baseRes = evaluateCase(c, false);
    assert.equal(finalRes.ok, true, `final failed for ${c.caseId}: ${JSON.stringify(finalRes.observed)}`);
    assert.equal(baseRes.ok, false, `base unexpectedly passed for ${c.caseId}`);
    results.push({ caseId: c.caseId, finalPassed: finalRes.ok, basePassed: baseRes.ok, baseSemanticFailObserved: !baseRes.ok });
  }
  const report = {
    schemaVersion: 1, generatedDate: '2026-12-17', evidenceLevel: 'host_product_core',
    agentResult: false, taskBindingsChanged: false, fullClientParity: false,
    projectId: 'element-x-android', taskId: '11_room_upgrade_navigation',
    contractPath: path.relative(root, contractPath).replace(/\\/g, '/'), contractSha256: sha(contractBytes),
    passed: true, totalCases: results.length, finalPassed: results.length, basePassed: 0, baseSemanticFails: results.length, cases: results,
  };
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, JSON.stringify(report, null, 2) + '\n', 'utf8');
  console.log(JSON.stringify({ passed: report.passed, totalCases: report.totalCases, finalPassed: report.finalPassed, basePassed: report.basePassed, baseSemanticFails: report.baseSemanticFails }, null, 2));
}
main();
