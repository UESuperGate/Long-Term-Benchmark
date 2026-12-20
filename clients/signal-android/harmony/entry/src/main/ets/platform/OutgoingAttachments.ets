import { common } from '@kit.AbilityKit';
import crypto from '@ohos.security.cryptoFramework';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { OutgoingSessions } from './OutgoingSessions';
import { RegistrationState } from './RegistrationState';
import { RegistrationTransport } from './RegistrationTransport';
import { AudioWaveforms } from './AudioWaveforms';
import { AudioWaveformRecord } from '../core/AudioWaveform';
import { PORTABLE_WAVEFORMS_ENABLED } from './WaveformProfile';
import { ATTACHMENT_CHUNK_BYTES, SignalAttachmentDraft, SignalAttachmentPointer,
  VerifiedSignalAttachment, withSignalAttachment, writeAttachmentChunk } from './SignalAttachment';

export async function prepareAndUploadAttachment(context: common.UIAbilityContext, state: RegistrationState,
  sessions: OutgoingSessions, transport: RegistrationTransport): Promise<SignalAttachmentDraft> {
  const account = state.account;
  if (!account) throw new Error('Finish registration before sending a file');
  let draft = await sessions.pendingAttachment();
  if (!draft) throw new Error('The selected file is no longer pending');
  if (PORTABLE_WAVEFORMS_ENABLED && draft.contentType.toLowerCase().startsWith('audio/')) {
    draft = await sessions.prepareAudioWaveform(draft.id, async (audio: SignalAttachmentDraft): Promise<AudioWaveformRecord> => {
      const pointer: SignalAttachmentPointer = {remoteId: audio.remoteId || audio.id, cdn: audio.cdn,
        contentType: audio.contentType, name: audio.name, key: audio.key, digest: audio.digest, size: audio.size};
      let waveform: AudioWaveformRecord | null = null;
      await withSignalAttachment(context.filesDir, account.uuid, pointer, async (write) => {
        await sessions.withStagedAttachment(audio, async (source) => {
          for (let offset = 0; offset < source.length; offset += ATTACHMENT_CHUNK_BYTES) {
            write(source.read(offset, Math.min(ATTACHMENT_CHUNK_BYTES, source.length-offset)));
          }
        });
      }, async (verified: VerifiedSignalAttachment) => {
        const random = (await crypto.createRandom().generateRandom(12)).data;
        const name = new util.Base64Helper().encodeToStringSync(random).replace(/\+/g, '-').replace(/\//g, '_');
        const temporary = context.cacheDir + '/outgoing-waveform-' + name;
        const file = fs.openSync(temporary, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
        try {
          // Unlink before any plaintext is written. A kill closes the anonymous
          // descriptor; it cannot leave a visible plaintext cache file behind.
          fs.unlinkSync(temporary);
          await verified.readTo((chunk: Uint8Array) => writeAttachmentChunk(file.fd, chunk));
          const key = audio.digest.replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
          waveform = await new AudioWaveforms(context.filesDir + '/outgoing-waveforms-' + account.uuid)
            .getFromDescriptor(key, file.fd);
        } finally { fs.closeSync(file.fd); }
      });
      if (!waveform) throw new Error('Audio waveform was not generated');
      return waveform;
    });
  }
  if (!draft.uploadPath) {
    draft = await sessions.bindAttachmentUpload(draft.id, await transport.openAttachmentUpload(account, state.credentials.password));
  }
  const selected = draft;
  await sessions.withStagedAttachment(selected, async (source) => {
    if (await transport.uploadAttachment(selected.uploadPath, source)) return;
    const upload = await transport.openAttachmentUpload(account, state.credentials.password);
    const rebound = await sessions.bindAttachmentUpload(selected.id, upload, selected.uploadPath);
    if (!await transport.uploadAttachment(rebound.uploadPath, source)) throw new Error('Signal attachment upload expired');
    draft = rebound;
  });
  const ready = draft;
  const pointer: SignalAttachmentPointer = {remoteId: ready.remoteId, cdn: ready.cdn,
    contentType: ready.contentType, name: ready.name, key: ready.key, digest: ready.digest, size: ready.size,
    flags: ready.flags, audioWaveform: ready.audioWaveform, audioDurationSeconds: ready.audioDurationSeconds};
  // Retain our own ciphertext under the same authenticated cache identity used
  // by message previews. Sending must not require downloading our upload again.
  await withSignalAttachment(context.filesDir, account.uuid, pointer, async (write) => {
    await sessions.withStagedAttachment(ready, async (source) => {
      for (let offset = 0; offset < source.length; offset += ATTACHMENT_CHUNK_BYTES) {
        write(source.read(offset, Math.min(ATTACHMENT_CHUNK_BYTES, source.length-offset)));
      }
    });
  }, async (_verified: VerifiedSignalAttachment) => {});
  return draft;
}
