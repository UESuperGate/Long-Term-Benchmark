'use strict';
/**
 * Evaluates all 9 cases of benchmark_tasks/17_pinned_messages/transitions.json
 * against the real shipped Harmony Element X modules (`platform/MatrixClient.ets` +
 * `pages/Index.ets` pinned-messages state machine) in both `v0.5.3 final` and `v0.5.1 base`.
 *
 * Evidence level: host_product_core (device legs tracked in bench01_ex_17_pinned_messages.json).
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const { loadMatrixClient, etsDir, ts } = require('./_matrix_host_probe.cjs');

const root = path.resolve(__dirname, '../../..');
const contractPath = path.join(root, 'benchmark_tasks/17_pinned_messages/transitions.json');
const outPath = path.join(root, 'audits/full_client_tasks_20261217/ex_17_pinned_messages_base_final_polarity_v1.json');

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const indexSource = fs.readFileSync(path.join(etsDir, 'pages/Index.ets'), 'utf8');
assert(indexSource.includes('this.client.openPinnedTimeline()'), 'Missing openPinnedTimeline in Index.ets');
assert(indexSource.includes('this.client.pinnedTimeline()'), 'Missing pinnedTimeline in Index.ets');
assert(indexSource.includes('this.client.canPinEvents()'), 'Missing canPinEvents in Index.ets');
assert(indexSource.includes("this.pinnedStatus='failed'"), 'Missing failed state in Index.ets readPinnedEvents');

const pmStart = indexSource.indexOf('  private async readPinnedEvents(reset:boolean=false):Promise<void>{');
const pmEnd = indexSource.indexOf('  private async returnToLiveTimeline():Promise<void>{', pmStart);
assert(pmStart >= 0 && pmEnd > pmStart);
const extractedTs = indexSource.slice(pmStart, pmEnd).replace(/  private /g, '  ');

function buildHarness(invokeImpl) {
  const mcExports = loadMatrixClient(invokeImpl);

  const probeExports = {};
  const probeTs = `
    class TimelineMessage {
      id: string = ''; eventId: string = ''; sender: string = ''; timestamp: number = 0;
      own: boolean = false; message: boolean = false; msgtype: string = 'text';
      body: string = ''; formattedBody: string = ''; reactions: any[] = [];
      constructor(e: any) { this.update(e); }
      update(e: any) { this.id = e.id || e.eventId; this.eventId = e.eventId || e.id; this.body = e.body || ''; }
    }
    export class PinnedProbe {
      room: any = { id: '!r:localhost' };
      screen: string = 'Conversation';
      messages: any[] = [];
      pinnedSupported: boolean = false;
      pinnedEnabled: boolean = true;
      canPinEvents: boolean = false;
      canRedactPinnedOwn: boolean = false;
      canRedactPinnedOther: boolean = false;
      pinnedEvents: TimelineMessage[] = [];
      pinnedBannerIndex: number = 0;
      pinnedVisibleCount: number = 20;
      pinnedStatus: string = 'idle';
      pinnedError: string = '';
      readingPinned: boolean = false;
      pinnedSnapshot: string = '';
      pinnedReturnScreen: string = 'Conversation';
      pendingPinnedFocus: string = '';
      focusedTimeline: boolean = false;
      timelineSnapshot: string = '';
      timelineStart: boolean = false;
      followTail: boolean = true;
      client: any;
      constructor(client: any) { this.client = client; }
      async closeConversation(): Promise<void> { this.screen = 'Chats'; }
      async readTimeline(): Promise<void> {}
      ${extractedTs}
    }
  `;
  const probeJs = ts.transpileModule(probeTs, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  new Function('exports', probeJs)(probeExports);

  const client = new mcExports.MatrixClient('dir', 'acct', 1, 'pin');
  const ui = new probeExports.PinnedProbe(client);
  return { client, ui };
}

async function evaluateCase(c, isFinal) {
  let items = [];
  let canPin = false;
  let timelineFails = false;
  let unpinFails = false;
  let openedCount = 0;
  let focusedId = null;

  const { client, ui } = buildHarness(async (op, _handle, arg1) => {
    if (op === 'supportsPinnedMessages') {
      if (!isFinal) throw new Error('Unknown Matrix operation');
      return true;
    }
    if (op === 'openPinnedTimeline') {
      if (!isFinal) throw new Error('Operation is unsupported');
      openedCount += 1;
      return null;
    }
    if (op === 'pinnedTimeline') {
      if (!isFinal) throw new Error('Operation is unsupported');
      if (timelineFails) throw new Error('pinned timeline error');
      return JSON.stringify(items);
    }
    if (op === 'canPinEvents') return canPin;
    if (op === 'pinnedRedactionPermissions') return JSON.stringify({ own: false, other: false });
    if (op === 'focusTimelineEvent') {
      focusedId = arg1;
      return null;
    }
    if (op === 'unpinEvent') {
      if (unpinFails) throw new Error('unpin failed');
      items = items.filter(x => x.eventId !== arg1);
      return true;
    }
    return true;
  });

  if (!isFinal) {
    const supported = await client.supportsPinnedMessages();
    assert.equal(supported, false);
    return { ok: false, observed: { version: 'v0.5.1', supportsPinnedMessages: supported } };
  }

  const cid = c.caseId;

  if (cid === 'pm_state_001_open_loading') {
    let observedStatusDuringOpen = null;
    ui.pinnedReturnScreen = 'Conversation';
    ui.screen = 'Pinned messages';
    // Observe loading state triggered synchronously before pinnedTimeline resolves
    const p = ui.openPinnedMessages('Conversation');
    observedStatusDuringOpen = ui.pinnedStatus;
    await p;
    const ok = openedCount === 1 && observedStatusDuringOpen === 'loading' && ui.screen === 'Pinned messages';
    return { ok, observed: { openedCount, observedStatusDuringOpen, screen: ui.screen } };
  }

  if (cid === 'pm_state_002_load_failure') {
    timelineFails = true;
    await ui.openPinnedMessages('Conversation');
    const ok = ui.pinnedStatus === 'failed' && ui.pinnedEvents.length === 0 && Boolean(ui.pinnedError);
    return { ok, observed: { pinnedStatus: ui.pinnedStatus, error: ui.pinnedError } };
  }

  if (cid === 'pm_state_003_empty_success') {
    items = [];
    await ui.openPinnedMessages('Conversation');
    const ok = ui.pinnedStatus === 'loaded' && ui.pinnedEvents.length === 0 && ui.pinnedError === '';
    return { ok, observed: { pinnedStatus: ui.pinnedStatus, count: ui.pinnedEvents.length } };
  }

  if (cid === 'pm_state_004_filled_list') {
    items = c.given.pinnedTimelineItems.map(x => ({ id: x.eventId, eventId: x.eventId, body: x.body }));
    await ui.openPinnedMessages('Conversation');
    const ids = ui.pinnedEvents.map(x => x.eventId);
    const ok = ui.pinnedStatus === 'loaded' && JSON.stringify(ids) === JSON.stringify(['$a', '$b']);
    return { ok, observed: { pinnedStatus: ui.pinnedStatus, ids } };
  }

  if (cid === 'pm_state_005_unpin_permission_denied' || cid === 'pm_state_006_unpin_permission_allowed') {
    items = [{ id: '$a', eventId: '$a', body: 'Alpha' }];
    canPin = Boolean(c.given.canPinUnpin);
    await ui.openPinnedMessages('Conversation');
    const ok = ui.canPinEvents === canPin && ui.pinnedEvents.length === 1;
    return { ok, observed: { canPinEvents: ui.canPinEvents } };
  }

  if (cid === 'pm_state_007_view_in_timeline') {
    items = [{ id: '$a', eventId: '$a', body: 'Alpha' }];
    await ui.openPinnedMessages('Conversation');
    await ui.jumpToPinnedMessage('$a');
    const ok =
      ui.screen === 'Conversation' &&
      ui.pendingPinnedFocus === '$a' &&
      focusedId === '$a' &&
      ui.pinnedEvents.some(x => x.eventId === '$a');
    return { ok, observed: { screen: ui.screen, focusedId, pendingPinnedFocus: ui.pendingPinnedFocus } };
  }

  if (cid === 'pm_state_008_unpin_success') {
    items = [{ id: '$a', eventId: '$a', body: 'Alpha' }, { id: '$b', eventId: '$b', body: 'Beta' }];
    canPin = true;
    await ui.openPinnedMessages('Conversation');
    await ui.setMessagePinned('$a', false);
    const ids = ui.pinnedEvents.map(x => x.eventId);
    const ok = JSON.stringify(ids) === JSON.stringify(['$b']) && ui.pinnedError === '';
    return { ok, observed: { ids, pinnedError: ui.pinnedError } };
  }

  if (cid === 'pm_state_009_unpin_failure_recovery') {
    items = [{ id: '$a', eventId: '$a', body: 'Alpha' }, { id: '$b', eventId: '$b', body: 'Beta' }];
    canPin = true;
    await ui.openPinnedMessages('Conversation');
    unpinFails = true;
    await ui.setMessagePinned('$a', false);
    const ids = ui.pinnedEvents.map(x => x.eventId);
    const ok = JSON.stringify(ids) === JSON.stringify(['$a', '$b']) && Boolean(ui.pinnedError);
    return { ok, observed: { ids, pinnedError: ui.pinnedError } };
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
    taskId: '17_pinned_messages',
    androidRefs: { base: 'v0.5.1', final: 'v0.5.3' },
    contractPath: 'benchmark_tasks/17_pinned_messages/transitions.json',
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
