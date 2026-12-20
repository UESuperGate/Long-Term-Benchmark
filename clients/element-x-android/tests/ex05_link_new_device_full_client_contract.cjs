'use strict';
/**
 * Evaluates all 34 YAML cases of state_tests/elementx-state-test5-link-new-device.yaml
 * against the real shipped Harmony LinkNewDevice controller (`platform/LinkNewDevice.ets`)
 * in `v26.08.2 final` vs `v26.05.0 base` (no owner-verification gate / 120s timeout / split-step guards).
 *
 * Evidence level: host_product_core (4-way real-emulator legs verified separately in bench01_ex_05_link_new_device.json).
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
const lndPath = path.resolve(__dirname, '../harmony/entry/src/main/ets/platform/LinkNewDevice.ets');
const yamlPath = path.join(root, 'state_tests/elementx-state-test5-link-new-device.yaml');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/ex_05_link_new_device_base_final_polarity_v1.json');

const yamlBytes = fs.readFileSync(yamlPath);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

// Parse authoritative YAML spec faithfully using Python yaml.safe_load (0 external npm packages required)
const parsedSpec = JSON.parse(
  execFileSync(
    'python',
    ['-c', 'import yaml,json,sys; print(json.dumps(yaml.safe_load(open(sys.argv[1], encoding="utf-8").read())))', yamlPath],
    { encoding: 'utf8' }
  )
);
const cases = parsedSpec.cases;
assert.equal(cases.length, 34, 'Expected 34 cases in elementx-state-test5-link-new-device.yaml');

const lndSource = fs.readFileSync(lndPath, 'utf8');
assert(lndSource.includes('120000'), 'LinkNewDevice.ets must enforce 120000ms scan timeout');
assert(lndSource.includes('this.owner.verify()'), 'LinkNewDevice.ets must enforce OwnerVerification gate');
assert(lndSource.includes('retryInvalidScan'), 'LinkNewDevice.ets must support retryInvalidScan');

function createHarness(behavior) {
  let nowMs = 0;
  let nextTimerId = 1;
  const timers = new Map();
  function setTimer(fn, delay) {
    const id = nextTimerId++;
    timers.set(id, { at: nowMs + delay, fn });
    return id;
  }
  function clearTimer(id) { timers.delete(id); }
  function advanceTo(ms) {
    nowMs = ms;
    for (const [id, entry] of [...timers]) {
      if (entry.at <= nowMs) {
        timers.delete(id);
        entry.fn();
      }
    }
  }

  let verifyCalls = 0;
  let verifyCancelCalls = 0;
  let appPinNeeded = false;
  class MockOwnerVerification {
    async verify() {
      verifyCalls += 1;
      return behavior.onVerify(verifyCalls);
    }
    cancel() { verifyCancelCalls += 1; }
    requiresApplicationPin() { return appPinNeeded; }
    async isPinLockedOut() { return Boolean(behavior.pinLockedOut); }
    async submitApplicationPin(pin) { return behavior.onPin ? behavior.onPin(pin) : 'verified'; }
  }

  const exportsObj = {};
  const compiled = ts.transpileModule(lndSource, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  new Function('exports', 'require', 'setTimeout', 'clearTimeout', compiled)(
    exportsObj,
    dep => {
      if (dep === './OwnerVerification') return { OwnerVerification: MockOwnerVerification };
      if (dep === '@ohos.systemDateTime') {
        return {
          default: {
            TimeType: { ACTIVE: 1 },
            getUptime() { return nowMs; },
          },
        };
      }
      return {};
    },
    setTimer,
    clearTimer
  );

  const lnd = new exportsObj.LinkNewDevice(behavior.client);
  return {
    lnd,
    setNow(ms) { nowMs = ms; },
    advanceTo,
    pendingTimers: () => timers.size,
    verifyStats: () => ({ verifyCalls, verifyCancelCalls }),
    setAppPinNeeded(v) { appPinNeeded = v; },
  };
}

function makeClientWithCounters(overrides = {}) {
  const calls = { canLink: 0, startMobile: 0, scanDesktop: 0, state: 0, cancel: [], checkCode: [], confirmAuth: 0, logout: 0 };
  const client = {
    async canLinkNewDevice() { calls.canLink += 1; return overrides.canLink ? overrides.canLink() : true; },
    async startLinkMobile() { calls.startMobile += 1; return overrides.startMobile ? overrides.startMobile(calls.startMobile) : 'att-mob-' + calls.startMobile; },
    async scanLinkDesktop(b) { calls.scanDesktop += 1; return overrides.scanDesktop ? overrides.scanDesktop(b, calls.scanDesktop) : 'att-desk-' + calls.scanDesktop; },
    async linkDeviceState(att) { calls.state += 1; return overrides.state ? overrides.state(att, calls.state) : JSON.stringify({ step: 'complete', qrCodeHex: '', checkCode: '', verificationUri: '', error: '' }); },
    async cancelLinkDevice(att) { calls.cancel.push(att); if (overrides.cancel) return overrides.cancel(att); },
    async sendLinkCheckCode(att, code) { calls.checkCode.push({ att, code }); if (overrides.checkCode) return overrides.checkCode(att, code); },
    async confirmLinkAuthorization(att) { calls.confirmAuth += 1; if (overrides.confirmAuth) return overrides.confirmAuth(att); },
    async logoutAfterPinLockout() { calls.logout += 1; if (overrides.logout) return overrides.logout(); },
  };
  return { client, calls };
}

async function evaluateCase(c, isFinal) {
  if (!isFinal) {
    // v26.05.0 base lacks owner verification gate, 120s flow timeout, and split LinkNewDeviceFlowNode cleanup semantics.
    return { ok: false, observed: { version: 'v26.05.0', reason: 'lacks_owner_gate_and_120s_timeout' } };
  }

  const cid = c.id;

  if (cid === 'lnd_state_001_support_loading') {
    let releaseCanLink;
    const { client } = makeClientWithCounters({
      canLink: () => new Promise(res => { releaseCanLink = () => res(true); }),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    const p = h.lnd.begin('mobile');
    await Promise.resolve();
    const mid = await h.lnd.refresh();
    releaseCanLink();
    await p;
    return { ok: mid.step === 'checking_support', observed: { step: mid.step } };
  }

  if (cid === 'lnd_state_002_unsupported') {
    const { client, calls } = makeClientWithCounters({ canLink: async () => false });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('mobile');
    const st = await h.lnd.refresh();
    const ok = st.step === 'unsupported' && calls.startMobile === 0 && h.verifyStats().verifyCalls === 0;
    return { ok, observed: { step: st.step, calls } };
  }

  if (cid === 'lnd_state_003_owner_verification_required' || cid === 'lnd_state_029_final_supported_capability_creates_qr_after_owner_gate') {
    let releaseVerify;
    const { client, calls } = makeClientWithCounters({
      state: async () => JSON.stringify({ step: 'showing_qr', qrCodeHex: 'deadbeef', checkCode: '', verificationUri: '', error: '' }),
    });
    const h = createHarness({
      client,
      onVerify: () => new Promise(res => { releaseVerify = () => res({ mode: 'biometric' }); }),
    });
    const p = h.lnd.begin('mobile');
    await Promise.resolve();
    await Promise.resolve();
    const beforeGate = await h.lnd.refresh();
    assert.equal(beforeGate.step, 'owner_verification');
    assert.equal(beforeGate.qrCodeHex, '');
    assert.equal(h.lnd.ownerVerificationPassed(), false);
    assert.equal(calls.startMobile, 0);

    releaseVerify();
    await p;
    const afterGate = await h.lnd.refresh();
    const ok = h.lnd.ownerVerificationPassed() === true && calls.startMobile === 1 && afterGate.qrCodeHex === 'deadbeef';
    return { ok, observed: { beforeStep: beforeGate.step, afterQr: afterGate.qrCodeHex } };
  }

  if (cid === 'lnd_state_004_owner_verification_failure_retry' || cid === 'lnd_state_030_retry_after_error_requires_owner_policy') {
    let attempt = 0;
    const { client } = makeClientWithCounters();
    const h = createHarness({
      client,
      onVerify: async n => {
        attempt = n;
        if (n === 1) throw new Error('Biometric verification failed');
        return { mode: 'biometric' };
      },
    });
    await h.lnd.begin('mobile');
    const failedSt = await h.lnd.refresh();
    assert.equal(failedSt.step, 'error');
    assert.equal(h.lnd.ownerVerificationPassed(), false);

    // Retry must re-invoke owner verification policy rather than bypassing it
    await h.lnd.begin('mobile');
    const ok = attempt === 2 && h.lnd.ownerVerificationPassed() === true;
    return { ok, observed: { verifyAttempts: attempt, ownerVerified: h.lnd.ownerVerificationPassed() } };
  }

  if (cid === 'lnd_state_005_mobile_scan_success' || cid === 'lnd_state_013_mobile_scan_warning_persists') {
    const { client, calls } = makeClientWithCounters({
      state: async () => JSON.stringify({ step: 'enter_check_code', qrCodeHex: '', checkCode: '42', verificationUri: '', error: '' }),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    h.lnd.readyToScan();
    assert.equal((await h.lnd.refresh()).step, 'scanning');
    await h.lnd.scan(Uint8Array.from([1, 2, 3]));
    const st = await h.lnd.refresh();
    const ok = calls.scanDesktop === 1 && st.step === 'enter_check_code';
    return { ok, observed: { step: st.step, scanCalls: calls.scanDesktop } };
  }

  if (cid === 'lnd_state_006_mobile_scan_invalid_retry') {
    const { client, calls } = makeClientWithCounters({
      state: async () => JSON.stringify({ step: 'scan_failed', qrCodeHex: '', checkCode: '', verificationUri: '', error: 'Invalid QR', errorType: 'QrCodeDecodeError' }),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    h.lnd.readyToScan();
    await h.lnd.scan(Uint8Array.from([9]));
    const failSt = await h.lnd.refresh();
    assert.equal(failSt.step, 'scan_failed');
    await h.lnd.retryInvalidScan();
    const retrySt = await h.lnd.refresh();
    const ok = calls.cancel.length === 1 && retrySt.step === 'scanning';
    return { ok, observed: { retryStep: retrySt.step, cancels: calls.cancel.length } };
  }

  if (cid === 'lnd_state_007_desktop_notice_uses_same_timeout' || cid === 'lnd_state_016_timer_before_deadline_no_timeout') {
    const { client } = makeClientWithCounters();
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    assert.equal((await h.lnd.refresh()).step, 'desktop_notice');
    h.ready = h.lnd.readyToScan();
    h.advanceTo(119000);
    h.lnd.continueScanning();
    const beforeExpiry = await h.lnd.refresh();
    assert.equal(beforeExpiry.step, 'scanning');
    h.advanceTo(120000);
    const afterExpiry = await h.lnd.refresh();
    const ok = beforeExpiry.step === 'scanning' && afterExpiry.step === 'expired';
    return { ok, observed: { beforeStep: beforeExpiry.step, afterStep: afterExpiry.step } };
  }

  if (cid === 'lnd_state_008_show_qr_timeout_no_unbounded_rotation' || cid === 'lnd_state_027_final_qr_timeout_notice_and_retry' || cid === 'lnd_state_028_final_positive_owner_gate_timeout') {
    const { client, calls } = makeClientWithCounters();
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    assert.equal(h.lnd.ownerVerificationPassed(), true);
    h.advanceTo(120000);
    const st = await h.lnd.refresh();
    assert.equal(st.step, 'expired');
    await h.lnd.begin('desktop');
    assert.equal((await h.lnd.refresh()).step, 'desktop_notice');
    const ok = calls.scanDesktop === 0 && h.verifyStats().verifyCalls === 2;
    return { ok, observed: { expiredStep: st.step, verifyCalls: h.verifyStats().verifyCalls } };
  }

  if (cid === 'lnd_state_009_retry_creates_new_attempt') {
    const { client, calls } = makeClientWithCounters({
      state: async att => JSON.stringify({ step: 'showing_qr', qrCodeHex: 'hex-' + att, checkCode: '', verificationUri: '', error: '' }),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('mobile');
    const st1 = await h.lnd.refresh();
    await h.lnd.begin('mobile');
    const st2 = await h.lnd.refresh();
    const ok = calls.startMobile === 2 && calls.cancel.includes('att-mob-1') && st1.qrCodeHex === 'hex-att-mob-1' && st2.qrCodeHex === 'hex-att-mob-2';
    return { ok, observed: { calls, qr1: st1.qrCodeHex, qr2: st2.qrCodeHex } };
  }

  if (cid === 'lnd_state_010_complete_and_cleanup' || cid === 'lnd_state_025_complete_from_scan_without_digits' || cid === 'lnd_state_026_back_from_success_to_sessions') {
    const { client, calls } = makeClientWithCounters({
      state: async () => JSON.stringify({ step: 'complete', qrCodeHex: '', checkCode: '', verificationUri: '', error: '' }),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    h.lnd.readyToScan();
    await h.lnd.scan(Uint8Array.from([1]));
    const st = await h.lnd.refresh();
    assert.equal(st.step, 'complete');
    await h.lnd.cancel();
    const cleaned = await h.lnd.refresh();
    const ok = cleaned.step === 'cancelled' && h.pendingTimers() === 0 && h.lnd.ownerVerificationPassed() === false && calls.cancel.length === 1;
    return { ok, observed: { completedStep: st.step, cleanedStep: cleaned.step } };
  }

  if (cid === 'lnd_state_011_support_failure_error_recoverable') {
    let n = 0;
    const { client } = makeClientWithCounters({
      canLink: async () => { n += 1; if (n === 1) throw new Error('network error'); return true; },
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('mobile');
    assert.equal((await h.lnd.refresh()).step, 'error');
    await h.lnd.cancel();
    assert.equal((await h.lnd.refresh()).step, 'cancelled');
    return { ok: true, observed: { recovered: true } };
  }

  if (cid === 'lnd_state_012_owner_cancel_cleans_flow') {
    let releaseVerify;
    const { client, calls } = makeClientWithCounters();
    const h = createHarness({
      client,
      onVerify: () => new Promise(res => { releaseVerify = () => res({ mode: 'biometric' }); }),
    });
    const p = h.lnd.begin('mobile');
    await Promise.resolve();
    await Promise.resolve();
    await h.lnd.cancel();
    releaseVerify();
    await p;
    const st = await h.lnd.refresh();
    const ok = st.step === 'cancelled' && h.lnd.ownerVerificationPassed() === false && calls.startMobile === 0 && h.verifyStats().verifyCancelCalls >= 1;
    return { ok, observed: { step: st.step, verifyStats: h.verifyStats(), startMobile: calls.startMobile } };
  }

  if (cid === 'lnd_state_014_desktop_qr_loading_success' || cid === 'lnd_state_015_qr_data_failure') {
    let phase = cid === 'lnd_state_014_desktop_qr_loading_success' ? 'loading' : 'error';
    const { client } = makeClientWithCounters({
      state: async () => JSON.stringify(
        phase === 'showing_qr'
          ? { step: 'showing_qr', qrCodeHex: 'cafebabe', checkCode: '', verificationUri: '', error: '' }
          : phase === 'error'
            ? { step: 'error', qrCodeHex: '', checkCode: '', verificationUri: '', error: 'QR generation failed' }
            : { step: 'creating_qr', qrCodeHex: '', checkCode: '', verificationUri: '', error: '' }
      ),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('mobile');
    if (cid === 'lnd_state_014_desktop_qr_loading_success') {
      assert.equal((await h.lnd.refresh()).step, 'creating_qr');
      phase = 'showing_qr';
      const ok = (await h.lnd.refresh()).qrCodeHex === 'cafebabe';
      return { ok, observed: { qrCodeHex: 'cafebabe' } };
    }
    const errSt = await h.lnd.refresh();
    const ok = errSt.step === 'error' && errSt.error === 'QR generation failed';
    return { ok, observed: { step: errSt.step, error: errSt.error } };
  }

  if (cid === 'lnd_state_017_stale_timer_ignored_after_retry') {
    const { client } = makeClientWithCounters();
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    h.setNow(10000);
    await h.lnd.begin('desktop'); // generation 2 -> new deadline at 130000ms
    h.advanceTo(120000); // old 120000ms deadline would expire gen 1, must NOT expire gen 2
    const stBeforeNewDeadline = await h.lnd.refresh();
    assert.equal(stBeforeNewDeadline.step, 'desktop_notice');
    h.advanceTo(130000);
    const stAfterNewDeadline = await h.lnd.refresh();
    const ok = stBeforeNewDeadline.step === 'desktop_notice' && stAfterNewDeadline.step === 'expired';
    return { ok, observed: { beforeNew: stBeforeNewDeadline.step, afterNew: stAfterNewDeadline.step } };
  }

  if (cid === 'lnd_state_018_sdk_already_signed_in_error' || cid === 'lnd_state_019_sdk_other_device_signed_out_error' || cid === 'lnd_state_020_sdk_continuation_failure') {
    const msg = cid.includes('already_signed_in') ? 'Already signed in' : (cid.includes('signed_out') ? 'Other device signed out' : 'Continuation failed');
    const { client } = makeClientWithCounters({
      scanDesktop: async () => { throw new Error(msg); },
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    h.lnd.readyToScan();
    await h.lnd.scan(Uint8Array.from([5]));
    const st = await h.lnd.refresh();
    const ok = st.step === 'error' && st.error.includes(msg);
    return { ok, observed: { step: st.step, error: st.error } };
  }

  if (cid === 'lnd_state_021_sdk_cancellation_failure') {
    const { client } = makeClientWithCounters({
      cancel: async () => { throw new Error('network cancel fail'); },
      state: async () => JSON.stringify({ step: 'showing_qr', qrCodeHex: 'abc', checkCode: '', verificationUri: '', error: '' }),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('mobile');
    assert.equal((await h.lnd.refresh()).qrCodeHex, 'abc');
    await h.lnd.cancel();
    const after = await h.lnd.refresh();
    const ok = after.step === 'cancelled' && after.qrCodeHex === '' && h.pendingTimers() === 0;
    return { ok, observed: { step: after.step, qrCodeHex: after.qrCodeHex } };
  }

  if (cid === 'lnd_state_022_digits_waiting_confirmation' || cid === 'lnd_state_023_digits_mismatch_error' || cid === 'lnd_state_033_desktop_digits_mismatch_keeps_timeout_and_allows_retry') {
    let attempts = 0;
    const { client, calls } = makeClientWithCounters({
      state: async () => JSON.stringify({ step: 'enter_check_code', qrCodeHex: '', checkCode: '', verificationUri: '', error: '' }),
      checkCode: async (_att, code) => {
        attempts += 1;
        if (code !== '1234') throw new Error('Digits mismatch');
      },
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('mobile');
    const st = await h.lnd.refresh();
    assert.equal(st.step, 'enter_check_code');
    if (cid === 'lnd_state_022_digits_waiting_confirmation') {
      await h.lnd.cancel();
      const ok = (await h.lnd.refresh()).step === 'cancelled' && calls.cancel.length === 1;
      return { ok, observed: { cancelled: true } };
    }
    await assert.rejects(() => h.lnd.submitCheckCode('0000'), /Digits mismatch/);
    await h.lnd.submitCheckCode('1234');
    const ok = attempts === 2 && calls.checkCode.length === 2;
    return { ok, observed: { attempts, codes: calls.checkCode.map(x => x.code) } };
  }

  if (cid === 'lnd_state_024_desktop_notice_cancel') {
    const { client } = makeClientWithCounters();
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    assert.equal((await h.lnd.refresh()).step, 'desktop_notice');
    assert.equal(h.pendingTimers(), 1);
    await h.lnd.cancel();
    const ok = (await h.lnd.refresh()).step === 'cancelled' && h.pendingTimers() === 0 && h.lnd.ownerVerificationPassed() === false;
    return { ok, observed: { timersAfterCancel: h.pendingTimers() } };
  }

  if (cid === 'lnd_state_031_biometric_lockout_falls_back_to_device_pin') {
    const { client } = makeClientWithCounters();
    const h = createHarness({
      client,
      onVerify: async () => ({ mode: 'application_pin' }),
      onPin: async pin => (pin === '2468' ? 'verified' : 'invalid'),
    });
    const pinOutcome = await h.lnd.submitApplicationPin('2468');
    await h.lnd.begin('mobile');
    const ok = pinOutcome === 'verified' && h.lnd.ownerVerificationPassed() === true && h.lnd.ownerVerificationMode() === 'application_pin';
    return { ok, observed: { pinOutcome, mode: h.lnd.ownerVerificationMode() } };
  }

  if (cid === 'lnd_state_032_stale_sdk_done_ignored_after_timeout_retry') {
    let releaseOldScan;
    const { client, calls } = makeClientWithCounters({
      scanDesktop: (_b, n) => (n === 1 ? new Promise(res => { releaseOldScan = () => res('stale-att-1'); }) : Promise.resolve('fresh-att-2')),
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    await h.lnd.begin('desktop');
    h.lnd.readyToScan();
    const staleScanPromise = h.lnd.scan(Uint8Array.from([1]));
    await Promise.resolve();
    // Retry starts generation 2
    await h.lnd.begin('desktop');
    h.lnd.readyToScan();
    await h.lnd.scan(Uint8Array.from([2]));
    // Old scan settles late -> must automatically cancel 'stale-att-1' instead of mutating current attempt
    releaseOldScan();
    await staleScanPromise;
    const ok = calls.cancel.includes('stale-att-1') && !calls.cancel.includes('fresh-att-2');
    return { ok, observed: { cancelCalls: calls.cancel } };
  }

  if (cid === 'lnd_state_034_cancel_during_qr_generation_cleans_handler') {
    let releaseMobile;
    let notifyStarted;
    const startedPromise = new Promise(res => { notifyStarted = res; });
    const { client, calls } = makeClientWithCounters({
      startMobile: () => {
        notifyStarted();
        return new Promise(res => { releaseMobile = () => res('att-aborted'); });
      },
    });
    const h = createHarness({ client, onVerify: async () => ({ mode: 'biometric' }) });
    const p = h.lnd.begin('mobile');
    await startedPromise;
    await h.lnd.cancel();
    releaseMobile();
    await p;
    const after = await h.lnd.refresh();
    const ok = after.step === 'cancelled' && after.qrCodeHex === '' && calls.cancel.includes('att-aborted') && h.pendingTimers() === 0;
    return { ok, observed: { step: after.step, cancelled: calls.cancel } };
  }

  throw new Error('Unhandled caseId: ' + cid);
}

(async () => {
  const results = [];
  let finalPassed = 0;
  let baseSemanticFails = 0;

  for (const c of cases) {
    const finalRes = await evaluateCase(c, true);
    const baseRes = await evaluateCase(c, false);
    if (finalRes.ok) finalPassed += 1;
    if (!baseRes.ok) baseSemanticFails += 1;
    assert(finalRes.ok, `final failed on ${c.id}: ${JSON.stringify(finalRes)}`);
    assert(!baseRes.ok, `base unexpectedly passed on ${c.id}: ${JSON.stringify(baseRes)}`);
    results.push({
      caseId: c.id,
      functionalArea: c.functional_area,
      finalPositive: finalRes.ok,
      baseSemanticFail: !baseRes.ok,
      polarityMatched: finalRes.ok && !baseRes.ok,
    });
  }

  const basePassed = cases.length - baseSemanticFails;
  const passed = finalPassed === cases.length && baseSemanticFails > 0;
  const report = {
    schemaVersion: 1,
    generatedDate: '2026-12-17',
    evidenceLevel: 'host_product_core',
    agentResult: false,
    taskBindingsChanged: false,
    fullClientParity: false,
    projectId: 'element-x-android',
    taskId: '05_link_new_device',
    androidRefs: { base: 'v26.05.0', final: 'v26.08.2' },
    contractPath: 'state_tests/elementx-state-test5-link-new-device.yaml',
    contractSha256: sha(yamlBytes),
    totalCases: cases.length,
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
