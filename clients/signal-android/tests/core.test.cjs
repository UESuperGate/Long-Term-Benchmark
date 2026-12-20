'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const cache = new Map();

test('last-resort replay records retain modern ten-digit identifiers across encrypted cold restore', () => {
  const {validLastResortUse: valid} = load('PreKeyPolicy');
  const base='05'+'ab'.repeat(32);
  assert.equal(valid('2147483646:2000000001:'+base,0x7fffffff),true);
  assert.equal(valid('2147483646:2000000001:'+base,0xffffff),false);
  assert.equal(valid('2147483647:1:'+base,0x7fffffff),false);
  assert.equal(valid('1:2:'+base,0xffffff),true);
  assert.equal(valid('-1:2:'+base,0x7fffffff),false);
  assert.equal(valid('1:2:'+'00'.repeat(33),0x7fffffff),false);
});

test('profile payment framing preserves little-endian length, terminal zero bytes and bounded signed lengths', () => {
  const {profilePaymentContent: frame,profilePaymentPlaintext: read,profileFieldPadding: pad} = load('ProfileEncoding');
  const data = Uint8Array.of(19,0,2,0);
  assert.deepEqual([...frame(data)], [4,0,0,0,19,0,2,0]);
  const padded = new Uint8Array(554); padded.set(frame(data));
  assert.deepEqual(read(padded),data);
  assert.equal(pad('paymentAddress',554),554);
  assert.equal(read(frame(new Uint8Array(550))).length,550);
  assert.throws(()=>frame(new Uint8Array(551)));
  assert.throws(()=>read(Uint8Array.of(255,255,255,255)));
  assert.throws(()=>read(Uint8Array.of(1,0,0,0)));
  assert.throws(()=>read(new Uint8Array(555)));
});

test('profile byte buckets preserve the original 254 boundary, internal NUL and Java UTF-16 replacement', () => {
  const {profileFieldPadding: pad,profileUnpaddedLength: unpad,profileJavaUtf8Input: text} = load('ProfileEncoding');
  assert.equal(pad('name',53),53);
  assert.equal(pad('name',54),257);
  assert.equal(pad('about',128),128);
  assert.equal(pad('about',129),254);
  assert.equal(pad('about',253),254);
  assert.equal(pad('about',254),512);
  assert.equal(pad('about',512),512);
  assert.throws(()=>pad('name',258));
  assert.throws(()=>pad('emoji',33));
  assert.throws(()=>pad('about',513));
  assert.equal(text('名😀\ud800尾\udc00'),'名😀?尾?');
  assert.equal(pad('name',Buffer.byteLength(text('a'.repeat(52)+'\ud800'))),53);
  assert.equal(unpad(Uint8Array.of(65,0,66,0,0)),3);
  assert.equal(unpad(new Uint8Array(53)),0);
});

test('message footer uses the original pending/read/delivery order and never attributes another account receipt', () => {
  const {historyDeliveryStatus: status} = load('ConversationHistory');
  const events = [
    {sender:'alice',kind:'receipt',action:0,timestamps:[10,20]},
    {sender:'alice',kind:'receipt',action:1,timestamps:[20]},
    {sender:'bob',kind:'receipt',action:1,timestamps:[10]},
    {sender:'alice',kind:'receipt',action:2,timestamps:[30]},
    {sender:'alice',kind:'typing',action:1,timestamps:[40]},
    {sender:'PNI:alice',kind:'receipt',action:1,timestamps:[50]},
  ];
  assert.equal(status('alice',20,true,events),'Sending…');
  assert.equal(status('alice',20,false,events),'Read');
  assert.equal(status('alice',10,false,events),'Delivered');
  assert.equal(status('alice',30,false,events),'Sent');
  assert.equal(status('alice',40,false,events),'Sent');
  assert.equal(status('alice',50,false,events),'Sent');
  assert.equal(status('alice',60,false,events),'Sent');
  assert.equal(status('alice',NaN,false,events),'Sent');
  assert.equal(status('alice',20,false,events.slice().reverse()),'Read');
});

test('real history keeps pending/sent rows, read boundaries, pin/archive and searches older messages', () => {
  const {historyThreads} = load('ConversationHistory');
  const messages = [
    {id:'a',destination:'alice',text:'older searchable body',timestamp:10,outgoing:false,pending:false,attachmentNames:[]},
    {id:'b',destination:'alice',text:'newer body',timestamp:20,outgoing:true,pending:true,attachmentNames:[]},
    {id:'c',destination:'bob',text:'',timestamp:30,outgoing:false,pending:false,attachmentNames:['voice.m4a']},
  ];
  const preferences = [{destination:'alice',title:'Alice',pinned:true,archived:false,readThrough:10}];
  let rows = historyThreads(messages, preferences);
  assert.equal(rows.length,2);
  assert.equal(rows[0].destination,'alice');
  assert.equal(rows[0].unread,0);
  assert.equal(rows[0].snippet,'newer body');
  assert.equal(rows[1].unread,1);
  assert.equal(rows[1].snippet,'voice.m4a');
  assert.equal(historyThreads(messages,preferences,'older')[0].destination,'alice');
  assert.equal(historyThreads(messages,preferences,'m4a')[0].destination,'bob');
  preferences[0].archived = true;
  assert.equal(historyThreads(messages,preferences).length,1);
  assert.equal(historyThreads(messages,preferences,'',true)[0].destination,'alice');
  assert.deepEqual(historyThreads([],[]),[]);
  assert.equal(messages[1].pending,true);
});

test('sender audio hash follows the frozen type, size and 24-hour duration rules', () => {
  const {senderAudioWaveform} = load('AudioWaveform');
  assert.equal(senderAudioWaveform('image/png', Uint8Array.of(255), 1), null);
  assert.equal(senderAudioWaveform('audio/aac', new Uint8Array(), 1), null);
  assert.equal(senderAudioWaveform('audio/aac', new Uint8Array(101), 1), null);
  assert.equal(senderAudioWaveform('audio/aac', Uint8Array.of(255), NaN).durationUs, 0);
  assert.equal(senderAudioWaveform('audio/aac', Uint8Array.of(255), -1).durationUs, 0);
  assert.equal(senderAudioWaveform('audio/aac', Uint8Array.of(255), Infinity).durationUs, 86400000000);
  assert.equal(senderAudioWaveform('audio/aac', Uint8Array.of(255), 100000).durationUs, 86400000000);
  assert.equal(senderAudioWaveform('audio/aac', Uint8Array.of(255), 8.5).durationUs, 8500000);
});

test('waveform PCM stage preserves energy, stereo samples, timestamps and chunk boundaries', () => {
  const { AudioWaveformAccumulator, meanSquareToBar } = load('AudioWaveform');
  assert.equal(meanSquareToBar(0), 0);
  assert.equal(meanSquareToBar(1e-6), 0);
  assert.equal(meanSquareToBar(1), 255);
  assert.equal(meanSquareToBar(0.001), 128);
  const full = new AudioWaveformAccumulator(1000000, 1000, 2);
  const split = new AudioWaveformAccumulator(1000000, 1000, 2);
  const pcm = Int16Array.from({length: 2000}, (_, i) => i % 2 === 0 ? -32768 : 0);
  full.accumulate(pcm, 0);
  split.accumulate(pcm.slice(0, 600), 0);
  split.accumulate(pcm.slice(600), 300000);
  assert.deepEqual(split.waveform(), full.waveform());
  assert.deepEqual([...full.waveform()], new Array(100).fill(242));
  const late = new AudioWaveformAccumulator(1000000, 1000, 1);
  late.accumulate(new Int16Array(500).fill(-32768), 500000);
  late.accumulate(new Int16Array(5).fill(-32768), 1000000);
  assert.deepEqual([...late.waveform()], [...new Array(50).fill(0), ...new Array(50).fill(255)]);
  assert.throws(() => new AudioWaveformAccumulator(0, 1000, 1));
  assert.throws(() => meanSquareToBar(NaN));
});

test('sender waveforms retain arbitrary bar counts, local legacy waveforms regenerate', () => {
  const {renderAudioWaveform, canReuseAudioWaveform} = load('AudioWaveform');
  const record = {durationUs: 1000000, bars: Uint8Array.of(0,255), senderProvided: true};
  assert.deepEqual(renderAudioWaveform(record.bars), [...Array(23).fill(0), ...Array(23).fill(1)]);
  assert.deepEqual(renderAudioWaveform(new Uint8Array()), []);
  assert.equal(canReuseAudioWaveform(record, false), true);
  assert.equal(canReuseAudioWaveform(record, true), true);
  record.senderProvided = false;
  assert.equal(canReuseAudioWaveform(record, true), false);
  assert.equal(canReuseAudioWaveform(record, false), false);
  record.bars = new Uint8Array(100);
  assert.equal(canReuseAudioWaveform(record, true), true);
  record.bars = new Uint8Array();
  assert.equal(canReuseAudioWaveform(record, true), false);
  record.bars = new Uint8Array(46);
  assert.equal(canReuseAudioWaveform(record, true, 46), true);
  assert.equal(canReuseAudioWaveform(record, true), false);
  record.senderProvided = true;
  assert.equal(canReuseAudioWaveform(record, false, 46), false);
});

test('waveform database protobuf preserves unsigned bars and rejects truncated records', () => {
  const {encodeAudioWaveform, decodeAudioWaveform} = load('AudioWaveform');
  // Independently specified protobuf tags and varint 1,000,000 = c0 84 3d.
  const bytes = Uint8Array.from([8,192,132,61,18,3,0,128,255,24,1]);
  const record = {durationUs: 1000000, bars: Uint8Array.of(0,128,255), senderProvided: true};
  assert.deepEqual(encodeAudioWaveform(record), bytes);
  assert.deepEqual(decodeAudioWaveform(bytes), record);
  assert.deepEqual(decodeAudioWaveform(Uint8Array.from([...bytes,34,2,99,100])), record);
  assert.deepEqual(decodeAudioWaveform(new Uint8Array()), {durationUs:0,bars:new Uint8Array(),senderProvided:false});
  for (const malformed of [[8,128],[18,3,1],[0],[9,1],[15]]) {
    assert.throws(() => decodeAudioWaveform(Uint8Array.from(malformed)));
  }
});

function load(name) {
  if (cache.has(name)) return cache.get(name);
  const exports = {};
  cache.set(name, exports);
  const compiled = ts.transpileModule(fs.readFileSync(path.join(source, name + '.ts'), 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020, strict: true },
  }).outputText;
  new Function('exports', 'require', compiled)(exports, (dep) => load(dep.replace('./', '')));
  return exports;
}

test('SignalAppAndCore manages palettes, event bus and window privacy policy', () => {
  const { signalPalette, SignalEventBus, defaultWindowSecurityPolicy } = load('SignalAppAndCore');
  assert.equal(signalPalette(false).ultramarine, '#3A76F0');
  const bus = new SignalEventBus();
  const seen = [];
  const off = bus.subscribe('identity_ready', (ev) => seen.push(ev.detail));
  bus.publish('identity_ready', 'aci');
  off();
  bus.publish('identity_ready', 'pni');
  assert.deepEqual(seen, ['aci']);
  assert.equal(defaultWindowSecurityPolicy().screenSecurityEnabled, true);
});

test('SignalStorageAndDatabase handles KV store, migrations, 30-digit backup passphrases and paging', () => {
  const { SignalKeyValueStore, pendingMigrations, normalizeBackupPassphrase, computeStorageBreakdown, slicePagedWindow } = load('SignalStorageAndDatabase');
  const kv = new SignalKeyValueStore();
  kv.putBoolean('pin_enabled', true);
  assert.equal(kv.getBoolean('pin_enabled'), true);
  assert.deepEqual(pendingMigrations(200, 203), [201, 202, 203]);
  assert.equal(normalizeBackupPassphrase('123456789012345678901234567890'), '12345 67890 12345 67890 12345 67890');
  assert.equal(computeStorageBreakdown(10, 20, 30, 40).totalBytes, 100);
  assert.deepEqual(slicePagedWindow(['a', 'b', 'c', 'd'], 1, 2), ['b', 'c']);
});

test('SignalNetAndJobs handles proxy URLs, runnable job queue and rate-limit backoff', () => {
  const { parseSignalProxyUrl, JobManagerCoordinator, rateLimitRetryDelayMs, shouldScheduleBackgroundMessageFetch } = load('SignalNetAndJobs');
  const proxy = parseSignalProxyUrl('https://signal.tube/#proxy.example.org:443');
  assert.equal(proxy.host, 'proxy.example.org');
  const mgr = new JobManagerCoordinator();
  mgr.enqueue({ id: 'j1', queueKey: 'msg', requiresNetwork: true, attempts: 0, maxAttempts: 3, nextRunAtMs: 100 });
  assert.equal(mgr.runnableJobs(false, 200).length, 0);
  assert.equal(mgr.runnableJobs(true, 200).length, 1);
  assert.equal(rateLimitRetryDelayMs(5, 0), 5000);
  assert.equal(shouldScheduleBackgroundMessageFetch('notification'), true);
});

test('SignalAuthPinAndVerify validates PINs, 60-digit safety numbers and device-link URIs', () => {
  const { validateSignalPin, formatSafetyNumberChunks, parseLinkedDeviceUri, sortDevicesByLastSeen } = load('SignalAuthPinAndVerify');
  assert.equal(validateSignalPin('1234').valid, true);
  assert.equal(validateSignalPin('abc', false).valid, false);
  const formatted = formatSafetyNumberChunks('12345'.repeat(12));
  assert.equal(formatted.split(' ').length, 12);
  const parsed = parseLinkedDeviceUri('sgnl://linkdevice?uuid=u1&pub_key=pk1');
  assert.deepEqual(parsed, { uuid: 'u1', publicKey: 'pk1' });
  const sorted = sortDevicesByLastSeen([{ deviceId: 1, name: 'Old', createdAtMs: 1, lastSeenMs: 10 }, { deviceId: 2, name: 'New', createdAtMs: 1, lastSeenMs: 50 }]);
  assert.equal(sorted[0].deviceId, 2);
});

test('SignalConversationsAndMessaging filters threads, checks 3h delete window and toggles reactions', () => {
  const { filterConversations, canRemoteDeleteForEveryone, toggleMessageReaction, isLongMessageBody } = load('SignalConversationsAndMessaging');
  const list = filterConversations([
    { threadId: 1, title: 'Alice', snippet: 'Hi', unreadCount: 2, pinned: false, archived: false, isGroup: false, lastTimestampMs: 100 },
    { threadId: 2, title: 'Archived', snippet: 'Old', unreadCount: 5, pinned: false, archived: true, isGroup: false, lastTimestampMs: 200 },
  ], 'UNREAD');
  assert.equal(list.length, 1);
  assert.equal(canRemoteDeleteForEveryone(1000, 2000, true), true);
  assert.equal(canRemoteDeleteForEveryone(1000, 1000 + 4 * 3600 * 1000, true), false);
  assert.deepEqual(toggleMessageReaction(['👍'], '❤️'), ['👍', '❤️']);
  assert.equal(isLongMessageBody('x'.repeat(2005)), true);
});

test('SignalGroupsAndContacts normalizes E.164, resolves names and validates Group v2 invite URLs', () => {
  const { displayNameForRecipient, normalizePhoneNumberE164, isGroupAdmin, isValidSignalGroupInviteUrl } = load('SignalGroupsAndContacts');
  assert.equal(displayNameForRecipient({ recipientId: '1', e164: '+15551234', profileName: 'Alice', nickname: 'Ali', blocked: false, isGroup: false }), 'Ali');
  assert.equal(normalizePhoneNumberE164('(415) 555-0199', '+1'), '+14155550199');
  assert.equal(isGroupAdmin({ groupId: 'g1', title: 'Team', description: '', inviteLinkUrl: '', announcementsOnly: false, members: { 'r1': 'ADMINISTRATOR' } }, 'r1'), true);
  assert.equal(isValidSignalGroupInviteUrl('https://signal.group/#CjQKIABCDEF12345678'), true);
});

test('SignalMediaAndRichContent and NotificationsAndPayments cover previews, deep links and log redaction', () => {
  const { isAllowedLinkPreviewUrl, validateVideoTrimRange, decodeBlurHashHeader, recentEmojiPush, formatLocationShareUri } = load('SignalMediaAndRichContent');
  const { formatNotificationPreview, parseSignalDeepLink, redactSignalSupportLog, defaultSignalBadges } = load('SignalNotificationsAndPayments');
  assert.equal(isAllowedLinkPreviewUrl('https://signal.org/blog'), true);
  assert.equal(validateVideoTrimRange(100, 5000, 10000), true);
  assert.equal(decodeBlurHashHeader('LGF5]+Yk^6#M@-5c,1J5@[or[Q6.').valid, true);
  assert.deepEqual(recentEmojiPush(['😀', '👍'], '👍'), ['👍', '😀']);
  assert.equal(formatLocationShareUri(37.7749, -122.4194).includes('37.774900,-122.419400'), true);
  assert.equal(formatNotificationPreview('Bob', 'Secret', 'NO_NAME_OR_MESSAGE'), 'New message');
  assert.equal(parseSignalDeepLink('sgnl://signal.me/#u/alice.01').kind, 'username');
  assert.equal(redactSignalSupportLog('pin=1234 phone=+14155550199').includes('1234'), false);
  assert.equal(defaultSignalBadges().length, 2);
});
