'use strict';
/**
 * Evaluates all 13 cases of benchmark_projects/wordpress-android/migrations/02_unified_support/canonical/transitions.json
 * against the real shipped Harmony module `core/UnifiedSupportStore.ts` in `26.9 final` (`unifiedSupportEnabled: true`)
 * vs `26.8 base` (`unifiedSupportEnabled: false`).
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
const contractPath = path.join(root, 'benchmark_projects/wordpress-android/migrations/02_unified_support/canonical/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/wp_02_unified_support_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const exportsObj = {};
const compiled = ts.transpileModule(
  fs.readFileSync(path.join(coreDir, 'UnifiedSupportStore.ts'), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }
).outputText;
new Function('exports', compiled)(exportsObj);

const { UnifiedSupportController, renderSupportDetailAffordances } = exportsObj;

async function evaluateCase(c, enabled) {
  let loadCalls = 0;
  let replyCalls = 0;
  let sentMessages = [];
  let loadImpl = async () => [];
  let createBotImpl = async () => ({ conversationId: 1, botMessageId: 1, text: 'ok' });
  let replyImpl = async (_id, msg) => { sentMessages.push(msg); return []; };

  const service = {
    async loadConversations() { loadCalls += 1; return loadImpl(loadCalls); },
    async createBotConversation(botId, msg) { return createBotImpl(botId, msg); },
    async replyToConversation(id, msg) { replyCalls += 1; return replyImpl(id, msg, replyCalls); },
    async uploadEncryptedLogs() {},
    async createTempAttachments() {},
    async removeTempAttachments() {},
  };

  const ctrl = new UnifiedSupportController(enabled, service);
  if (!enabled) {
    await assert.rejects(() => ctrl.openGetHelp(), /disabled in 26\.8 baseline profile/);
    return { ok: false, observed: { unifiedSupportEnabled: false, reason: 'unified_support_26_9_gated_off_in_26_8' } };
  }

  const given = c.given || {};
  const cid = c.caseId;

  if (cid === 'us_state_001_list_success' || cid === 'us_state_011_list_empty_state') {
    loadImpl = async () => given.serviceConversations;
    const st = await ctrl.openGetHelp();
    const ok =
      st.surface === 'unified_support' &&
      st.entryLabel === 'get_help' &&
      st.loading === false &&
      st.error === null &&
      (cid === 'us_state_001_list_success'
        ? (st.rows.length === 2 && st.rows[0].presentation === 'bot' && st.rows[1].presentation === 'ticket' && st.rows[1].status === 'open')
        : (st.emptyState === true && st.rows.length === 0));
    return { ok, observed: { rows: st.rows, emptyState: st.emptyState } };
  }

  if (cid === 'us_state_002_list_failure') {
    loadImpl = async () => { throw new Error('network_error'); };
    const st = await ctrl.openGetHelp();
    const ok = st.loading === false && st.error === 'general' && st.emptyState === false && st.rows.length === 0;
    return { ok, observed: { error: st.error, emptyState: st.emptyState } };
  }

  if (cid === 'us_state_003_list_retry') {
    loadImpl = async n => {
      if (n === 1) throw new Error('network_error');
      return given.serviceOutcome[1].conversations;
    };
    const f = await ctrl.openGetHelp();
    assert.equal(f.error, 'general');
    const st = await ctrl.retryConversations();
    const ok = loadCalls === 2 && st.error === null && st.rows.length === 1 && st.rows[0].id === 3 && st.rows[0].presentation === 'bot';
    return { ok, observed: { loadCalls, rows: st.rows } };
  }

  if (cid === 'us_state_004_new_bot_success') {
    ctrl.seedState({ draft: given.draft });
    createBotImpl = async () => given.serviceReply;
    const st = await ctrl.createBotConversationAndSend();
    const ok =
      st.selectedConversation.id === 44 &&
      st.selectedConversation.messages.length === 2 &&
      st.selectedConversation.messages[0].text === 'How do I publish?' &&
      st.selectedConversation.messages[1].text === 'Here is how.' &&
      st.rows[0].id === 44 &&
      st.draft === '' &&
      st.sending === false;
    return { ok, observed: { id: st.selectedConversation.id, firstRow: st.rows[0].id } };
  }

  if (cid === 'us_state_005_reply_success') {
    ctrl.seedState({
      selectedConversationId: given.conversation.id,
      selectedMessages: given.conversation.messages,
      draft: given.draft,
      attachments: given.attachments,
      includeAppLogs: given.includeAppLogs,
    });
    replyImpl = async () => given.serviceReplyMessages;
    const st = await ctrl.sendReply();
    const effectNames = st.effects.map(e => e.name);
    const ok =
      JSON.stringify(st.selectedMessages) === JSON.stringify([10, 11, 12]) &&
      st.draft === '' &&
      st.attachments.length === 0 &&
      st.includeAppLogs === false &&
      st.sending === false &&
      effectNames.includes('uploadEncryptedLogs') &&
      effectNames.includes('createTempAttachments') &&
      effectNames.includes('removeTempAttachments');
    return { ok, observed: { messages: st.selectedMessages, effectNames } };
  }

  if (cid === 'us_state_006_offline_reply') {
    ctrl.setOnline(false);
    ctrl.seedState({
      selectedConversationId: given.conversation.id,
      selectedMessages: given.conversation.messages,
      draft: given.draft,
    });
    const st = await ctrl.sendReply();
    const ok =
      replyCalls === 0 &&
      JSON.stringify(st.selectedMessages) === JSON.stringify([20]) &&
      st.draft === 'Still there?' &&
      st.error === 'offline' &&
      st.sending === false;
    return { ok, observed: { replyCalls, error: st.error, draft: st.draft } };
  }

  if (cid === 'us_state_007_reply_failure' || cid === 'us_state_013_reply_preserves_newer_draft') {
    let releaseReply;
    const heldPromise = new Promise((_, rej) => { releaseReply = () => rej(new Error('error')); });
    replyImpl = () => heldPromise;
    ctrl.seedState({
      selectedConversationId: given.conversation.id,
      selectedMessages: given.conversation.messages,
      draft: given.draft,
      attachments: given.attachments || [],
    });
    const p = ctrl.sendReply();
    await Promise.resolve();
    const mid = ctrl.state();
    assert.equal(mid.draft, '');
    assert.deepEqual(mid.selectedMessages, [given.conversation.messages[0], 'optimistic']);
    if (given.newerDraftWhilePending) {
      ctrl.setDraft(given.newerDraftWhilePending);
    }
    releaseReply();
    const st = await p;
    const expectedDraft = cid === 'us_state_013_reply_preserves_newer_draft' ? 'Newer text' : 'Retry me';
    const ok =
      st.draft === expectedDraft &&
      JSON.stringify(st.selectedMessages) === JSON.stringify(given.conversation.messages) &&
      st.error === 'general' &&
      st.sending === false &&
      (cid !== 'us_state_007_reply_failure' || st.effects.some(e => e.name === 'removeTempAttachments'));
    return { ok, observed: { draft: st.draft, messages: st.selectedMessages, error: st.error } };
  }

  if (cid === 'us_state_008_concurrent_guard') {
    let releaseFirst;
    replyImpl = (_id, msg) => {
      sentMessages.push(msg);
      return new Promise(res => { releaseFirst = () => res([1]); });
    };
    ctrl.seedState({ selectedConversationId: given.conversation.id, selectedMessages: [] });
    ctrl.setDraft('first');
    const p1 = ctrl.sendReply();
    assert.equal(ctrl.state().sending, true);
    ctrl.setDraft('second');
    await ctrl.sendReply();
    assert.equal(replyCalls, 1);
    releaseFirst();
    await p1;
    const ok = JSON.stringify(sentMessages) === JSON.stringify(['first']) && replyCalls === 1;
    return { ok, observed: { replyCalls, sentMessages } };
  }

  if (cid === 'us_state_009_draft_lifecycle') {
    ctrl.seedState({
      selectedConversationId: given.selectedConversationId,
      draft: given.replyForm.message,
      attachments: given.replyForm.attachments,
      includeAppLogs: given.replyForm.includeAppLogs,
      sheetVisible: given.replyForm.sheetVisible,
    });
    const afterRecreate = ctrl.onConversationOpened(9);
    assert.equal(afterRecreate.draft, 'draft-a');
    assert.equal(afterRecreate.sheetVisible, true);
    const afterSwitch = ctrl.onConversationOpened(10);
    const ok =
      afterSwitch.selectedConversationId === 10 &&
      afterSwitch.draft === '' &&
      afterSwitch.attachments.length === 0 &&
      afterSwitch.includeAppLogs === false &&
      afterSwitch.sheetVisible === false;
    return { ok, observed: { afterRecreateId: afterRecreate.selectedConversationId, afterSwitchId: afterSwitch.selectedConversationId } };
  }

  if (cid === 'us_state_010_detail_affordances') {
    const aff = renderSupportDetailAffordances(given.conversations);
    const ok = JSON.stringify(aff) === JSON.stringify(c.expected.affordances);
    return { ok, observed: { aff } };
  }

  if (cid === 'us_state_012_bot_reply_failure_rollback') {
    ctrl.seedState({ draft: given.draft });
    createBotImpl = async () => { throw new Error('bot_fail'); };
    const st = await ctrl.createBotConversationAndSend();
    const ok =
      st.selectedConversationId === 0 &&
      st.selectedMessages.length === 0 &&
      st.rows.length === 0 &&
      st.draft === 'How do I upgrade?' &&
      st.error === 'general' &&
      st.sending === false;
    return { ok, observed: { draft: st.draft, error: st.error, rows: st.rows.length } };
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
    taskId: '02_unified_support',
    androidRefs: { base: '26.8', final: '26.9' },
    contractPath: 'benchmark_projects/wordpress-android/migrations/02_unified_support/canonical/transitions.json',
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
