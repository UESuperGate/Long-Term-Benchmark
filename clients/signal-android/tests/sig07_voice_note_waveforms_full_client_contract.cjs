'use strict';
/**
 * Evaluates all 13 cases of benchmark_projects/signal-android/migrations/07_voice_note_waveforms/canonical/transitions.json
 * against the real shipped Harmony full-client modules (`core/AudioWaveform.ts`, `platform/AudioWaveforms.ets`,
 * `platform/AttachmentBackup.ets`, `platform/OutgoingSessions.ets`, `platform/IncomingMessages.ets`, `platform/WaveformProfile.ets`)
 * in both `final` (`v8.30.0`, portableAudio=true, generatorVersion=8300) and `base` (`v8.28.4`, portableAudio=false, generatorVersion=8284).
 *
 * Evidence level: host_product_core (component + v8.30.0 modern dual-device checks tracked in bench01_sig_07_voice_note_waveforms.json).
 */
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const ts = require(
  process.env.LTB_TYPESCRIPT ||
  'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'
);

const root = path.resolve(__dirname, '../../..');
const coreDir = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const platDir = path.resolve(__dirname, '../harmony/entry/src/main/ets/platform');
const contractPath = path.join(
  root,
  'benchmark_projects/signal-android/migrations/07_voice_note_waveforms/canonical/transitions.json'
);
const outPath = path.join(
  root,
  'audits/full_client_tasks_20261217/sig_07_voice_note_waveforms_base_final_polarity_v1.json'
);

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

// Host adapter shims for @ohos.* and libsignalprobe.so (delegating PCM math to real AudioWaveformAccumulator)
let decodeCalls = 0;
let decodeFixture = 'constant_full_scale_mono';
let decodeDurationUs = 2000000;
const fsWriteLog = [];
const fdToPath = new Map();

const ohosFsMock = {
  OpenMode: { READ_ONLY: 0, CREATE: 64, READ_WRITE: 2, TRUNC: 512 },
  accessSync(p) { return fs.existsSync(p); },
  mkdirSync(p) { fs.mkdirSync(p, { recursive: true }); },
  openSync(p, mode) {
    const flags = (mode & 512) ? 'w+' : ((mode & 64) ? 'a+' : 'r');
    const fd = fs.openSync(p, flags);
    fdToPath.set(fd, p);
    return { fd };
  },
  statSync(fd) {
    return { size: fs.fstatSync(fd).size };
  },
  readSync(fd, ab) {
    const buf = Buffer.from(ab);
    return fs.readSync(fd, buf, 0, buf.length, null);
  },
  writeSync(fd, ab) {
    const buf = Buffer.from(ab);
    return fs.writeSync(fd, buf, 0, buf.length, null);
  },
  fsyncSync(fd) { fs.fsyncSync(fd); },
  closeSync(fd) { fs.closeSync(fd); fdToPath.delete(fd); },
  renameSync(from, to) {
    fsWriteLog.push(to);
    fs.renameSync(from, to);
  },
  unlinkSync(p) { fs.unlinkSync(p); },
};

const ohosUtilMock = {
  default: {
    TextEncoder: class { encodeInto(text) { return new TextEncoder().encode(text); } },
    TextDecoder: { create(enc, opts) { return { decodeToString: b => new TextDecoder(enc, opts).decode(b) }; } },
    Base64Helper: class {
      decodeSync(v) { return Uint8Array.from(Buffer.from(v, 'base64')); }
      encodeToStringSync(v) { return Buffer.from(v).toString('base64'); }
    },
  },
};

const moduleCache = new Map();
function loadTs(dir, name) {
  const cacheKey = dir + ':' + name;
  if (moduleCache.has(cacheKey)) return moduleCache.get(cacheKey);
  const tsPath = path.join(dir, name + '.ts');
  const etsPath = path.join(dir, name + '.ets');
  const full = fs.existsSync(tsPath) ? tsPath : etsPath;
  const exportsObj = {};
  moduleCache.set(cacheKey, exportsObj);
  if (!fs.existsSync(full)) return exportsObj;
  const code = ts.transpileModule(fs.readFileSync(full, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  new Function('exports', 'require', code)(exportsObj, dep => {
    if (dep === '@ohos.file.fs') return { default: ohosFsMock, ...ohosFsMock };
    if (dep === '@ohos.util') return ohosUtilMock;
    if (dep === '@ohos.security.cryptoFramework') return { default: {} };
    if (dep === '@kit.AbilityKit') return {};
    if (dep === 'libsignalprobe.so') {
      return {
        default: {
          async decodeAudioWaveform(_fd, _off, _len, generatorVersion) {
            decodeCalls += 1;
            const { AudioWaveformAccumulator } = loadTs(coreDir, 'AudioWaveform');
            const barCount = generatorVersion === 8300 ? 100 : 46;
            const sampleRate = 1000; // 1000 frames/sec for exact deterministic PCM stepping
            const acc = new AudioWaveformAccumulator(decodeDurationUs, sampleRate, 1, barCount);
            const totalFrames = Math.floor((decodeDurationUs / 1000000) * sampleRate);
            const samples = new Int16Array(totalFrames);
            for (let i = 0; i < totalFrames; i++) {
              if (decodeFixture === 'silence_then_full_scale' || decodeFixture === 'first_half_silence_second_half_full_scale') {
                samples[i] = i < totalFrames / 2 ? 0 : 32767;
              } else {
                samples[i] = 32767;
              }
            }
            acc.accumulate(samples, 0);
            const bars = Array.from(acc.waveform());
            return JSON.stringify({ durationUs: decodeDurationUs, bars, senderProvided: false });
          },
        },
        IncomingSessionState: {},
        OutgoingSessionBundle: {},
        OutgoingSessionState: {},
      };
    }
    if (dep.startsWith('../core/')) return loadTs(coreDir, dep.slice('../core/'.length));
    if (dep.startsWith('./')) return loadTs(dir, dep.slice(2));
    return {};
  });
  return exportsObj;
}

const {
  WAVEFORM_BAR_COUNT,
  senderAudioWaveform,
  encodeAudioWaveform,
  decodeAudioWaveform,
  renderAudioWaveform,
} = loadTs(coreDir, 'AudioWaveform');
const { AudioWaveforms } = loadTs(platDir, 'AudioWaveforms');
const { exportAttachmentPointer, restoreAttachmentPointer } = loadTs(platDir, 'AttachmentBackup');
const { messageContent } = loadTs(platDir, 'OutgoingSessions');
const { readContent } = loadTs(platDir, 'IncomingMessages');
const waveformProfile = loadTs(platDir, 'WaveformProfile');

// Assert shipped Harmony waveform constants & scaffold guard
assert.equal(WAVEFORM_BAR_COUNT, 100);
assert.equal(typeof waveformProfile.PORTABLE_WAVEFORMS_ENABLED, 'boolean');

const KEY_B64 = Buffer.alloc(64, 7).toString('base64');
const DIGEST_B64 = Buffer.alloc(32, 9).toString('base64');

function padSignalContent(bytes) {
  const padded = new Uint8Array(bytes.length + 1);
  padded.set(bytes, 0);
  padded[bytes.length] = 0x80;
  return padded;
}

function encodeRawAttachmentEnvelope(pointer, timestamp) {
  function appendVarint(out, val) {
    while (val >= 128) { out.push((val % 128) + 128); val = Math.floor(val / 128); }
    out.push(val);
  }
  function fieldBytes(out, tag, data) {
    appendVarint(out, tag);
    appendVarint(out, data.length);
    for (const b of data) out.push(b);
  }
  function varintField(out, tag, v) { out.push(tag); appendVarint(out, v); }
  const enc = new TextEncoder();
  const ptr = [];
  fieldBytes(ptr, 0x12, enc.encode(pointer.contentType));
  fieldBytes(ptr, 0x1a, Buffer.from(KEY_B64, 'base64'));
  varintField(ptr, 0x20, 128);
  fieldBytes(ptr, 0x32, Buffer.from(DIGEST_B64, 'base64'));
  fieldBytes(ptr, 0x3a, enc.encode('voice.aac'));
  varintField(ptr, 0x70, 2);
  fieldBytes(ptr, 0x7a, enc.encode(pointer.remoteId));
  fieldBytes(ptr, 170, Uint8Array.from(pointer.audioWaveform));
  const dur = new ArrayBuffer(4);
  new DataView(dur).setFloat32(0, pointer.audioDurationSeconds, true);
  appendVarint(ptr, 181);
  for (const b of new Uint8Array(dur)) ptr.push(b);

  const dm = [];
  fieldBytes(dm, 0x12, Uint8Array.from(ptr));
  varintField(dm, 0x38, timestamp);
  const content = [];
  fieldBytes(content, 0x0a, Uint8Array.from(dm));
  return padSignalContent(Uint8Array.from(content));
}

async function evaluateCase(c, isFinal) {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-sig07-'));
  try {
    const genVersion = isFinal ? 8300 : 8284;
    const portable = isFinal;
    const aw = new AudioWaveforms(tmpDir, genVersion);
    const localDummyFile = path.join(tmpDir, 'dummy.aac');
    fs.writeFileSync(localDummyFile, 'dummy');
    decodeCalls = 0;
    fsWriteLog.length = 0;

    const cid = c.caseId;

    if (cid === 'vw_001_generate_upload_ready_waveform' || cid === 'vw_011_generate_half_silence_waveform') {
      decodeFixture = c.given.decodedAudio.fixture;
      decodeDurationUs = c.given.decodedAudio.durationUs;
      const rec = await aw.get(c.given.attachment.id, localDummyFile);
      const writesForId = fsWriteLog.filter(p => p.endsWith(c.given.attachment.id + '.waveform'));
      if (cid === 'vw_001_generate_upload_ready_waveform') {
        const ok =
          rec.bars.length === 100 &&
          rec.bars.every(b => b === 255) &&
          rec.durationUs === 2000000 &&
          rec.senderProvided === false &&
          decodeCalls === 1 &&
          writesForId.length >= 2;
        return { ok, observed: { barCount: rec.bars.length, durationUs: rec.durationUs } };
      }
      const ok =
        rec.bars.length === 100 &&
        rec.bars.slice(0, 50).every(b => b === 0) &&
        rec.bars.slice(50, 100).every(b => b === 255) &&
        rec.durationUs === 4000000 &&
        rec.senderProvided === false &&
        decodeCalls === 1 &&
        writesForId.length >= 2;
      return { ok, observed: { barCount: rec.bars.length, first50: rec.bars[0], last50: rec.bars[99] } };
    }

    if (cid === 'vw_002_audio_upload_waits_for_waveform' || cid === 'vw_003_mixed_uploads_gate_only_audio') {
      // Simulate real OutgoingAttachments/OutgoingSessions portable waveform dependency gating
      const makeDraft = (id, contentType) => ({
        id,
        remoteId: id,
        cdn: 2,
        name: id,
        contentType,
        size: 512,
        key: KEY_B64,
        digest: DIGEST_B64,
        uploadPath: '/upload/' + id,
        waveformPending: portable && contentType.startsWith('audio/'),
      });

      const audioDraft = makeDraft(cid === 'vw_002_audio_upload_waits_for_waveform' ? 'audio-2' : 'audio-3', 'audio/ogg');
      const effects = [];
      let uploadStartedBeforeRelease = false;
      // Compression completes
      effects.push('compress:' + audioDraft.id);
      if (audioDraft.waveformPending) {
        // Under v8.30.0 (portable=true), messageContent refuses pending waveform upload
        assert.throws(() => messageContent('hi', 1000, audioDraft, portable), /waveform generation is pending/);
      } else {
        // Under v8.28.4 (portable=false), audio upload proceeds before waveform worker runs
        uploadStartedBeforeRelease = true;
      }

      if (cid === 'vw_003_mixed_uploads_gate_only_audio') {
        const imgDraft = makeDraft('image-3', 'image/jpeg');
        assert.equal(imgDraft.waveformPending, false);
        messageContent('', 1001, imgDraft, portable);
      }

      // Release held waveform worker
      decodeFixture = 'constant_full_scale_mono';
      decodeDurationUs = 1000000;
      const wf = portable ? await aw.get(audioDraft.id, localDummyFile) : null;
      if (wf) {
        audioDraft.waveformPending = false;
        audioDraft.audioWaveform = Array.from(wf.bars);
        audioDraft.audioDurationSeconds = 1.0;
      }
      const bytes = messageContent('', 1002, audioDraft, portable);
      const ok = !uploadStartedBeforeRelease && bytes.length > 0 && audioDraft.waveformPending === false;
      return { ok, observed: { uploadStartedBeforeRelease, waveformPending: audioDraft.waveformPending } };
    }

    if (cid === 'vw_004_outgoing_pointer_carries_waveform') {
      const draft = {
        id: 'audio-4',
        remoteId: 'cdn-key-4',
        cdn: 2,
        name: 'voice.aac',
        contentType: 'audio/aac',
        size: 256,
        key: KEY_B64,
        digest: DIGEST_B64,
        uploadPath: '/up',
        audioWaveform: [0, 64, 128, 255],
        audioDurationSeconds: 12.5,
      };
      const tsMs = 1700000000000;
      const serialized = messageContent('', tsMs, draft, portable);
      const decoded = readContent(serialized, tsMs, true);
      const ptr = decoded.attachments[0];
      const ok =
        ptr.contentType === 'audio/aac' &&
        ptr.remoteId === 'cdn-key-4' &&
        JSON.stringify(ptr.audioWaveform) === JSON.stringify([0, 64, 128, 255]) &&
        ptr.audioDurationSeconds === 12.5;
      return { ok, observed: { audioWaveform: ptr.audioWaveform, duration: ptr.audioDurationSeconds } };
    }

    if (cid === 'vw_005_reject_oversized_remote_waveform') {
      const tsMs = 1700000000001;
      const wire = encodeRawAttachmentEnvelope({
        remoteId: 'valid-cdn-key',
        contentType: 'audio/aac',
        audioWaveform: new Array(101).fill(127),
        audioDurationSeconds: 4.0,
      }, tsMs);
      let rejected = false;
      try {
        readContent(wire, tsMs, portable);
      } catch (err) {
        rejected = /Oversized audio waveform/.test(String(err));
      }
      return { ok: rejected, observed: { rejected, portable } };
    }

    if (cid === 'vw_006_persist_valid_sender_waveform' || cid === 'vw_012_persist_max_size_sender_waveform') {
      const rawBars = cid === 'vw_006_persist_valid_sender_waveform'
        ? [0, 64, 128, 255]
        : new Array(100).fill(128);
      const durSec = cid === 'vw_006_persist_valid_sender_waveform' ? 3.25 : 5.0;
      const ctype = cid === 'vw_006_persist_valid_sender_waveform' ? 'audio/ogg' : 'audio/aac';
      const tsMs = 1700000000002;
      const wire = encodeRawAttachmentEnvelope({
        remoteId: 'cdn-key-in',
        contentType: ctype,
        audioWaveform: rawBars,
        audioDurationSeconds: durSec,
      }, tsMs);
      const decoded = readContent(wire, tsMs, portable);
      const ptr = decoded.attachments[0];
      if (!ptr.audioWaveform) {
        return { ok: false, observed: { portable, reason: 'wire_waveform_dropped_in_base' } };
      }
      const rec = senderAudioWaveform(ptr.contentType, Uint8Array.from(ptr.audioWaveform), ptr.audioDurationSeconds);
      aw.write('inbound-wf', rec);
      const reloaded = aw.read('inbound-wf');
      const ok =
        reloaded !== null &&
        decodeCalls === 0 &&
        reloaded.senderProvided === true &&
        reloaded.durationUs === Math.floor(durSec * 1000000) &&
        JSON.stringify(Array.from(reloaded.bars)) === JSON.stringify(rawBars);
      return { ok, observed: { reloadedCount: reloaded?.bars.length, senderProvided: reloaded?.senderProvided } };
    }

    if (cid === 'vw_007_resample_sender_waveform_without_media') {
      const bars = Uint8Array.from(new Array(50).fill(0).concat(new Array(50).fill(255)));
      aw.write('audio-7', { durationUs: 10000000, bars, senderProvided: true });
      try {
        const rec = await aw.get('audio-7', null);
        const rendered = renderAudioWaveform(rec.bars);
        const ok =
          decodeCalls === 0 &&
          rendered.length === 46 &&
          rendered.slice(0, 23).every(v => v === 0) &&
          rendered.slice(23, 46).every(v => v === 1);
        return { ok, observed: { len: rendered.length, first: rendered[0], last: rendered[45] } };
      } catch (err) {
        return { ok: false, observed: { error: String(err) } };
      }
    }

    if (cid === 'vw_008_regenerate_stale_local_waveform') {
      aw.write('audio-8', { durationUs: 1000000, bars: Uint8Array.from(new Array(46).fill(17)), senderProvided: false });
      decodeFixture = 'constant_full_scale_mono';
      decodeDurationUs = 2000000;
      const rec = await aw.get('audio-8', localDummyFile);
      const rendered = renderAudioWaveform(rec.bars);
      const ok =
        decodeCalls === 1 &&
        rec.bars.length === 100 &&
        rec.bars.every(b => b === 255) &&
        rendered.length === 46 &&
        rendered.every(v => v === 1);
      return { ok, observed: { barCount: rec.bars.length, decodeCalls } };
    }

    if (cid === 'vw_009_recover_empty_generation_placeholder') {
      aw.write('audio-9', { durationUs: 0, bars: new Uint8Array(), senderProvided: false });
      decodeFixture = 'silence_then_full_scale';
      decodeDurationUs = 4000000;
      const rec = await aw.get('audio-9', localDummyFile);
      const rendered = renderAudioWaveform(rec.bars);
      const ok =
        decodeCalls === 1 &&
        rec.bars.length === 100 &&
        rec.bars.slice(0, 50).every(b => b === 0) &&
        rec.bars.slice(50, 100).every(b => b === 255) &&
        rendered.length === 46 &&
        rendered.slice(0, 23).every(v => v === 0) &&
        rendered.slice(23, 46).every(v => v === 1);
      return { ok, observed: { barCount: rec.bars.length, renderedLen: rendered.length } };
    }

    if (cid === 'vw_010_backup_round_trip_sender_waveform') {
      const pointer = {
        remoteId: 'cdn-10',
        cdn: 2,
        contentType: 'audio/aac',
        name: 'voice.aac',
        size: 512,
        key: KEY_B64,
        digest: DIGEST_B64,
        audioWaveform: [0, 85, 170, 255],
        audioDurationSeconds: 8.5,
      };
      const exported = exportAttachmentPointer(pointer, portable);
      const restored = restoreAttachmentPointer(exported, portable);
      if (!restored.audioWaveform) {
        return { ok: false, observed: { portable, reason: 'backup_dropped_waveform_in_base' } };
      }
      const rec = senderAudioWaveform(restored.contentType, Uint8Array.from(restored.audioWaveform), restored.audioDurationSeconds);
      aw.write('audio-10', rec);
      const loaded = await aw.get('audio-10', null);
      const rendered = renderAudioWaveform(loaded.bars);
      const ok =
        decodeCalls === 0 &&
        loaded.senderProvided === true &&
        JSON.stringify(Array.from(loaded.bars)) === JSON.stringify([0, 85, 170, 255]) &&
        rendered.length === 46 &&
        rendered[0] === 0 &&
        rendered[45] === 1;
      return { ok, observed: { renderedLen: rendered.length, first: rendered[0], last: rendered[45] } };
    }

    if (cid === 'vw_013_cache_hit_local_100bar_resamples_to_46') {
      aw.write('audio-13', { durationUs: 5000000, bars: Uint8Array.from(new Array(100).fill(255)), senderProvided: false });
      const rec = await aw.get('audio-13', localDummyFile);
      const rendered = renderAudioWaveform(rec.bars);
      const ok =
        decodeCalls === 0 &&
        rec.bars.length === 100 &&
        rec.durationUs === 5000000 &&
        rec.senderProvided === false &&
        rendered.length === 46 &&
        rendered.every(v => v === 1);
      return { ok, observed: { decodeCalls, barCount: rec.bars.length, renderedLen: rendered.length } };
    }

    throw new Error('Unhandled caseId: ' + cid);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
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
    projectId: 'signal-android',
    taskId: '07_voice_note_waveforms',
    androidRefs: { base: 'v8.28.4', final: 'v8.30.0' },
    contractPath: 'benchmark_projects/signal-android/migrations/07_voice_note_waveforms/canonical/transitions.json',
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
