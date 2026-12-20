'use strict';
/**
 * Evaluates all 14 cases of benchmark_projects/wikipedia-android/migrations/06_donation_reminder_v3/canonical/transitions.json
 * against the real shipped Harmony module `core/DonationReminderV3.ts` + `core/Donate.ts` in both
 * `r/50605 final` (`donationReminderV3Enabled: true`) and `r/50603 base` (`donationReminderV3Enabled: false`).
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
const contractPath = path.join(root, 'benchmark_projects/wikipedia-android/migrations/06_donation_reminder_v3/canonical/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/wiki_06_donation_reminder_v3_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const cache = new Map();
function loadCore(name) {
  if (cache.has(name)) return cache.get(name);
  const exportsObj = {};
  cache.set(name, exportsObj);
  const compiled = ts.transpileModule(
    fs.readFileSync(path.join(coreDir, name + '.ts'), 'utf8'),
    { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
  ).outputText;
  new Function('exports', 'require', compiled)(exportsObj, dep => loadCore(dep.replace('./', '')));
  return exportsObj;
}

const { DonationReminderV3Controller, MemoryDonationReminderV3Persistence } = loadCore('DonationReminderV3');

async function evaluateCase(c, enabled) {
  const given = c.given || {};
  const ext = given.external || {};
  let configImpl = async () => {
    if (ext.configResult === 'failure') throw new Error('config_unavailable');
    return {
      minimumAmount: ext.minimumAmount ?? 1.0,
      maximumAmount: ext.maximumAmount ?? 100.0,
      serverPresets: ext.serverPresets || [],
    };
  };
  const persistence = new MemoryDonationReminderV3Persistence(given.persistence || {});
  const ctrl = new DonationReminderV3Controller(enabled, () => configImpl(), persistence);

  if (!enabled) {
    await assert.rejects(() => ctrl.loadConfiguration(1), /disabled in r\/50603 baseline/);
    return { ok: false, observed: { donationReminderV3Enabled: false, reason: 'donation_reminder_v3_50605_gated_off_in_50603' } };
  }

  ctrl.seedUi(given.state || {});
  const ev = c.event;

  if (ev.name === 'loadConfiguration' || ev.name === 'retryConfiguration') {
    const attempt = ev.name === 'retryConfiguration' ? 2 : 1;
    const st = await ctrl.loadConfiguration(attempt);
    const exp = c.expected.state;
    let ok = st.loading === false && st.error === exp.error;
    if (exp.retryVisible !== undefined) ok = ok && st.retryVisible === exp.retryVisible;
    if (exp.amountPresets !== undefined) ok = ok && JSON.stringify(st.amountPresets) === JSON.stringify(exp.amountPresets);
    if (exp.frequencyPresets !== undefined) ok = ok && JSON.stringify(st.frequencyPresets) === JSON.stringify(exp.frequencyPresets);
    if (exp.selectedAmount !== undefined) ok = ok && st.selectedAmount === exp.selectedAmount;
    if (exp.selectedFrequency !== undefined) ok = ok && st.selectedFrequency === exp.selectedFrequency;
    return { ok, observed: { error: st.error, retryVisible: st.retryVisible, amountPresets: st.amountPresets } };
  }

  if (ev.name === 'selectDonationPreset') {
    const st = ctrl.selectDonationPreset(ev.amount, ev.index);
    const ok =
      st.selectedAmount === c.expected.state.selectedAmount &&
      st.amountSource === c.expected.state.amountSource &&
      st.amountError === '' &&
      st.confirmEnabled === true;
    return { ok, observed: { selectedAmount: st.selectedAmount, amountSource: st.amountSource } };
  }

  if (ev.name === 'enterCustomAmount') {
    const st = ctrl.enterCustomAmount(ev.text);
    const exp = c.expected.state;
    const ok =
      st.amountError === exp.amountError &&
      st.confirmEnabled === exp.confirmEnabled &&
      (exp.selectedAmount === undefined || st.selectedAmount === exp.selectedAmount) &&
      (exp.amountSource === undefined || st.amountSource === exp.amountSource);
    return { ok, observed: { amountError: st.amountError, confirmEnabled: st.confirmEnabled } };
  }

  if (ev.name === 'selectReadFrequency') {
    const st = ctrl.selectReadFrequency(ev.frequency, ev.index);
    const ok =
      st.selectedFrequency === c.expected.state.selectedFrequency &&
      st.frequencySource === c.expected.state.frequencySource;
    return { ok, observed: { selectedFrequency: st.selectedFrequency, frequencySource: st.frequencySource } };
  }

  if (ev.name === 'saveReminder') {
    const res = await ctrl.saveReminder(ev.timestamp);
    const ok =
      res.state.saved === true &&
      res.persistence.userEnabled === true &&
      res.persistence.donateAmount === c.expected.persistence.donateAmount &&
      res.persistence.articleFrequency === c.expected.persistence.articleFrequency &&
      res.persistence.setupTimestamp === c.expected.persistence.setupTimestamp;
    return { ok, observed: res.persistence };
  }

  if (ev.name === 'recordQualifiedRead') {
    const p = await ctrl.recordQualifiedRead(ev.timeSpentSec, ext.experimentEnabled !== false);
    const exp = c.expected.persistence;
    const ok =
      p.articleVisit === exp.articleVisit &&
      p.isReminderReady === exp.isReminderReady &&
      p.goalReachedCount === exp.goalReachedCount &&
      (exp.timesReminderShown === undefined || p.timesReminderShown === exp.timesReminderShown);
    return { ok, observed: p };
  }

  if (ev.name === 'consumeReminderPrompt') {
    const res = await ctrl.consumePrompt(ev.currentEpochDay, ext.experimentEnabled !== false);
    const expSt = c.expected.state;
    const expP = c.expected.persistence;
    const ok =
      res.surface === expSt.surface &&
      res.reminderVisible === expSt.reminderVisible &&
      res.persistence.timesReminderShown === expP.timesReminderShown &&
      res.persistence.promptLastSeen === expP.promptLastSeen &&
      res.persistence.isReminderReady === expP.isReminderReady;
    return { ok, observed: res };
  }

  throw new Error('Unhandled event: ' + ev.name);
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
    taskId: '06_donation_reminder_v3',
    androidRefs: { base: 'r/50603', final: 'r/50605' },
    contractPath: 'benchmark_projects/wikipedia-android/migrations/06_donation_reminder_v3/canonical/transitions.json',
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
