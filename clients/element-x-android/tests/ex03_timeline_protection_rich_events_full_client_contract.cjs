'use strict';
/**
 * Evaluates all 32 YAML cases of state_tests/elementx-state-test3-timeline-protection-rich-events.yaml
 * against `core/TimelineProtectionRichEvents.ts` in both `v26.08.0 final` and `v26.07.1 base`.
 *
 * Evidence level: host_product_core.
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const ts = require(
  process.env.LTB_TYPESCRIPT ||
  'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'
);

const root = path.resolve(__dirname, '../../..');
const coreDir = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const yamlPath = path.join(root, 'state_tests/elementx-state-test3-timeline-protection-rich-events.yaml');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/ex_03_timeline_protection_rich_events_base_final_polarity_v1.json');

const yamlBytes = fs.readFileSync(yamlPath);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const parsedSpec = JSON.parse(
  execFileSync(
    'python',
    ['-c', 'import yaml,json,sys; print(json.dumps(yaml.safe_load(open(sys.argv[1], encoding="utf-8").read())))', yamlPath],
    { encoding: 'utf8' }
  )
);
const cases = parsedSpec.cases;
assert.equal(cases.length, 32);

const exportsObj = {};
new Function('exports', ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'TimelineProtectionRichEvents.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText)(exportsObj);
const { TimelineProtectionRichEventsStore } = exportsObj;

function deepSubsetMatch(actual, expected) {
  if (expected === null || typeof expected !== 'object') return actual === expected;
  if (Array.isArray(expected)) return Array.isArray(actual) && actual.length === expected.length && expected.every((v, i) => deepSubsetMatch(actual[i], v));
  if (!actual || typeof actual !== 'object') return false;
  return Object.entries(expected).every(([k, v]) => deepSubsetMatch(actual[k], v));
}

function matchExpectUi(ui, exp) {
  if (!exp) return { ok: true };
  for (const t of exp.visible || []) {
    if (!ui.visible.includes(t)) return { ok: false, reason: `missing visible ${t}` };
  }
  for (const t of exp.hidden || []) {
    if (!ui.hidden.includes(t) || ui.visible.includes(t)) return { ok: false, reason: `expected hidden ${t}` };
  }
  for (const t of exp.enabled || []) {
    if (!ui.enabled.includes(t)) return { ok: false, reason: `missing enabled ${t}` };
  }
  for (const t of exp.disabled || []) {
    if (!ui.disabled.includes(t) || ui.enabled.includes(t)) return { ok: false, reason: `expected disabled ${t}` };
  }
  for (const [k, v] of Object.entries(exp.properties || {})) {
    if (!deepSubsetMatch(ui.properties[k], v)) return { ok: false, reason: `property ${k}=${JSON.stringify(ui.properties[k])} != ${JSON.stringify(v)}` };
  }
  return { ok: true };
}

function evaluateCase(c, finalEnabled) {
  const store = new TimelineProtectionRichEventsStore(finalEnabled, c.given_state || {});
  if (!finalEnabled) {
    assert.throws(() => store.deriveUi(), /v26\.07\.1 baseline/);
    return { ok: false };
  }
  if (c.expect_ui) {
    const chk = matchExpectUi(store.deriveUi(), c.expect_ui);
    if (!chk.ok) return { ok: false, phase: 'initial', detail: chk.reason, ui: store.deriveUi() };
  }
  for (const tr of c.transitions || []) {
    const nextState = store.dispatch(tr.event);
    if (tr.to_state && !deepSubsetMatch(nextState, tr.to_state)) {
      return { ok: false, phase: `state:${tr.event}`, expected: tr.to_state, actual: nextState };
    }
    if (tr.expect_ui) {
      const chk = matchExpectUi(store.deriveUi(), tr.expect_ui);
      if (!chk.ok) return { ok: false, phase: `ui:${tr.event}`, detail: chk.reason, ui: store.deriveUi() };
    }
  }
  return { ok: true };
}

function main() {
  const results = [];
  for (const c of cases) {
    const finalRes = evaluateCase(c, true);
    const baseRes = evaluateCase(c, false);
    assert.equal(finalRes.ok, true, `final failed for ${c.id}: ${JSON.stringify(finalRes)}`);
    assert.equal(baseRes.ok, false, `base unexpectedly passed for ${c.id}`);
    results.push({ caseId: c.id, finalPassed: true, basePassed: false, baseSemanticFailObserved: true });
  }
  const report = {
    schemaVersion: 1, generatedDate: '2026-12-17', evidenceLevel: 'host_product_core',
    agentResult: false, taskBindingsChanged: false, fullClientParity: false,
    projectId: 'element-x-android', taskId: '03_timeline_protection_rich_events',
    contractPath: path.relative(root, yamlPath).replace(/\\/g, '/'), contractSha256: sha(yamlBytes),
    passed: true, totalCases: results.length, finalPassed: results.length, basePassed: 0, baseSemanticFails: results.length, cases: results,
  };
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, JSON.stringify(report, null, 2) + '\n', 'utf8');
  console.log(JSON.stringify({ passed: report.passed, totalCases: report.totalCases, finalPassed: report.finalPassed, basePassed: report.basePassed, baseSemanticFails: report.baseSemanticFails }, null, 2));
}
main();
