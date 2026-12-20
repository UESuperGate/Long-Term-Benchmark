const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');

const devEco = process.env.DEVECO_STUDIO || 'C:/Program Files/Huawei/DevEco Studio';
const ts = require(path.join(devEco, 'tools/hvigor/hvigor/node_modules/typescript'));
const util = {
  TextEncoder: class {
    encodeInto(text) { return text.length ? new TextEncoder().encode(text) : undefined; }
  },
  TextDecoder: {
    create(encoding, options) {
      const decoder = new TextDecoder(encoding, options);
      return { decodeToString: (bytes) => decoder.decode(bytes) };
    },
  },
  Base64Helper: class {
    encodeToStringSync(bytes) { return Buffer.from(bytes).toString('base64'); }
    decodeSync(text) { return Uint8Array.from(Buffer.from(text, 'base64')); }
  },
};

const cryptoFramework = {
  CryptoMode: { DECRYPT_MODE: 1, ENCRYPT_MODE: 2 },
  createRandom() {
    return { async generateRandom(length) { return { data: crypto.randomBytes(length) }; } };
  },
  createSymKeyGenerator(algorithm) {
    assert.equal(algorithm, 'AES256');
    return {
      async convertKey({ data }) {
        const bytes = Buffer.from(data);
        return { bytes, clearMem() { bytes.fill(0); } };
      },
    };
  },
  createMac(algorithm) {
    assert.equal(algorithm, 'SHA256');
    let mac;
    return {
      async init(key) { mac = crypto.createHmac('sha256', key.bytes); },
      async update({ data }) { mac.update(data); },
      async doFinal() { return { data: Uint8Array.from(mac.digest()) }; },
    };
  },
  createMd(algorithm) {
    const hash = crypto.createHash(algorithm);
    return {
      async update({ data }) { hash.update(data); },
      async digest() { return { data: Uint8Array.from(hash.digest()) }; },
    };
  },
  createCipher(algorithm) {
    assert.equal(algorithm, 'AES256|CBC|PKCS7');
    let cipher;
    return {
      async init(mode, key, params) {
        assert.ok(mode === 1 || mode === 2);
        assert.equal(params.algName, 'IvParamsSpec');
        const factory = mode === 1 ? crypto.createDecipheriv : crypto.createCipheriv;
        cipher = factory('aes-256-cbc', key.bytes, params.iv.data);
      },
      async update({ data }) { return { data: Uint8Array.from(cipher.update(data)) }; },
      async doFinal({ data }) {
        const output = Uint8Array.from(Buffer.concat([cipher.update(data), cipher.final()]));
        return output.length ? { data: output } : null;
      },
    };
  },
};

const fileOffsets = new Map();
const fileSystem = {
  OpenMode: { READ_ONLY: fs.constants.O_RDONLY, WRITE_ONLY: fs.constants.O_WRONLY, READ_WRITE: fs.constants.O_RDWR,
    CREATE: fs.constants.O_CREAT, TRUNC: fs.constants.O_TRUNC },
  accessSync: fs.existsSync,
  openSync(path, flags) { return { fd: fs.openSync(path, flags) }; },
  statSync: fs.fstatSync,
  closeSync(file) { const fd = typeof file === 'number' ? file : file.fd; fileOffsets.delete(fd); fs.closeSync(fd); },
  lseek(fd, offset) { fileOffsets.set(fd, offset); return offset; },
  readSync(fd, data) {
    const buffer = Buffer.from(data);
    if (!fileOffsets.has(fd)) return fs.readSync(fd, buffer);
    const offset = fileOffsets.get(fd);
    const count = fs.readSync(fd, buffer, 0, buffer.length, offset);
    fileOffsets.set(fd, offset + count);
    return count;
  },
  writeSync(fd, data) { return fs.writeSync(fd, Buffer.from(data)); },
  unlinkSync: fs.unlinkSync,
  renameSync: fs.renameSync,
  fsyncSync: fs.fsyncSync,
};

function loadPlatformFile(name, overrides = {}) {
  const file = path.join(__dirname, '../harmony/entry/src/main/ets/platform', name);
  const compiled = ts.transpileModule(fs.readFileSync(file, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  const exports = {};
  new Function('exports', 'require', compiled)(exports, (dependency) => {
    if (Object.hasOwn(overrides, dependency)) return overrides[dependency];
    if (dependency === '@ohos.util') return { default: util };
    if (dependency === '@ohos.security.cryptoFramework') return { default: cryptoFramework };
    if (dependency === '@ohos.file.fs') return { default: fileSystem };
    if (dependency === './SignalAttachment') return loadPlatformFile('SignalAttachment.ets');
    if (dependency === './ProtocolProfile') return loadPlatformFile('ProtocolProfile.ets');
    if (dependency === '../core/PreKeyPolicy') return loadPlatformFile('../core/PreKeyPolicy.ts');
    return {};
  });
  return exports;
}

const codec = loadPlatformFile('IncomingMessages.ets');

test('remote modern signed keys retain ten-digit IDs and accept only canonical padded or unpadded base64', async () => {
  const key=(size,kind)=>Buffer.concat([Buffer.from([kind]),Buffer.alloc(size-1,7)]).toString('base64');
  const signature=Buffer.alloc(64,7).toString('base64');
  let response={identityKey:key(33,5),devices:[{deviceId:1,registrationId:17,
    signedPreKey:{keyId:2147483646,publicKey:key(33,5),signature},
    pqPreKey:{keyId:2000000001,publicKey:key(1569,8),signature}}]};
  let verified=0;
  const {RegistrationTransport}=loadPlatformFile('RegistrationTransport.ets',{
    './ProtocolProfile':{REGISTRATION_PRE_KEY_ID_LIMIT:0x7fffffff},
    './LocalIdentity':{LocalIdentity:class {}},
    'libsignalprobe.so':{default:{verifyRemotePreKey(identity,publicKey,sig){
      assert.equal(identity.length,33);assert([33,1569].includes(publicKey.length));assert.equal(sig.length,64);++verified;return true;
    }}},
    '@ohos.net.http':{default:{RequestMethod:{GET:'GET'},HttpDataType:{STRING:'STRING'},
      createHttp(){return {async request(){return {responseCode:200,result:JSON.stringify(response)};},destroy(){}};}}},
  });
  const transport=new RegistrationTransport('http://127.0.0.1:18783');
  const account={uuid:'a18c30ef-0876-4bae-a5a0-9b420b603743'};
  const destination='2bd47c39-858b-47f4-a98c-c5c7cd62c111';
  assert.equal((await transport.claimRemotePreKeys(account,'fixture',destination)).devices[0].signedPreKey.keyId,2147483646);
  for(const row of response.devices){row.signedPreKey.signature=signature.replace(/=+$/,'');row.pqPreKey.signature=signature.replace(/=+$/,'');}
  await transport.claimRemotePreKeys(account,'fixture',destination);assert.equal(verified,4);
  response.devices[0].signedPreKey.signature=signature.slice(0,-1);
  await assert.rejects(transport.claimRemotePreKeys(account,'fixture',destination),/key encoding/);
  response.devices[0].signedPreKey.signature=signature.slice(0,-3)+'x==';
  await assert.rejects(transport.claimRemotePreKeys(account,'fixture',destination),/key encoding/);
});

test('modern session metadata cold-reopens real ten-digit last-resort replay tokens', async () => {
  let persisted=null;
  const storage={EncryptedPreKey:class {
    async read(){return persisted===null ? null : persisted.slice();}
    async write(bytes){persisted=bytes.slice();}
  }};
  const {SignalSessionStore: Modern}=loadPlatformFile('SignalSessionStore.ets',{
    './EncryptedPreKey':storage,'./ProtocolProfile':{REGISTRATION_PRE_KEY_ID_LIMIT:0x7fffffff},
  });
  const account='a18c30ef-0876-4bae-a5a0-9b420b603743';
  const token='2147483646:2000000001:05'+'ab'.repeat(32);
  await new Modern('/replay',account,'aci').update(async state=>{state.usedLastResort=[token];});
  assert.deepEqual((await new Modern('/replay',account,'aci').read()).usedLastResort,[token]);
  const {SignalSessionStore: Legacy}=loadPlatformFile('SignalSessionStore.ets',{'./EncryptedPreKey':storage});
  await assert.rejects(new Legacy('/replay',account,'aci').read(),/session metadata/);
});

test('server delivery receipt commits once without decrypting or advancing a session and rejects wrong local routing', async () => {
  const local = '94ef51b4-6a21-4038-a7dc-93b834134bc4';
  const sender = 'efd2a007-e123-4bb8-8466-c10897cf2fe4';
  const state = {messages:[],events:[],sessions:[{sender,record:'unchanged'}]};
  let decrypts = 0;
  const {IncomingMessages} = loadPlatformFile('IncomingMessages.ets', {
    './LocalIdentity': {LocalIdentity: class {async decryptIncomingMessage() {++decrypts; throw new Error('Must not decrypt a server receipt');}}},
    './OutgoingSessions': {sessionDestination:value=>value, migrateOutgoingSession:()=>{throw new Error('Must not migrate a session');}},
    './SignalSessionStore': {SignalSessionStore:class {async update(change) {return change(state);}}},
  });
  const incoming = new IncomingMessages('/unused',local,'aci');
  const envelope = {id:'receipt',sourceUuid:sender,sourceDevice:1,destinationUuid:local,timestamp:42,type:5,content:''};
  assert.equal(await incoming.accept(envelope,128),null);
  assert.equal(await incoming.accept(envelope,128),null);
  assert.deepEqual(state.events,[{id:'receipt',sender,timestamp:42,kind:'receipt',action:0,timestamps:[42]}]);
  for (const wrong of [{destinationUuid:sender},{content:'not-empty'},{timestamp:0},{sourceDevice:-1}]) {
    await assert.rejects(incoming.accept({...envelope,id:'invalid',...wrong},128),/Invalid Signal server delivery receipt/);
  }
  assert.equal(decrypts,0);
  assert.equal(state.events.length,1);
  assert.equal(state.sessions[0].record,'unchanged');
});
const { ATTACHMENT_CHUNK_BYTES, MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES, withSignalAttachment, sealSignalAttachment,
  signalAttachmentImageMatches, signalAttachmentPreviewKind } = loadPlatformFile('SignalAttachment.ets');

test('inline previews distinguish authenticated raster formats from unrelated files', () => {
  const jpeg = Uint8Array.of(0xff, 0xd8, 0xff, 0xe0);
  const png = Uint8Array.of(137, 80, 78, 71, 13, 10, 26, 10);
  const gif = Buffer.from('GIF89a');
  const webp = Buffer.from('RIFF0000WEBP');
  for (const [mime, bytes] of [['image/jpeg', jpeg], ['image/png', png], ['image/gif', gif], ['image/webp', webp]]) {
    assert.equal(signalAttachmentPreviewKind({ contentType: mime, size: bytes.length }), 'image');
    assert.equal(signalAttachmentImageMatches(mime, bytes), true);
    assert.equal(signalAttachmentImageMatches(mime, bytes.subarray(0, 2)), false);
  }
  assert.equal(signalAttachmentImageMatches('image/png', jpeg), false);
  assert.equal(signalAttachmentPreviewKind({ contentType: 'image/svg+xml' }), 'none');
  assert.equal(signalAttachmentPreviewKind({ contentType: 'IMAGE/JPEG; charset=binary' }), 'image');
  assert.equal(signalAttachmentPreviewKind({ contentType: 'image/png', size: MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES + 1 }), 'none');
  assert.equal(signalAttachmentPreviewKind({ contentType: 'text/plain; charset=utf-8' }), 'text');
  assert.equal(signalAttachmentPreviewKind({ contentType: 'text/plain', size: 64 * 1024 + 1 }), 'none');
});
const { messageContent } = loadPlatformFile('OutgoingSessions.ets');

test('backup MessageAttachment converts exclusive flags and UUID without claiming a plaintext-hash restore', () => {
  const backup = loadPlatformFile('AttachmentBackup.ets');
  const pointer = { remoteId: 'transit-key', cdn: 3, contentType: 'audio/aac', name: 'voice.aac', size: 17,
    key: Buffer.alloc(64, 2).toString('base64'), digest: Buffer.alloc(32, 3).toString('base64') };
  const uuid = Array.from({ length: 16 }, (_, i) => i);
  for (const [serviceFlags, backupFlag, restoredFlags] of [[0, 0, 0], [1, 1, 1], [2, 2, 2], [8, 3, 8], [11, 1, 1], [10, 3, 8]]) {
    const encoded = backup.exportTransitMessageAttachment({ pointer: { ...pointer, flags: serviceFlags }, clientUuid: uuid });
    const file = backup.exportAttachmentPointer(pointer);
    assert.equal(encoded[0], 10);
    const lengthBytes = [];
    let length = file.length;
    while (length >= 128) { lengthBytes.push(length % 128 + 128); length = Math.floor(length / 128); }
    lengthBytes.push(length);
    assert.deepEqual(Array.from(encoded.subarray(1, 1 + lengthBytes.length)), lengthBytes);
    const start = 1 + lengthBytes.length;
    assert.deepEqual(encoded.subarray(start, start + file.length), file);
    const suffix = encoded.subarray(start + file.length);
    assert.deepEqual(Array.from(suffix), [...(backupFlag ? [16, backupFlag] : []), 34, 16, ...uuid]);
    const restored = backup.restoreTransitMessageAttachment(encoded);
    assert.equal(restored.pointer.flags, restoredFlags); assert.deepEqual(restored.clientUuid, uuid);
  }
  const plain = backup.exportTransitMessageAttachment({ pointer });
  assert.throws(() => backup.restoreTransitMessageAttachment(Uint8Array.from([...plain, 24, 1])), /plaintext-hash/);
  assert.throws(() => backup.restoreTransitMessageAttachment(Uint8Array.from([...plain, 16, 4])), /Unsupported.*flag/);
  assert.throws(() => backup.exportTransitMessageAttachment({ pointer, clientUuid: [1] }), /UUID/);
  assert.throws(() => backup.restoreTransitMessageAttachment(Uint8Array.from([...plain, 34, 1, 3])), /UUID/);
  assert.throws(() => backup.restoreTransitMessageAttachment(Uint8Array.of(16, 1)), /no pointer/);
  assert.throws(() => backup.restoreTransitMessageAttachment(plain.subarray(0, 5)), /Truncated/);
});

test('waveform decoding borrows an anonymous descriptor and retains crash/retry placeholders', async (t) => {
  const tempRoot = path.resolve(os.tmpdir());
  const directory = fs.mkdtempSync(path.join(tempRoot,'ltb-waveform-fd-'));
  t.after(() => {assert.equal(path.dirname(path.resolve(directory)),tempRoot); fs.rmSync(directory,{recursive:true,force:true});});
  const coreSource = path.join(__dirname,'../harmony/entry/src/main/ets/core/AudioWaveform.ts');
  const audio = {};
  const javascript = ts.transpileModule(fs.readFileSync(coreSource,'utf8'), {
    compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020},
  }).outputText;
  new Function('exports','require',javascript)(audio, () => {throw new Error('Unexpected codec dependency');});
  let calls = 0;
  let fail = true;
  const {AudioWaveforms} = loadPlatformFile('AudioWaveforms.ets', {
    '../core/AudioWaveform':audio,
    'libsignalprobe.so':{default:{async decodeAudioWaveform(fd,offset,size,version) {
      calls++; assert.equal(offset,0); assert.equal(size,4); assert.equal(version,7402);
      assert.equal(fs.fstatSync(fd).size,4);
      await new Promise(resolve => setImmediate(resolve));
      if (fail) throw new Error('synthetic decoder failure');
      return JSON.stringify({durationUs:2000000,bars:Array(46).fill(9),senderProvided:false});
    }}},
  });
  const input = path.join(directory,'anonymous.aac');
  fs.writeFileSync(input,Uint8Array.of(1,2,3,4));
  const descriptor = fs.openSync(input,'r');
  fs.unlinkSync(input);
  const cache = new AudioWaveforms(directory,7402);
  try {
    await assert.rejects(cache.getFromDescriptor('attachment',descriptor),/decoder failure/);
    assert.equal(cache.read('attachment').bars.length,0);
    assert.equal(fs.fstatSync(descriptor).size,4);
    fail = false;
    const first = cache.getFromDescriptor('attachment',descriptor);
    const second = cache.getFromDescriptor('attachment',descriptor);
    assert.equal(first,second);
    const record = await first;
    assert.equal(record.bars.length,46);
    assert.equal(calls,2);
    assert.equal((await cache.getFromDescriptor('attachment',descriptor)).durationUs,2000000);
    assert.equal(calls,2);
    assert.equal(fs.fstatSync(descriptor).size,4);
  } finally {fs.closeSync(descriptor);}
});

test('message journal commits with its ratchet, survives retry/reopen and becomes sent only on acknowledgement', async () => {
  let persisted = null;
  let failWrite = false;
  const account = 'a18c30ef-0876-4bae-a5a0-9b420b603743';
  const destination = '2bd47c39-858b-47f4-a98c-c5c7cd62c111';
  const {SignalSessionStore} = loadPlatformFile('SignalSessionStore.ets', {
    './EncryptedPreKey': {EncryptedPreKey: class {
      async read() {return persisted === null ? null : Uint8Array.from(persisted);}
      async write(bytes) {if (failWrite) throw new Error('synthetic disk failure'); persisted = Uint8Array.from(bytes);}
    }},
  });
  const store = new SignalSessionStore('/journal',account,'aci');
  await store.update(async state => {
    state.sessions.push({sender:destination,device:1,identity:'BQ==',record:'AQ=='});
    state.migratedOutgoing.push(destination);
  });
  // Stub only the cryptographic boundary in this journal transaction test.
  // Independent device regressions exercise the actual libsignal operations.
  const {OutgoingSessions} = loadPlatformFile('OutgoingSessions.ets', {
    './SignalSessionStore': {SignalSessionStore},
    './LocalIdentity': {LocalIdentity: class {
      async encryptOutgoingMessage() {return {type:3,ciphertext:Uint8Array.of(17),record:Uint8Array.of(2)};}
    }},
    'libsignalprobe.so': {default:{sessionRegistrationId() {return 9;}}},
  });
  const sender = new OutgoingSessions('/journal',account,destination);
  failWrite = true;
  await assert.rejects(sender.queueText(1,'keep atomically'),/disk failure/);
  assert.equal((await store.read()).sessions[0].record,'AQ==');
  assert.equal((await store.read()).outbox.length,0);
  assert.equal((await store.read()).sentMessages.length,0);
  failWrite = false;
  const envelope = await sender.queueText(1,'keep atomically');
  const reopened = new OutgoingSessions('/journal',account,destination);
  assert.deepEqual(await reopened.pendingMessage(),envelope);
  await assert.rejects(reopened.queueText(1,'duplicate'),/Retry the pending/);
  let state = await store.read();
  assert.equal(state.sentMessages.length,1);
  assert.equal(state.sentMessages[0].text,'keep atomically');
  assert.equal(state.sentMessages[0].status,'pending');
  assert.equal(state.sessions[0].record,'Ag==');
  await reopened.acknowledge(envelope.timestamp);
  state = await store.read();
  assert.equal(state.sentMessages.length,1);
  assert.equal(state.sentMessages[0].status,'sent');
  assert.equal(state.outbox.length,0);
});

test('transit backup FilePointer preserves sender audio, locator, and legacy omission', async () => {
  const backup = loadPlatformFile('AttachmentBackup.ets');
  const pointer = {remoteId:'cdn-audio',cdn:2,contentType:'audio/aac',name:'voice.aac',size:19,
    key:Buffer.alloc(64,0x21).toString('base64'),digest:Buffer.alloc(32,0x37).toString('base64'),
    audioWaveform:[0,85,170,255],audioDurationSeconds:8.5};
  const bytes = backup.exportAttachmentPointer(pointer,true);
  assert.deepEqual(backup.restoreAttachmentPointer(bytes,true),pointer);
  assert.ok(Buffer.from(bytes).includes(Buffer.from([114,4,0,85,170,255,125,0,0,8,65])));
  const legacy = backup.restoreAttachmentPointer(backup.exportAttachmentPointer(pointer),true);
  assert.equal(legacy.audioWaveform,undefined);
  assert.equal(backup.restoreAttachmentPointer(bytes).audioDurationSeconds,undefined);
  assert.deepEqual(backup.restoreAttachmentPointer(Uint8Array.from([...bytes,0x98,6,1]),true),pointer);
  assert.throws(() => backup.restoreAttachmentPointer(bytes.subarray(0,bytes.length-1),true),/Truncated/);
  assert.throws(() => backup.exportAttachmentPointer({...pointer,audioWaveform:Array(101).fill(1)},true),/waveform/);
  assert.throws(() => backup.restoreAttachmentPointer(Uint8Array.of(0)),/Invalid/);
  let persisted = null;
  const {SignalSessionStore} = loadPlatformFile('SignalSessionStore.ets', {
    './AttachmentBackup':backup,
    './EncryptedPreKey':{EncryptedPreKey:class {
      async read() {return persisted === null ? null : Uint8Array.from(persisted);}
      async write(value) {persisted = Uint8Array.from(value);}
    }},
  });
  const account = 'a18c30ef-0876-4bae-a5a0-9b420b603743';
  const message = {id:'remote-audio',sender:'2bd47c39-858b-47f4-a98c-c5c7cd62c111',timestamp:9,text:''};
  const store = new SignalSessionStore('/backup-test',account,'aci');
  await store.restoreAttachment(message,0,bytes,true);
  const reopened = new SignalSessionStore('/backup-test',account,'aci');
  assert.deepEqual((await reopened.read()).messages[0].attachments[0],pointer);
  assert.deepEqual(await reopened.exportAttachment(message.id,0,true),bytes);
  await assert.rejects(reopened.restoreAttachment({...message,sender:account},0,bytes,true),/conflicts/);
  await assert.rejects(reopened.restoreAttachment(message,3,bytes,true),/gap/);
  assert.equal((await reopened.read()).messages[0].attachments.length,1);
});

test('portable audio pointer uses protobuf fields 21 and 22 and preserves legacy parsing', () => {
  const draft = {destination:'peer', id:'audio', name:'voice.aac', contentType:'audio/aac', size:6,
    key:Buffer.alloc(64,0x21).toString('base64'), digest:Buffer.alloc(32,0x37).toString('base64'),
    uploadPath:'', remoteId:'audio_key', cdn:2, flags:1, audioWaveform:[0,64,128,255], audioDurationSeconds:12.5};
  const content = messageContent('',9,draft,true);
  const pointer = codec.readContent(content,9,true).attachments[0];
  assert.deepEqual(pointer.audioWaveform,[0,64,128,255]);
  assert.equal(pointer.audioDurationSeconds,12.5);
  assert.equal(pointer.flags,1);
  assert.equal(codec.readContent(content,9).attachments[0].audioWaveform,undefined);
  const legacyContent = messageContent('',9,draft);
  const legacyPointer = codec.readContent(legacyContent,9,true).attachments[0];
  assert.equal(legacyPointer.audioWaveform,undefined);
  assert.equal(legacyPointer.audioDurationSeconds,undefined);
  assert.equal(legacyPointer.flags,1, 'voice-message flags predate portable waveforms');
  assert.ok(Buffer.from(legacyContent).includes(Buffer.from([0x40,1])));
  assert.equal(codec.readContent(messageContent('',9,{...draft,flags:0xffffffff}),9).attachments[0].flags,0xffffffff);
  assert.throws(() => messageContent('',9,{...draft,flags:0x100000000}),/attachment flags/);
  assert.throws(() => messageContent('',9,{...draft,flags:-1}),/attachment flags/);
  assert.ok(Buffer.from(content).includes(Buffer.from([0xaa,1,4,0,64,128,255])));
  assert.ok(Buffer.from(content).includes(Buffer.from([0xb5,1,0,0,0x48,0x41])));
  assert.throws(() => messageContent('',9,{...draft,audioWaveform:Array(101).fill(1)},true),/waveform/);
  assert.throws(() => messageContent('',9,{...draft,waveformPending:true}),/pending/);
  const required = [...field(0x1a,Buffer.alloc(64)), ...field(0x32,Buffer.alloc(32)),
    ...field(0x7a,Buffer.from('remote')),0xaa,1,101,...Array(101).fill(1)];
  const oversized = padded(0x0a,[...field(0x12,required),0x38,9]);
  assert.throws(() => codec.readContent(oversized,9,true),/Oversized audio waveform/);
  assert.equal(codec.readContent(oversized,9).attachments.length,1);
});

test('audio draft persists a generation placeholder and blocks upload binding until it completes', async () => {
  const destination = '2bd47c39-858b-47f4-a98c-c5c7cd62c111';
  const account = 'a18c30ef-0876-4bae-a5a0-9b420b603743';
  const audio = {destination,id:'audio',contentType:'audio/aac',digest:'digest',uploadPath:''};
  const image = {destination,id:'image',contentType:'image/png',digest:'image',uploadPath:''};
  const state = {attachmentDrafts:[audio,image]};
  const {OutgoingSessions} = loadPlatformFile('OutgoingSessions.ets', {
    './SignalSessionStore': {SignalSessionStore: class {async update(fn) {return fn(state);}}},
  });
  const sessions = new OutgoingSessions('/isolated',account,destination);
  await assert.rejects(sessions.prepareAudioWaveform('audio',async () => {throw new Error('decode failure');}),/decode failure/);
  assert.equal(audio.waveformPending,true);
  await assert.rejects(sessions.bindAttachmentUpload('audio',{path:'/upload',remoteId:'key',cdn:2}),/pending/);
  assert.equal(await sessions.prepareAudioWaveform('image',async () => assert.fail('Images must not generate waveforms')),image);
  const restored = new OutgoingSessions('/isolated',account,destination);
  await restored.prepareAudioWaveform('audio',async () => ({durationUs:2000000,bars:new Uint8Array(100).fill(255),senderProvided:false}));
  assert.equal(audio.waveformPending,false);
  assert.equal(audio.audioDurationSeconds,2);
  assert.equal(audio.audioWaveform.length,100);
  assert.equal(await restored.prepareAudioWaveform('audio',async () => assert.fail('Completed waveform must be reused')),audio);
  await restored.bindAttachmentUpload('audio',{path:'/upload',remoteId:'key',cdn:2});
  assert.equal(audio.uploadPath,'/upload');
});

test('shared file upload retains ciphertext and rebinds an expired capability once', async t => {
  const directory=fs.mkdtempSync(path.join(os.tmpdir(),'ltb-outgoing-upload-'));
  t.after(()=>fs.rmSync(directory,{recursive:true}));
  const {prepareAndUploadAttachment} = loadPlatformFile('OutgoingAttachments.ets', {
    './WaveformProfile': {PORTABLE_WAVEFORMS_ENABLED:false},
    './SignalAttachment':loadPlatformFile('SignalAttachment.ets'),
  });
  const fixture=encryptedDocumentFixture();
  const draft={...fixture.pointer,id:'file',name:'fixture.bin',contentType:'application/octet-stream',uploadPath:'/expired',remoteId:'old',cdn:1};
  const ciphertext=fixture.blob;
  const source={length:ciphertext.length,read:(offset,length)=>Uint8Array.from(ciphertext.subarray(offset,offset+length)).buffer};
  const paths=[];
  const sessions={
    async pendingAttachment(){return {...draft};},
    async withStagedAttachment(value,fn){assert.equal(value.id,'file');await fn(source);},
    async bindAttachmentUpload(id,upload,previous){assert.equal(id,'file');assert.equal(previous,'/expired');Object.assign(draft,{uploadPath:upload.path,remoteId:upload.remoteId,cdn:upload.cdn});return {...draft};},
  };
  const transport={
    async openAttachmentUpload(){return {path:'/renewed',remoteId:'new',cdn:2};},
    async uploadAttachment(path,value){paths.push(path);assert.deepEqual(Buffer.from(value.read(0,value.length)),ciphertext);return path==='/renewed';},
  };
  const account='a18c30ef-0876-4bae-a5a0-9b420b603743';
  const ready=await prepareAndUploadAttachment({filesDir:directory}, {account:{uuid:account},credentials:{password:'fixture-only'}},sessions,transport);
  assert.deepEqual(paths,['/expired','/renewed']);
  assert.equal(ready.remoteId,'new');
  assert.equal(draft.uploadPath,'/renewed');
  assert.deepEqual(await receiveAttachment(directory,account,ready,async()=>assert.fail('Own upload must already be cached')),fixture.contents);
  await assert.rejects(prepareAndUploadAttachment({}, {account:null},sessions,transport),/registration/);
});

test('outgoing waveform authenticates ciphertext and never exposes a named plaintext file', async t => {
  const directory=fs.mkdtempSync(path.join(os.tmpdir(),'ltb-outgoing-audio-'));
  t.after(()=>fs.rmSync(directory,{recursive:true}));
  const cache=path.join(directory,'cache');fs.mkdirSync(cache);
  const {contents,blob,pointer}=encryptedDocumentFixture();
  const draft={...pointer,id:'audio',destination:'peer',contentType:'audio/aac',name:'voice.aac',remoteId:'',cdn:0,uploadPath:''};
  let borrowedDescriptor=-1,decoded=0;
  const {prepareAndUploadAttachment}=loadPlatformFile('OutgoingAttachments.ets',{
    './WaveformProfile':{PORTABLE_WAVEFORMS_ENABLED:true},
    './SignalAttachment':loadPlatformFile('SignalAttachment.ets'),
    './AudioWaveforms':{AudioWaveforms:class {
      async getFromDescriptor(_key,fd){
        decoded++;borrowedDescriptor=fd;
        assert.equal(fs.readdirSync(cache).some(name=>name.startsWith('outgoing-waveform-')),false);
        const bytes=Buffer.alloc(contents.length);fs.readSync(fd,bytes,0,bytes.length,0);
        assert.deepEqual(bytes,contents);
        return {durationUs:2000000,bars:Uint8Array.of(0,255),senderProvided:false};
      }
    }},
  });
  const source={length:blob.length,read:(offset,length)=>Uint8Array.from(blob.subarray(offset,offset+length)).buffer};
  const sessions={
    async pendingAttachment(){return draft;},
    async withStagedAttachment(_draft,fn){await fn(source);},
    async prepareAudioWaveform(id,generate){assert.equal(id,'audio');const value=await generate(draft);draft.audioWaveform=Array.from(value.bars);return draft;},
    async bindAttachmentUpload(_id,value){Object.assign(draft,{uploadPath:value.path,remoteId:value.remoteId,cdn:value.cdn});return draft;},
  };
  const transport={async openAttachmentUpload(){return {path:'/upload',remoteId:'opaque',cdn:1};},async uploadAttachment(){return true;}};
  await prepareAndUploadAttachment({filesDir:directory,cacheDir:cache},
    {account:{uuid:'a18c30ef-0876-4bae-a5a0-9b420b603743'},credentials:{password:'fixture-only'}},sessions,transport);
  assert.equal(decoded,1);assert.deepEqual(draft.audioWaveform,[0,255]);
  assert.throws(()=>fs.fstatSync(borrowedDescriptor),/EBADF/);
  assert.deepEqual(fs.readdirSync(cache),[]);
});

test('one-time key refill retains older private records and retries the same pending generation', async () => {
  const stored = new Map();
  let generations = 0;
  const encode = id => {
    generations++;
    return Uint8Array.of(id >> 16 & 255, id >> 8 & 255, id & 255);
  };
  const decode = record => ({
    id: record[0] * 65536 + record[1] * 256 + record[2],
    publicKey: Uint8Array.from(record),
    signature: Uint8Array.of(1),
  });
  class TestStorage {
    constructor(directory, namespace, purpose) { this.key = [directory, namespace, purpose].join('/'); }
    async read() { return stored.get(this.key)?.slice() ?? null; }
    async write(record, replace = false) {
      assert.equal(stored.has(this.key), replace);
      stored.set(this.key, record.slice());
    }
  }
  const { OneTimePreKeys } = loadPlatformFile('OneTimePreKeys.ets', {
    'libsignalprobe.so': { default: {
      generateOneTimePreKey: encode,
      generateKyberPreKey: (_identity, id) => encode(id),
      oneTimePreKeyInfo: decode,
      kyberPreKeyInfo: (_identity, record) => decode(record),
    } },
    './EncryptedPreKey': { EncryptedPreKey: TestStorage },
  });
  const identity = Uint8Array.of(1);
  const active = new OneTimePreKeys('test', 'aci');
  let responsive = false;
  setTimeout(() => { responsive = true; }, 0);
  const first = await active.initialize(identity, 0, 0xfffffe);
  assert.equal(responsive, true, 'pre-key batch must allow queued UI events to run');
  assert.equal(first.ec.length, 100);
  assert.equal(first.kyber.length, 100);
  assert.equal(await active.stageRefill(identity, false, 10, 0xfffffe), null);
  const queued = await active.stageRefill(identity, true, 9, 0xfffffe);
  assert.equal(queued.index, 0);
  assert.equal(queued.keys[0].id, 100);
  assert.equal(generations, 300);
  const reopened = new OneTimePreKeys('test', 'aci');
  assert.deepEqual(await reopened.stageRefill(identity, true, 100, 0xfffffe), queued);
  assert.equal(generations, 300);
  const privateRecords = await reopened.privateBatch(true);
  assert.equal(privateRecords.length, 1000);
  assert.equal(decode(privateRecords.subarray(2, 5)).id, first.kyber[0].id);
  assert.equal(decode(privateRecords.subarray(502, 505)).id, queued.keys[0].id);
  await reopened.acknowledgeRefill(true, queued.index);
  assert.equal(await reopened.stageRefill(identity, true, 100, 0xfffffe), null);
  const next = await reopened.stageRefill(identity, true, 0, 0xfffffe);
  assert.equal(next.index, 1);
  assert.equal(next.keys[0].id, 200);

  const archive = new OneTimePreKeys('test', 'pni');
  await archive.initialize(identity, 0, 0xfffffe);
  const now = 1800000000000;
  const archiveAge = 90 * 24 * 60 * 60 * 1000;
  for (let index = 0; index < 8; index++) {
    const batch = await archive.stageRefill(identity, false, 0, 0xfffffe, now + index);
    assert.equal(batch.index, index);
    assert.equal(batch.keys[0].id, 100 * (index + 1));
    await archive.acknowledgeRefill(false, index);
  }
  await assert.rejects(archive.stageRefill(identity, false, 0, 0xfffffe, now + archiveAge), /retention/);
  const rotated = await archive.stageRefill(identity, false, 0, 0xfffffe, now + archiveAge + 1);
  assert.equal(rotated.index, 0);
  assert.equal(rotated.keys[0].id, 900);
  assert.deepEqual(await archive.stageRefill(identity, false, 100, 0xfffffe, now + archiveAge + 2), rotated);
  const retained = await archive.privateBatch(false);
  assert.equal(retained.length, 4500);
  assert.equal(decode(retained.subarray(502, 505)).id, 900);
  assert.equal(decode(retained.subarray(4002, 4005)).id, 800);
  await archive.acknowledgeRefill(false, rotated.index);
  const afterWrap = await archive.stageRefill(identity, false, 0, 0xfffffe, now + archiveAge + 3);
  assert.equal(afterWrap.index, 1);
  assert.equal(afterWrap.keys[0].id, 1000);

  const upgraded = new OneTimePreKeys('upgrade', 'aci');
  await upgraded.initialize(identity, 0, 0xfffffe);
  const legacy = Uint8Array.from([1, ...Array.from({length: 100}, (_, index) =>
    [0, 3, 0, 0, 100 + index]).flat()]);
  stored.set('upgrade/aci.0/refill-ec-pre-keys', legacy);
  const upgradedPrivate = await upgraded.privateBatch(false);
  assert.equal(decode(upgradedPrivate.subarray(502, 505)).id, 100);
  const upgradedRefill = await upgraded.stageRefill(identity, false, 0, 0xfffffe, now);
  assert.equal(upgradedRefill.index, 1);
  assert.equal(upgradedRefill.keys[0].id, 200);
});

function field(tag, body) {
  const length = body.length < 128 ? [body.length] : [128 + body.length % 128, Math.floor(body.length / 128)];
  return [tag, ...length, ...body];
}

function padded(tag, body) {
  return Uint8Array.from([...field(tag, body), 0x80, 0, 0]);
}

test('decrypted data content keeps its text and envelope timestamp', () => {
  const plain = padded(0x0a, [0x0a, 0x02, 0x6f, 0x6b, 0x38, 0x09]);
  assert.deepEqual(codec.readContent(plain, 9), { kind: 'text', text: 'ok', action: 0, timestamps: [] });
  assert.throws(() => codec.readContent(plain, 10), /data message timestamp/);
});

test('the original direct profile-key update has no text and carries a 32-byte key', () => {
  const key = Array.from({ length: 32 }, (_, index) => index + 1);
  const update = [0x20, 0x04, 0x32, key.length, ...key, 0x38, 0x09, 0x60, 0x00, 0xb8, 0x01, 0x01];
  const expected = { kind: 'profile-key', text: '', action: 4, timestamps: [], profileKey: Uint8Array.from(key) };
  assert.deepEqual(codec.readContent(padded(0x0a, update), 9), expected);
  assert.throws(() => codec.readContent(padded(0x0a, update), 10), /data message timestamp/);
  assert.throws(() => codec.readContent(padded(0x0a, [0x20, 0x04, 0x32, 0x01, 0x01, 0x38, 0x09]), 9), /profile key/);
  assert.throws(() => codec.readContent(padded(0x0a, [...update, 0x7a, 0x01, 0x01]), 9), /direct Signal profile key update/);
  assert.throws(() => codec.readContent(padded(0x0a, [...update, 0x60, 0x01]), 9), /direct Signal profile key update/);
  const text = padded(0x0a, [0x0a, 0x02, 0x6f, 0x6b, 0x32, key.length, ...key, 0x38, 0x09]);
  assert.deepEqual(codec.readContent(text, 9), { ...expected, kind: 'text', text: 'ok', action: 0 });
  const invalidInlineKey = padded(0x0a, [0x0a, 0x02, 0x6f, 0x6b, 0x32, 0x01, 0x01, 0x38, 0x09]);
  assert.deepEqual(codec.readContent(invalidInlineKey, 9), { kind: 'text', text: 'ok', action: 0, timestamps: [] });
});

test('receipts decode both unpacked and packed acknowledged timestamps', () => {
  const plain = padded(0x2a, [0x08, 0x01, 0x10, 0x09, 0x12, 0x03, 0x0a, 0x80, 0x01]);
  assert.deepEqual(codec.readContent(plain, 12), { kind: 'receipt', text: '', action: 1, timestamps: [9, 10, 128] });
  assert.throws(() => codec.readContent(padded(0x2a, [0x08, 0x01]), 12), /Invalid Signal receipt/);
});

test('typing events do not become texts and require a matching direct-chat timestamp', () => {
  const plain = padded(0x32, [0x08, 0x09, 0x10, 0x01]);
  assert.deepEqual(codec.readContent(plain, 9), { kind: 'typing', text: '', action: 1, timestamps: [] });
  assert.throws(() => codec.readContent(plain, 10), /Invalid Signal typing event/);
  assert.throws(() => codec.readContent(padded(0x32, [0x08, 0x09, 0x1a, 0x01, 0x01]), 9), /Group typing/);
});

test('attachment-only messages accept both current CDN keys and exact legacy identifiers', () => {
  const key = Buffer.alloc(64, 0x21);
  const digest = Buffer.alloc(32, 0x37);
  const legacyId = Buffer.alloc(8);
  legacyId.writeBigUInt64LE(9007199254740995n);
  const core = [...field(0x1a, key), 0x20, 0x06, ...field(0x32, digest)];
  const current = [...core, ...field(0x7a, Buffer.from('opaque_key')), ...field(0x3a, Buffer.from('../example.bin')), 0x70, 0x03];
  const legacy = [...core, 0x09, ...legacyId];
  const decoded = codec.readContent(padded(0x0a, [...field(0x12, current), ...field(0x12, legacy), 0x38, 0x09]), 9);
  assert.equal(decoded.text, '');
  assert.deepEqual(decoded.attachments.map(a => [a.remoteId, a.name, a.size, a.cdn]), [
    ['opaque_key', '.._example.bin', 6, 3], ['9007199254740995', 'attachment', 6, 0],
  ]);
  const invalid = [...core, ...field(0x7a, Buffer.from('../unsafe'))];
  assert.throws(() => codec.readContent(padded(0x0a, [...field(0x12, invalid), 0x38, 0x09]), 9), /attachment pointer/);
});

function encryptedDocumentFixture() {
  const key = Buffer.from(Array.from({ length: 64 }, (_, index) => index));
  const iv = Buffer.alloc(16, 0x2a);
  const contents = Buffer.from([0, 0xff, 0x36, 0, 0x52, 0x7a]);
  const paddedPlain = Buffer.alloc(541);
  contents.copy(paddedPlain);
  const cipher = crypto.createCipheriv('aes-256-cbc', key.subarray(0, 32), iv);
  const signed = Buffer.concat([iv, cipher.update(paddedPlain), cipher.final()]);
  const mac = crypto.createHmac('sha256', key.subarray(32)).update(signed).digest();
  const blob = Buffer.concat([signed, mac]);
  const digest = (data) => crypto.createHash('sha256').update(data).digest('base64');
  const pointer = { key: key.toString('base64'), digest: digest(blob), size: contents.length };
  return { contents, blob, pointer, digest };
}

function provideCiphertext(blob) {
  return async (write) => {
    for (let offset = 0; offset < blob.length; offset += 96 * 1024) {
      write(Uint8Array.from(blob.subarray(offset, offset + 96 * 1024)).buffer);
    }
  };
}

async function receiveAttachment(directory, account, pointer, download) {
  const contents = [];
  await withSignalAttachment(directory, account, pointer, download, async (attachment) => {
    await attachment.readTo((chunk) => contents.push(Buffer.from(chunk)));
    assert.equal(contents.reduce((total, chunk) => total + chunk.length, 0), attachment.size);
  });
  return Buffer.concat(contents);
}

test('Signal attachment verifies digest, MAC and declared length before exposing bytes', async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-signal-validate-'));
  t.after(() => fs.rmSync(directory, { recursive: true }));
  const account = 'a18c30ef-0876-4bae-a5a0-9b420b603743';
  const { contents, blob, pointer, digest } = encryptedDocumentFixture();
  const changed = Buffer.from(blob);
  changed[20] ^= 1;
  async function rejectBytes(bytes, metadata, error) {
    await assert.rejects(withSignalAttachment(directory, account, metadata, provideCiphertext(bytes),
      async () => assert.fail('Unverified bytes must not reach the consumer')), error);
    assert.deepEqual(fs.readdirSync(directory), []);
  }
  await rejectBytes(changed, pointer, /digest mismatch/);
  await rejectBytes(changed, { ...pointer, digest: digest(changed) }, /authentication failed/);
  await rejectBytes(blob.subarray(0, -1), pointer, /invalid Signal attachment length/i);
  await rejectBytes(blob, { ...pointer, size: 555 }, /invalid Signal attachment size/i);
  assert.deepEqual(await receiveAttachment(directory, account, pointer, provideCiphertext(blob)), contents);
});

test('the authenticated attachment cache holds ciphertext, survives a reopen, and is isolated per account', async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-signal-attachment-cache-'));
  t.after(() => {
    for (const file of fs.readdirSync(directory)) fs.unlinkSync(path.join(directory, file));
    fs.rmdirSync(directory);
  });
  const { contents, blob, pointer } = encryptedDocumentFixture();
  const account = 'a18c30ef-0876-4bae-a5a0-9b420b603743';
  const other = 'bf5215e8-c475-4b23-8c5b-b1bab258bca1';
  let requests = 0;
  const download = async (write) => { requests++; await provideCiphertext(blob)(write); };
  const offline = async () => { throw new Error('fixture offline'); };
  assert.deepEqual(await receiveAttachment(directory, account, pointer, download), contents);
  const cached = path.join(directory, fs.readdirSync(directory)[0]);
  assert.deepEqual(fs.readFileSync(cached), blob);
  assert.deepEqual(await receiveAttachment(directory, account, pointer, offline), contents);
  await assert.rejects(receiveAttachment(directory, other, pointer, offline), /fixture offline/);
  fs.writeFileSync(cached, Buffer.alloc(blob.length));
  assert.deepEqual(await receiveAttachment(directory, account, pointer, download), contents);
  assert.equal(requests, 2);
  assert.deepEqual(fs.readdirSync(directory), [path.basename(cached)]);
});

test('a block-aligned attachment validates its terminal padding before streaming plaintext', async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-signal-aligned-'));
  t.after(() => fs.rmSync(directory, { recursive: true }));
  const key = crypto.randomBytes(64);
  const iv = crypto.randomBytes(16);
  const contents = crypto.randomBytes(32);
  const cipher = crypto.createCipheriv('aes-256-cbc', key.subarray(0, 32), iv);
  const signed = Buffer.concat([iv, cipher.update(contents), cipher.final()]);
  const blob = Buffer.concat([signed, crypto.createHmac('sha256', key.subarray(32)).update(signed).digest()]);
  const pointer = { key: key.toString('base64'), digest: crypto.createHash('sha256').update(blob).digest('base64') };
  const account = 'a18c30ef-0876-4bae-a5a0-9b420b603743';
  assert.deepEqual(await receiveAttachment(directory, account, pointer, provideCiphertext(blob)), contents);
});

test('outgoing file uses the pinned Android cipher framing and sends its key only inside message content', async (t) => {
  const contents = Buffer.from('Signal attachment native interoperability');
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-signal-seal-'));
  t.after(() => fs.rmSync(directory, { recursive: true }));
  const sourcePath = path.join(directory, 'source.bin');
  const sealedPath = path.join(directory, 'sealed.bin');
  fs.writeFileSync(sourcePath, contents);
  const source = fs.openSync(sourcePath, 'r');
  const target = fs.openSync(sealedPath, 'w');
  let sealed;
  try { sealed = await sealSignalAttachment(source, target, contents.length); }
  finally { fs.closeSync(source); fs.closeSync(target); }
  const { key, digest } = sealed;
  const cipher = fs.readFileSync(sealedPath);
  const material = Buffer.from(key, 'base64');
  const authenticated = cipher.subarray(0, -32);
  const originalMac = crypto.createHmac('sha256', material.subarray(32)).update(authenticated).digest();
  assert.deepEqual(cipher.subarray(-32), originalMac);
  assert.equal(crypto.createHash('sha256').update(cipher).digest('base64'), digest);
  const decrypt = crypto.createDecipheriv('aes-256-cbc', material.subarray(0, 32), cipher.subarray(0, 16));
  const padded = Buffer.concat([decrypt.update(authenticated.subarray(16)), decrypt.final()]);
  assert.equal(padded.length, 541);
  assert.deepEqual(padded.subarray(0, contents.length), contents);
  assert.ok(padded.subarray(contents.length).every((byte) => byte === 0));
  assert.ok(!cipher.includes(contents));

  const draft = { destination: 'ignored-for-encoding', id: 'draft', remoteId: 'opaque-file-id', cdn: 2,
    name: 'Agenda.txt', size: contents.length, contentType: 'text/plain', key, digest, uploadPath: '/staged' };
  const inbound = codec.readContent(messageContent('', 9, draft), 9);
  assert.equal(inbound.text, '');
  assert.deepEqual(inbound.attachments, [{ remoteId: draft.remoteId, cdn: 2, name: draft.name,
    contentType: draft.contentType, size: contents.length, key, digest }]);
  assert.equal(codec.readContent(messageContent('still a text message', 9), 9).text, 'still a text message');
  assert.throws(() => messageContent('', 9), /Enter a Signal message/);
});

test('Signal attachment upload resumes at the acknowledged offset and reports an expired upload', async () => {
  const attempts = [];
  const http = {
    RequestMethod: { GET: 'GET', POST: 'POST', PUT: 'PUT' },
    HttpDataType: { STRING: 'string' },
    createHttp() {
      return {
        async request(url, options) {
          attempts.push({ url, options });
          if (url.endsWith('/form/upload')) {
            return { responseCode: 200, result: JSON.stringify({ cdn: 2, key: 'document-id', headers: {},
              signedUploadLocation: 'https://127.0.0.1:18784/attachment-start/document-id/capability' }) };
          }
          if (options.method === 'POST') {
            return { responseCode: 201,
              header: { Location: 'https://127.0.0.1:18784/attachment-upload/document-id/capability' } };
          }
          if (url.endsWith('/expired')) return { responseCode: 404 };
          if (options.header['Content-Range'] === 'bytes */6') return { responseCode: 308, header: { Range: 'bytes=0-2' } };
          assert.equal(options.header['Content-Range'], 'bytes 3-5/6');
          assert.deepEqual([...new Uint8Array(options.extraData)], [3, 4, 5]);
          return { responseCode: 200 };
        },
        destroy() {},
      };
    },
  };
  const { RegistrationTransport } = loadPlatformFile('RegistrationTransport.ets', {
    '@ohos.net.http': { default: http },
    './LocalIdentity': { LocalIdentity: class {} },
  });
  const transport = new RegistrationTransport('http://127.0.0.1:18783');
  const upload = await transport.openAttachmentUpload({ uuid: 'fixture-account' }, 'synthetic-password');
  assert.deepEqual(upload, { path: '/attachment-upload/document-id/capability', remoteId: 'document-id', cdn: 2 });
  const bytes = Uint8Array.from([0, 1, 2, 3, 4, 5]);
  const reads = [];
  const source = { length: bytes.length, read(offset, length) {
    reads.push([offset, length]);
    return bytes.slice(offset, offset + length).buffer;
  } };
  assert.equal(await transport.uploadAttachment(upload.path, source), true);
  assert.equal(await transport.uploadAttachment('/attachment-upload/document-id/expired', source), false);
  assert.deepEqual(reads, [[3, 3]]);
  assert.ok(attempts.every((attempt) => attempt.url.startsWith('http://127.0.0.1:18783/')));
  assert.match(attempts[0].options.header.Authorization, /^Basic /);
  assert.ok(attempts.slice(1).every((attempt) => attempt.options.header.Authorization === undefined));
});

test('native HTTP response chunks are consumed through the stream end event', async () => {
  let status = 200;
  let destroyed = false;
  const http = { RequestMethod: { GET: 'GET' }, createHttp() {
    const listeners = {};
    return {
      on(event, callback) { listeners[event] = callback; },
      async requestInStream() {
        listeners.dataReceive(Uint8Array.of(2).buffer);
        if (status === 200) {
          setImmediate(() => {
            listeners.dataReceive(Uint8Array.of(3).buffer);
            listeners.dataEnd();
          });
        }
        return status;
      },
      destroy() { destroyed = true; },
    };
  } };
  const { RegistrationTransport } = loadPlatformFile('RegistrationTransport.ets', {
    '@ohos.net.http': { default: http },
    './LocalIdentity': { LocalIdentity: class {} },
  });
  const transport = new RegistrationTransport('http://127.0.0.1:18783');
  const bytes = [];
  await transport.fetchAttachment({ remoteId: 'document' }, (chunk) => bytes.push(...new Uint8Array(chunk)));
  assert.deepEqual(bytes, [2, 3]);
  assert.equal(destroyed, true);
  await assert.rejects(transport.fetchAttachment({ remoteId: 'document' }, () => { throw new Error('Disk full'); }), /Disk full/);
  status = 404;
  await assert.rejects(transport.fetchAttachment({ remoteId: 'document' }, () => {}), /404/);
});

test('large picked documents are sealed and read by range with bounded file I/O', async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-signal-stream-'));
  t.after(() => fs.rmSync(directory, { recursive: true }));
  const account = '94ef51b4-6a21-4038-a7dc-93b834134bc4';
  const recipient = 'efd2a007-e123-4bb8-8466-c10897cf2fe4';
  const selected = path.join(directory, 'selected.bin');
  const plain = crypto.randomBytes(2 * ATTACHMENT_CHUNK_BYTES + 739);
  fs.writeFileSync(selected, plain);

  const readSizes = [];
  const partialFileSystem = { ...fileSystem, readSync(fd, data) {
    readSizes.push(data.byteLength);
    const bounded = new ArrayBuffer(Math.min(256 * 1024, data.byteLength));
    const count = fileSystem.readSync(fd, bounded);
    new Uint8Array(data).set(new Uint8Array(bounded, 0, count));
    return count;
  } };
  const state = { sessions: [{ sender: recipient }], attachmentDrafts: [], outbox: [] };
  const attachment = loadPlatformFile('SignalAttachment.ets', { '@ohos.file.fs': { default: partialFileSystem } });
  const { OutgoingSessions } = loadPlatformFile('OutgoingSessions.ets', {
    './SignalAttachment': attachment,
    '@ohos.file.fs': { default: partialFileSystem },
    './SignalSessionStore': { SignalSessionStore: class { async update(change) { return change(state); } } },
  });
  const outbox = new OutgoingSessions(directory, account, recipient);
  const draft = await outbox.stageAttachment(selected, 'selected.bin', 'application/octet-stream');
  const staged = path.join(directory, `signal.upload.${account}.${recipient}.enc`);
  const blob = fs.readFileSync(staged);
  assert.equal(draft.size, plain.length);
  assert.deepEqual(await receiveAttachment(directory, account, draft, provideCiphertext(blob)), plain);
  assert.ok(!fs.existsSync(staged + '.tmp'));
  await outbox.withStagedAttachment(draft, async (source) => {
    assert.equal(source.length, blob.length);
    assert.deepEqual(Buffer.from(source.read(ATTACHMENT_CHUNK_BYTES + 1, 731)),
      blob.subarray(ATTACHMENT_CHUNK_BYTES + 1, ATTACHMENT_CHUNK_BYTES + 732));
    assert.deepEqual(Buffer.from(source.read(0, 16)), blob.subarray(0, 16));
  });
  assert.equal(Math.max(...readSizes), ATTACHMENT_CHUNK_BYTES);
  const tampered = Buffer.from(blob);
  tampered[132] ^= 1;
  fs.writeFileSync(staged, tampered);
  await assert.rejects(outbox.withStagedAttachment(draft, async () => assert.fail('Corrupt file must not upload')), /damaged/);
});

test('discarding a pending file changes only the selected recipient draft and staged file', async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-signal-file-discard-'));
  t.after(() => {
    for (const file of fs.readdirSync(directory)) fs.unlinkSync(path.join(directory, file));
    fs.rmdirSync(directory);
  });
  const account = '94ef51b4-6a21-4038-a7dc-93b834134bc4';
  const canceled = '1e382ed1-23be-4cde-8d85-be3481b746d4';
  const other = 'efd2a007-e123-4bb8-8466-c10897cf2fe4';
  const sent = 'b47ebe97-5a97-472c-82a9-7840ae360995';
  const { blob } = encryptedDocumentFixture();
  const stagePath = (recipient) => path.join(directory, `signal.upload.${account}.${recipient}.enc`);
  for (const recipient of [canceled, other, sent]) fs.writeFileSync(stagePath(recipient), blob);
  const state = { attachmentDrafts: [{ destination: canceled }, { destination: other }], outbox: [{ destination: sent }] };
  const { OutgoingSessions } = loadPlatformFile('OutgoingSessions.ets', {
    './SignalSessionStore': { SignalSessionStore: class {
      async update(change) { return change(state); }
    } },
  });
  await new OutgoingSessions(directory, account, canceled).discardPendingAttachment();
  await new OutgoingSessions(directory, account, sent).discardPendingAttachment();
  assert.deepEqual(state, { attachmentDrafts: [{ destination: other }], outbox: [{ destination: sent }] });
  assert.ok(!fs.existsSync(stagePath(canceled)));
  assert.deepEqual(fs.readFileSync(stagePath(other)), blob);
  assert.deepEqual(fs.readFileSync(stagePath(sent)), blob);
});

test('borrowed recording descriptor is rewound, retained by its owner and sealed with the voice flag', async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'ltb-signal-recorded-'));
  const account = '94ef51b4-6a21-4038-a7dc-93b834134bc4';
  const recipient = 'efd2a007-e123-4bb8-8466-c10897cf2fe4';
  const source = path.join(directory, 'recording.aac');
  const bytes = crypto.randomBytes(8119);
  fs.writeFileSync(source, bytes);
  const fd = fs.openSync(source, 'r');
  t.after(() => { fileSystem.closeSync(fd); fs.rmSync(directory, { recursive: true }); });
  fileSystem.lseek(fd, bytes.length);
  const state = { sessions: [{ sender: recipient }], attachmentDrafts: [], outbox: [] };
  const { OutgoingSessions } = loadPlatformFile('OutgoingSessions.ets', {
    './SignalSessionStore': { SignalSessionStore: class { async update(change) { return change(state); } } },
  });
  const sessions = new OutgoingSessions(directory, account, recipient);
  const draft = await sessions.stageAttachmentFromDescriptor(fd, 'voice-message.aac', 'audio/aac', 1);
  assert.equal(fs.fstatSync(fd).size, bytes.length);
  assert.equal(draft.flags, 1);
  const staged = path.join(directory, `signal.upload.${account}.${recipient}.enc`);
  assert.deepEqual(await receiveAttachment(directory, account, draft, provideCiphertext(fs.readFileSync(staged))), bytes);
  await sessions.discardPendingAttachment('a-different-recording');
  assert.equal(state.attachmentDrafts.length, 1);
  assert.ok(fs.existsSync(staged));
  await sessions.discardPendingAttachment(draft.id);
  assert.equal(state.attachmentDrafts.length, 0);
  assert.ok(!fs.existsSync(staged));
});
