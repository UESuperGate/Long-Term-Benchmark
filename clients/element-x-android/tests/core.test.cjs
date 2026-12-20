'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const cache = new Map();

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

test('ElementCoreAndConfig manages feature flags, navigation stack and Matrix error classification', () => {
  const { ElementFeatureFlags, AppNavStateCoordinator, classifyMatrixAppError, defaultElementAppConfig } = load('ElementCoreAndConfig');
  const flags = new ElementFeatureFlags();
  assert.equal(flags.isEnabled('feature_polls'), true);
  flags.setEnabled('feature_threads', true);
  assert.equal(flags.isEnabled('feature_threads'), true);

  const nav = new AppNavStateCoordinator();
  nav.navigate('rooms');
  nav.navigate('timeline');
  assert.equal(nav.current(), 'timeline');
  assert.equal(nav.pop(), 'rooms');

  assert.equal(classifyMatrixAppError('HTTP 429 M_LIMIT_EXCEEDED').kind, 'rate_limit');
  assert.equal(classifyMatrixAppError('M_UNKNOWN_TOKEN').kind, 'auth');
  assert.equal(classifyMatrixAppError('Unable to decrypt megolm').kind, 'crypto');
  assert.equal(defaultElementAppConfig().applicationId, 'io.element.x.harmony.baseline');
});

test('ElementDesignAndUtils handles matrix.to deep links, relative time and user initials', () => {
  const { elementPalette, parseElementDeepLink, NetworkReachabilityMonitor, formatRelativeTimestamp, userInitials } = load('ElementDesignAndUtils');
  assert.equal(elementPalette(true).accentBrand, '#0DBD8B');
  const permalink = parseElementDeepLink('https://matrix.to/#/!room123:matrix.org/$evt456');
  assert.equal(permalink.kind, 'permalink');
  assert.equal(permalink.identifier, '!room123:matrix.org');
  assert.equal(permalink.eventId, '$evt456');
  assert.equal(parseElementDeepLink('https://matrix.to/#/@alice:matrix.org').kind, 'user');
  const net = new NetworkReachabilityMonitor();
  net.setOnline(false);
  assert.equal(net.isOnline(), false);
  assert.equal(formatRelativeTimestamp(1000, 121000), '2m ago');
  assert.equal(userInitials('Alice Bob', '@alice:matrix.org'), 'AB');
});

test('ElementCryptoAndStorage validates sessions, preferences, push store and cache cleaner', () => {
  const { defaultElementPreferences, PushStorageRegistry, planCacheClean, validateSessionDescriptor } = load('ElementCryptoAndStorage');
  assert.equal(defaultElementPreferences().richTextEditorEnabled, true);
  const push = new PushStorageRegistry();
  push.setPushKey('push-key-1');
  push.markUserRegistered('@alice:matrix.org');
  assert.equal(push.isRegistered('@alice:matrix.org'), true);
  assert.equal(planCacheClean(4096, 1024, true).freedBytes, 4096);
  assert.equal(validateSessionDescriptor({
    userId: '@alice:matrix.org', deviceId: 'DEV1', homeserverUrl: 'https://matrix.org',
    sessionPath: '/files/sess', hasPassphrase: true, schemaVersion: 1,
  }), true);
});

test('ElementAuthAndSecurity runs FTUE progression, PIN lock backoff and push troubleshooter', () => {
  const { nextFtueStep, PinLockScreenController, runNotificationTroubleshooter, buildMatrixToQrUrl } = load('ElementAuthAndSecurity');
  assert.equal(nextFtueStep({ welcomeCompleted: true, notificationsPrompted: false, analyticsPrompted: false, pinSetupCompleted: false }), 'notifications');
  const pin = new PinLockScreenController();
  assert.equal(pin.configurePin('1234'), true);
  assert.equal(pin.unlock('0000'), 'wrong_pin');
  assert.equal(pin.unlock('1234'), 'unlocked');
  for (let i = 0; i < 4; i++) assert.equal(pin.unlock('9999'), 'wrong_pin');
  assert.equal(pin.unlock('9999'), 'wiped_session');
  assert.equal(runNotificationTroubleshooter(true, true, true).passed, true);
  assert.equal(buildMatrixToQrUrl('@alice:matrix.org'), 'https://matrix.to/#/%40alice%3Amatrix.org');
});

test('ElementRoomsAndDirectory validates room creation, alias resolution and directory filtering', () => {
  const { validateCreateRoomInput, normalizeMatrixRoomAlias, filterRoomDirectory, filterMatrixUserSearch } = load('ElementRoomsAndDirectory');
  assert.equal(validateCreateRoomInput({ name: '', topic: '', isEncrypted: true, isDirect: false, visibility: 'private', invitedUserIds: [] }), 'Enter a room name');
  assert.equal(normalizeMatrixRoomAlias('general'), '#general:matrix.org');
  const filtered = filterRoomDirectory([
    { roomId: '!1:x', canonicalAlias: '#dev:x', name: 'Dev Room', topic: 'Code', numJoinedMembers: 10, worldReadable: true },
    { roomId: '!2:x', canonicalAlias: '#music:x', name: 'Music', topic: 'Songs', numJoinedMembers: 5, worldReadable: true },
  ], 'dev');
  assert.equal(filtered.length, 1);
  assert.deepEqual(filterMatrixUserSearch(['@alice:x', '@bob:x'], 'bob'), ['@bob:x']);
});

test('ElementMessagingAndMedia validates polls, uploads, mentions and timeline summaries', () => {
  const { validatePollDraft, validateMediaUpload, extractMatrixMentions, formatTimelineEventSummary } = load('ElementMessagingAndMedia');
  assert.equal(validatePollDraft({ question: 'Lunch?', kind: 'disclosed', options: [{ id: '1', text: 'Tacos', votes: 0 }], maxSelections: 1 }), 'Add at least two poll options');
  assert.equal(validateMediaUpload('image/png', 1024).allowed, true);
  assert.equal(validateMediaUpload('badmime', 1024).allowed, false);
  assert.deepEqual(extractMatrixMentions('Hey @alice:matrix.org and @bob:x.org!'), ['@alice:matrix.org', '@bob:x.org']);
  assert.equal(formatTimelineEventSummary('@alice:x', 'm.image', 'photo.jpg'), '@alice:x sent an image');
});
