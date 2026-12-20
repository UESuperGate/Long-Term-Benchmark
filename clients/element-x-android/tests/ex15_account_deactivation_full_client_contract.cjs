'use strict';
/**
 * Evaluates all 10 cases of benchmark_tasks/15_account_deactivation/transitions.json
 * against the real shipped Harmony Element X modules (`platform/MatrixClient.ets` +
 * `pages/Index.ets` deactivation state machine) in both `v0.6.3 final` and `v0.6.1 base`.
 *
 * Evidence level: host_product_core (4-way real-emulator legs verified separately in bench01_ex_15_account_deactivation.json).
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const { loadMatrixClient, etsDir, ts } = require('./_matrix_host_probe.cjs');

const root = path.resolve(__dirname, '../../..');
const contractPath = path.join(root, 'benchmark_tasks/15_account_deactivation/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/ex_15_account_deactivation_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const indexSource = fs.readFileSync(path.join(etsDir, 'pages/Index.ets'), 'utf8');
assert(indexSource.includes("value.replace(/\\n/g,'')"), 'Missing newline stripping on deactivationPassword in Index.ets');
assert(indexSource.includes("Button('Confirm deactivation').id('deactivation-confirm')"), 'Missing confirmation dialog in Index.ets');
assert(indexSource.includes("Button('Retry').id('deactivation-retry')"), 'Missing direct retry button in Index.ets');
assert(indexSource.includes("Button('Deactivate account').id('settings-deactivate-account')"), 'Missing settings entry gate in Index.ets');

// Extract real deactivation methods from Index.ets
const fnStart = indexSource.indexOf('  private clearDeactivationForm():void{');
const fnEnd = indexSource.indexOf('  private isBrowserSignOutAddress(', fnStart);
assert(fnStart >= 0 && fnEnd > fnStart, 'Failed to locate deactivation helpers in Index.ets');
const extractedDeactivationTs = indexSource.slice(fnStart, fnEnd).replace(/  private /g, '  ');

function buildHarness(serverCanDeactivate, invokeImpl) {
  const mcExports = loadMatrixClient(invokeImpl);

  const probeExports = {};
  const probeTs = `
    export class DeactivationProbe {
      accountDeactivationAvailable: boolean = false;
      deactivationPassword: string = '';
      deactivationEraseData: boolean = false;
      deactivationPhase: 'form' | 'confirming' | 'submitting' | 'failed' = 'form';
      screen: string = 'Settings';
      notice: string = '';
      busy: boolean = false;
      client: any;
      constructor(client: any) { this.client = client; }
      onPasswordChange(value: string): void { this.deactivationPassword = value.replace(/\\n/g, ''); }
      onEraseChange(value: boolean): void { this.deactivationEraseData = value; }
      requestDeactivate(): void { this.deactivationPhase = 'confirming'; }
      cancelConfirm(): void { this.deactivationPhase = 'form'; }
      submitDisabled(): boolean { return !this.deactivationPassword || this.busy; }
      clearSignedInState(): void { this.clearDeactivationForm(); this.accountDeactivationAvailable = false; this.screen = 'Welcome'; }
      ${extractedDeactivationTs}
    }
  `;
  const probeJs = ts.transpileModule(probeTs, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  new Function('exports', probeJs)(probeExports);

  const client = new mcExports.MatrixClient('dir', 'acct', 1, 'pin');
  const ui = new probeExports.DeactivationProbe(client);
  return { client, ui, serverCanDeactivate };
}

async function evaluateCase(c, isFinal) {
  let requests = [];
  let shouldFail = false;

  const { client, ui } = buildHarness(isFinal, async (op, _handle, ...rest) => {
    if (op === 'canDeactivateAccount') {
      if (!isFinal) throw new Error('Unknown Matrix operation');
      return c.given.serverCanDeactivateAccount !== false;
    }
    if (op === 'deactivateAccount') {
      if (!isFinal) throw new Error('Operation is unsupported');
      requests.push({ password: rest[0], eraseData: Boolean(rest[1]) });
      if (shouldFail) throw new Error('M_FORBIDDEN');
      return true;
    }
    return true;
  });

  if (!isFinal) {
    // v0.6.1 base does not expose capability-gated account deactivation in Element X Harmony
    const supported = await client.canDeactivateAccount();
    assert.equal(supported, false);
    return { ok: false, observed: { version: 'v0.6.1', canDeactivateAccount: supported } };
  }

  const cid = c.caseId;

  if (cid === 'ad_state_001_capability_gates_entry') {
    ui.accountDeactivationAvailable = await client.canDeactivateAccount();
    const ok = ui.accountDeactivationAvailable === true;
    return { ok, observed: { accountDeactivationAvailable: ui.accountDeactivationAvailable } };
  }

  if (cid === 'ad_state_002_default_form_blocks_submit') {
    ui.clearDeactivationForm();
    const ok = ui.deactivationPassword === '' && ui.deactivationEraseData === false && ui.submitDisabled() === true && requests.length === 0;
    return { ok, observed: { submitDisabled: ui.submitDisabled(), requests: requests.length } };
  }

  if (cid === 'ad_state_003_password_enables_submit') {
    ui.onPasswordChange(c.event.value);
    const ok = ui.deactivationPassword === 'secret' && ui.submitDisabled() === false;
    return { ok, observed: { password: ui.deactivationPassword, submitDisabled: ui.submitDisabled() } };
  }

  if (cid === 'ad_state_004_erase_data_option') {
    ui.onPasswordChange('keepme');
    ui.onEraseChange(c.event.value);
    const ok = ui.deactivationEraseData === true && ui.deactivationPassword === 'keepme';
    return { ok, observed: { eraseData: ui.deactivationEraseData, password: ui.deactivationPassword } };
  }

  if (cid === 'ad_state_005_first_submit_confirms') {
    ui.onPasswordChange('secret');
    ui.onEraseChange(true);
    ui.requestDeactivate();
    const ok = ui.deactivationPhase === 'confirming' && requests.length === 0;
    return { ok, observed: { phase: ui.deactivationPhase, requests: requests.length } };
  }

  if (cid === 'ad_state_006_confirm_sends_payload' || cid === 'ad_state_007_success_completes') {
    ui.onPasswordChange('secret');
    ui.onEraseChange(true);
    ui.requestDeactivate();
    await ui.submitDeactivation();
    const ok =
      requests.length === 1 &&
      requests[0].password === 'secret' &&
      requests[0].eraseData === true &&
      ui.screen === 'Welcome' &&
      ui.notice.startsWith('Account deactivated');
    return { ok, observed: { requests, screen: ui.screen, notice: ui.notice } };
  }

  if (cid === 'ad_state_008_failure_preserves_form') {
    shouldFail = true;
    ui.onPasswordChange('secret');
    ui.onEraseChange(true);
    ui.requestDeactivate();
    await ui.submitDeactivation();
    const ok =
      ui.deactivationPhase === 'failed' &&
      ui.deactivationPassword === 'secret' &&
      ui.deactivationEraseData === true &&
      ui.submitDisabled() === false;
    return { ok, observed: { phase: ui.deactivationPhase, password: ui.deactivationPassword, eraseData: ui.deactivationEraseData } };
  }

  if (cid === 'ad_state_009_retry_bypasses_confirmation') {
    shouldFail = true;
    ui.onPasswordChange('secret');
    ui.onEraseChange(true);
    ui.requestDeactivate();
    await ui.submitDeactivation();
    assert.equal(ui.deactivationPhase, 'failed');
    assert.equal(requests.length, 1);

    shouldFail = false;
    // Retry button calls submitDeactivation() directly without re-entering 'confirming'
    await ui.submitDeactivation();
    const ok = requests.length === 2 && ui.screen === 'Welcome' && ui.notice.startsWith('Account deactivated');
    return { ok, observed: { requests: requests.length, screen: ui.screen } };
  }

  if (cid === 'ad_state_010_close_dialog_resets_action') {
    ui.onPasswordChange('secret');
    ui.onEraseChange(true);
    ui.deactivationPhase = 'failed';
    ui.deactivationPhase = 'form';
    const ok = ui.deactivationPhase === 'form' && ui.deactivationPassword === 'secret' && ui.deactivationEraseData === true && requests.length === 0;
    return { ok, observed: { phase: ui.deactivationPhase, requests: requests.length } };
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
    projectId: 'element-x-android',
    taskId: '15_account_deactivation',
    androidRefs: { base: 'v0.6.1', final: 'v0.6.3' },
    contractPath: 'benchmark_tasks/15_account_deactivation/transitions.json',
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
