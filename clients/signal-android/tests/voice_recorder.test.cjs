const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const ts = require(path.join(process.env.DEVECO_STUDIO || 'C:/Program Files/Huawei/DevEco Studio',
  'tools/hvigor/hvigor/node_modules/typescript'));

// Explicit platform doubles: these exercise lifecycle/privacy/transaction
// boundaries, not microphone hardware or the native AAC encoder.
function fixture(options = {}) {
  const events = [];
  const open = new Set();
  const named = new Set();
  const recorders = [];
  let sequence = 0;
  const platform = {
    '@kit.AbilityKit': { abilityAccessCtrl: { createAtManager: () => ({
      async requestPermissionsFromUser() {
        events.push('permission');
        if (options.permission) return options.permission;
        return { authResults: [options.denied ? -1 : 0] };
      },
    }) } },
    '@ohos.file.fs': { default: {
      OpenMode: { READ_WRITE: 2, CREATE: 64, TRUNC: 512 },
      accessSync: (name) => named.has(name),
      openSync(name) { named.add(name); open.add(++sequence); events.push('open'); return { fd: sequence }; },
      unlinkSync(name) { assert.ok(named.delete(name)); events.push('unlink'); },
      closeSync(fd) { assert.ok(open.delete(fd)); events.push('close'); },
      statSync(fd) { assert.ok(open.has(fd)); return { size: options.empty ? 0 : 128 }; },
    } },
    '@ohos.security.cryptoFramework': { default: {
      createRandom: () => ({ async generateRandom() { return { data: Uint8Array.of(1, 2, 3) }; } }),
    } },
    '@ohos.util': { default: { Base64Helper: class { encodeToStringSync() { return 'random-name'; } } } },
    '@ohos.multimedia.media': { default: {
      AudioSourceType: { AUDIO_SOURCE_TYPE_MIC: 1 },
      CodecMimeType: { AUDIO_AAC: 'audio/mp4a-latm' },
      ContainerFormatType: { CFT_AAC: 'aac' },
      async createAVRecorder() {
        const recorder = {
          on(name, handler) { assert.equal(name, 'error'); this.error = handler; },
          async prepare(config) {
            assert.equal(named.size, 0, 'No named plaintext when native recorder receives the FD');
            assert.ok(open.has(Number(config.url.slice(5))));
            assert.deepEqual(config.profile, { audioBitrate: 32000, audioChannels: 1,
              audioCodec: 'audio/mp4a-latm', audioSampleRate: 44100, fileFormat: 'aac' });
            events.push('prepare');
          },
          async start() { events.push('start'); if (options.startError) throw new Error('encoder failed'); },
          async stop() { events.push('stop'); },
          async release() { events.push('release'); },
        };
        recorders.push(recorder);
        return recorder;
      },
    } },
  };
  const exports = {};
  const source = fs.readFileSync(path.join(__dirname, '../harmony/entry/src/main/ets/platform/SignalVoiceRecorder.ets'), 'utf8');
  const compiled = ts.transpileModule(source, { compilerOptions: {
    module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020,
  } }).outputText;
  new Function('exports', 'require', compiled)(exports, (name) => platform[name] || {});
  const recorder = new exports.SignalVoiceRecorder();
  const context = { cacheDir: '/private-cache' };
  const state = [];
  recorder.changed = (value) => state.push(value);
  return { recorder, context, events, open, named, state, recorders };
}

test('native recording writes only an anonymous FD and stages the voice flag before closing', async () => {
  const f = fixture();
  await f.recorder.start(f.context);
  const draft = await f.recorder.stopAndStage({ async stageAttachmentFromDescriptor(fd, name, type, flags) {
    assert.ok(f.open.has(fd)); assert.equal(f.named.size, 0);
    assert.equal(name, 'voice-message.aac'); assert.equal(type, 'audio/aac'); assert.equal(flags, 1);
    f.events.push('encrypt'); return { id: 'voice-1' };
  } });
  assert.equal(draft.id, 'voice-1');
  assert.deepEqual(f.events, ['permission', 'open', 'unlink', 'prepare', 'start', 'stop', 'encrypt', 'release', 'close']);
  assert.equal(f.open.size, 0); assert.equal(f.named.size, 0);
  assert.deepEqual(f.state, [false, true, false]);
});

test('denied or cancelled permission never opens a file or microphone', async () => {
  const denied = fixture({ denied: true });
  await assert.rejects(denied.recorder.start(denied.context), /permission/);
  assert.deepEqual(denied.events, ['permission']);
  let grant;
  const pending = new Promise((resolve) => { grant = resolve; });
  const f = fixture({ permission: pending });
  const start = f.recorder.start(f.context);
  await new Promise(setImmediate);
  const cancel = f.recorder.cancel();
  grant({ authResults: [0] });
  await assert.rejects(start, /cancelled/); await cancel;
  assert.deepEqual(f.events, ['permission']); assert.equal(f.open.size, 0);
});

test('encoder failure, empty audio and cancellation release the real-resource boundary', async () => {
  const failed = fixture({ startError: true });
  await assert.rejects(failed.recorder.start(failed.context), /encoder failed/);
  assert.equal(failed.open.size, 0); assert.equal(failed.named.size, 0);
  const empty = fixture({ empty: true });
  await empty.recorder.start(empty.context);
  await assert.rejects(empty.recorder.stopAndStage({ stageAttachmentFromDescriptor() { assert.fail(); } }), /empty/);
  assert.equal(empty.open.size, 0);
  const f = fixture(); await f.recorder.start(f.context); await f.recorder.cancel();
  assert.equal(f.open.size, 0); assert.equal(f.named.size, 0);
  assert.ok(!f.events.includes('encrypt'));
});

test('cancellation during encryption discards only its own completed draft', async () => {
  const f = fixture(); await f.recorder.start(f.context);
  let sealed, sealing;
  const seal = new Promise((resolve) => { sealed = resolve; });
  const entered = new Promise((resolve) => { sealing = resolve; });
  const discarded = [];
  const stop = f.recorder.stopAndStage({ async stageAttachmentFromDescriptor() { sealing(); return seal; },
    async discardPendingAttachment(id) { discarded.push(id); } });
  await entered; const cancel = f.recorder.cancel(); sealed({ id: 'cancelled-voice' });
  await assert.rejects(stop, /cancelled/); await cancel;
  assert.deepEqual(discarded, ['cancelled-voice']); assert.equal(f.open.size, 0);
});

test('late errors from a released recorder cannot cancel the next recording', async () => {
  const f = fixture(); await f.recorder.start(f.context); await f.recorder.cancel();
  await f.recorder.start(f.context);
  f.recorders[0].error(new Error('old recorder event'));
  await new Promise(setImmediate);
  assert.equal(f.open.size, 1);
  await f.recorder.cancel(); assert.equal(f.open.size, 0);
});
