import { common } from '@kit.AbilityKit';
import { CONTROLLED_REGISTRATION_ORIGIN } from '../platform/RegistrationProfile';
import { IncomingEnvelope, RegisteredAccount, RegistrationTransport, VerificationSession } from '../platform/RegistrationTransport';
import { RegistrationState, RegistrationStateStore } from '../platform/RegistrationState';
import { IdentityNamespace, LocalIdentity } from '../platform/LocalIdentity';
import { PublicOneTimeBatch } from '../platform/OneTimePreKeys';
import { OutgoingSessions, sessionDestination } from '../platform/OutgoingSessions';
import { prepareAndUploadAttachment } from '../platform/OutgoingAttachments';
import { IncomingMessages } from '../platform/IncomingMessages';
import { ReceivedText } from '../platform/SignalSessionStore';
import { ATTACHMENT_CHUNK_BYTES, MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES, MAX_ATTACHMENT_TEXT_PREVIEW_BYTES, SignalAttachmentPointer, SignalAttachmentDraft,
  VerifiedSignalAttachment, signalAttachmentImageMatches, signalAttachmentPreviewKind, withSignalAttachment,
  writeAttachmentChunk } from '../platform/SignalAttachment';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import fs from '@ohos.file.fs';
import fileUri from '@ohos.file.fileuri';
import picker from '@ohos.file.picker';
import uniformTypeDescriptor from '@ohos.data.uniformTypeDescriptor';
import image from '@ohos.multimedia.image';
import { AudioWaveforms } from '../platform/AudioWaveforms';
import { AudioWaveformRecord, renderAudioWaveform, senderAudioWaveform } from '../core/AudioWaveform';
import { PORTABLE_WAVEFORMS_ENABLED, WAVEFORM_GENERATOR_VERSION } from '../platform/WaveformProfile';
import { AttachmentAudioPlayer, AttachmentPlayback } from '../platform/AttachmentAudioPlayer';

async function batchFingerprint(batch: PublicOneTimeBatch | null): Promise<string> {
  if (!batch) return '';
  const md = crypto.createMd('SHA256');
  await md.update({ data: new util.TextEncoder().encodeInto(JSON.stringify(batch)) });
  return new util.Base64Helper().encodeToStringSync((await md.digest()).data);
}

@Component
export struct ControlledRegistration {
  onBack: () => void = () => {};
  private transport: RegistrationTransport = new RegistrationTransport(CONTROLLED_REGISTRATION_ORIGIN);
  private store: RegistrationStateStore = new RegistrationStateStore(CONTROLLED_REGISTRATION_ORIGIN);
  private saved: RegistrationState | null = null;
  @State private account: RegisteredAccount | null = null;
  @State private session: VerificationSession | null = null;
  @State private number: string = '';
  @State private code: string = '';
  @State private busy: boolean = false;
  @State private error: string = '';
  @State private aciOneTime: string = '';
  @State private pniOneTime: string = '';
  @State private ecCount: number = 0;
  @State private kyberCount: number = 0;
  @State private uploaded: boolean = false;
  @State private refillStatus: string = '';
  @State private recipient: string = '';
  @State private claimMessage: string = '';
  @State private outgoingSession: string = '';
  @State private messageText: string = '';
  @State private messagePending: boolean = false;
  @State private filePending: boolean = false;
  @State private messageStatus: string = '';
  @State private receivedText: string = '';
  @State private receivedAttachments: SignalAttachmentPointer[] = [];
  @State private attachmentStatus: string = '';
  @State private attachmentPreview: string = '';
  @State private attachmentImage: image.PixelMap | null = null;
  @State private attachmentImageName: string = '';
  @State private attachmentWaveform: number[] = [];
  private attachmentViewActive: boolean = false;
  @State private audioState: string = 'idle';
  @State private audioPositionMs: number = 0;
  @State private audioDurationMs: number = 0;
  private audioSequence: number = 0;
  private audioPlayer: AttachmentAudioPlayer = new AttachmentAudioPlayer((value: AttachmentPlayback) => {
    if (!this.attachmentViewActive) return;
    this.audioState = value.state; this.audioPositionMs = value.positionMs; this.audioDurationMs = value.durationMs;
    if (value.error) this.error = value.error;
  });

  aboutToAppear(): void {
    this.attachmentViewActive = true;
    this.restore();
  }

  aboutToDisappear(): void {
    this.attachmentViewActive = false;
    this.clearAttachmentPreview();
  }

  private async run(operation: () => Promise<void>): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    this.error = '';
    try { await operation(); }
    catch (error) { this.error = (error as Error).message || 'Signal registration failed'; }
    finally { this.busy = false; }
  }

  private restore(): void {
    this.run(async () => {
      const saved = await this.store.read();
      if (!saved) return;
      this.saved = saved;
      this.number = saved.credentials.number;
      this.account = saved.account;
      if (saved.account) {
        await this.readPreKeys(false);
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const aci = await new IncomingMessages(context.filesDir, saved.account.uuid, 'aci').latest();
        const pni = await new IncomingMessages(context.filesDir, saved.account.uuid, 'pni').latest();
        this.showReceived(pni && (!aci || pni.timestamp > aci.timestamp) ? pni : aci);
      }
      if (saved.sessionId && !saved.account) this.session = await this.transport.status(saved.sessionId);
    });
  }

  private start(): void {
    this.run(async () => {
      const number = this.number.trim();
      if (!/^\+[1-9][0-9]{7,14}$/.test(number)) throw new Error('Enter an international phone number');
      const saved = this.saved ?? await this.store.create(number);
      this.saved = saved;
      this.number = saved.credentials.number;
      const session = saved.sessionId ? await this.transport.status(saved.sessionId) : await this.transport.start(this.number);
      saved.sessionId = session.id;
      await this.store.write(saved);
      this.session = session;
    });
  }

  private requestCode(): void {
    this.run(async () => {
      const session = this.session;
      if (session) this.session = await this.transport.requestCode(session.id);
    });
  }

  private submitCode(): void {
    this.run(async () => {
      const session = this.session;
      if (!session) return;
      this.session = await this.transport.submitCode(session.id, this.code.trim());
      this.code = '';
      if (!this.session.verified) this.error = 'Verification code rejected';
    });
  }

  private register(): void {
    this.run(async () => {
      const saved = this.saved;
      const session = this.session;
      if (!saved || !session) return;
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const account = await this.transport.register(session, saved.credentials, context.filesDir);
      const bound: RegistrationState = { credentials: saved.credentials, sessionId: saved.sessionId, account };
      await this.store.write(bound);
      this.saved = bound;
      this.account = account;
    });
  }

  private async readPreKeys(create: boolean): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const aci = new LocalIdentity('aci');
    const pni = new LocalIdentity('pni');
    const aciBatch = create ? await aci.initializeOneTimePreKeys(context.filesDir) :
      await aci.storedOneTimePreKeys(context.filesDir);
    const pniBatch = create ? await pni.initializeOneTimePreKeys(context.filesDir) :
      await pni.storedOneTimePreKeys(context.filesDir);
    if (!aciBatch || !pniBatch) return;
    this.aciOneTime = await batchFingerprint(aciBatch);
    this.pniOneTime = await batchFingerprint(pniBatch);
    this.ecCount = aciBatch.ec.length + pniBatch.ec.length;
    this.kyberCount = aciBatch.kyber.length + pniBatch.kyber.length;
  }

  private publishPreKeys(): void {
    this.run(async () => {
      const state = this.saved;
      if (!state || !state.account) throw new Error('Register the Signal test account first');
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const aci = await new LocalIdentity('aci').storedOneTimePreKeys(context.filesDir);
      const pni = await new LocalIdentity('pni').storedOneTimePreKeys(context.filesDir);
      if (!aci || !pni) throw new Error('Prepare one-time pre-keys before uploading');
      await this.transport.publishOneTimePreKeys(state.account, state.credentials.password, 'aci', aci);
      await this.transport.publishOneTimePreKeys(state.account, state.credentials.password, 'pni', pni);
      this.uploaded = true;
    });
  }

  private syncPreKeySupply(): void {
    this.run(async () => {
      const saved = this.saved;
      const account = saved?.account;
      if (!saved || !account) throw new Error('Register the Signal test account first');
      const password = saved.credentials.password;
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const namespaces: IdentityNamespace[] = ['aci', 'pni'];
      this.refillStatus = '';
      let changed = false;
      for (const namespace of namespaces) {
        const counts = await this.transport.oneTimeKeyCounts(account, password, namespace);
        const refilled = await new LocalIdentity(namespace).refillOneTimePreKeys(
          context.filesDir, counts.count, counts.pqCount, async (batch: PublicOneTimeBatch): Promise<void> => {
            await this.transport.publishOneTimePreKeys(account, password, namespace, batch);
          });
        if (refilled) changed = true;
      }
      this.refillStatus = changed ? 'One-time pre-key supply replenished' : 'One-time pre-key supply is sufficient';
    });
  }

  private openRecipientSession(): void {
    this.run(async () => {
      const state = this.saved;
      if (!state || !state.account) throw new Error('Register the Signal test account first');
      this.claimMessage = '';
      this.outgoingSession = '';
      this.messagePending = false;
      this.filePending = false;
      this.messageStatus = '';
      const destination = sessionDestination(this.recipient.trim());
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const sessions = new OutgoingSessions(context.filesDir, state.account.uuid.toLowerCase(), destination);
      const existing = await sessions.restore();
      if (existing) {
        this.outgoingSession = 'Restored ' + existing + ' encrypted Signal device session';
        this.messagePending = (await sessions.pendingMessage()) !== null;
        this.filePending = (await sessions.pendingAttachment()) !== null;
        return;
      }
      const bundle = await this.transport.claimRemotePreKeys(state.account, state.credentials.password, destination);
      this.claimMessage = 'Verified ' + bundle.devices.length + ' recipient device key bundle';
      const count = await sessions.establish(state.credentials.registrationId, bundle);
      this.outgoingSession = 'Established ' + count + ' encrypted Signal device session';
    });
  }

  private sendMessage(): void {
    this.run(async () => {
      const state = this.saved;
      if (!state || !state.account) throw new Error('Register the Signal test account first');
      const destination = sessionDestination(this.recipient.trim());
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const sessions = new OutgoingSessions(context.filesDir, state.account.uuid.toLowerCase(), destination);
      this.messageStatus = '';
      const envelope = await sessions.pendingMessage() ?? await sessions.queueText(state.credentials.registrationId, this.messageText);
      this.messagePending = true;
      this.messageText = '';
      await this.transport.sendEncrypted(state.account, state.credentials.password, envelope);
      await sessions.acknowledge(envelope.timestamp);
      this.messagePending = false;
      this.messageStatus = 'Encrypted test message sent';
    });
  }

  private sendAttachment(): void {
    this.run(async () => {
      const state = this.saved;
      if (!state || !state.account) throw new Error('Register the Signal test account first');
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const sessions = new OutgoingSessions(context.filesDir, state.account.uuid, sessionDestination(this.recipient.trim()));
      let draft = await sessions.pendingAttachment();
      if (!draft) {
        const options = new picker.DocumentSelectOptions();
        options.maxSelectNumber = 1;
        const documents = await new picker.DocumentViewPicker(context).select(options);
        if (!documents.length) return;
        const name = new fileUri.FileUri(documents[0]).name;
        const extensionIndex = name.lastIndexOf('.');
        let mime = 'application/octet-stream';
        if (extensionIndex >= 0) {
          const type = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(name.substring(extensionIndex));
          if (type) mime = uniformTypeDescriptor.getTypeDescriptor(type).mimeTypes[0] ?? mime;
        }
        draft = await sessions.stageAttachment(documents[0], name, mime);
      }
      this.filePending = true;
      this.messageStatus = '';
      const account = state.account;
      draft = await prepareAndUploadAttachment(context, state, sessions, this.transport);
      const envelope = await sessions.queueAttachment(state.credentials.registrationId, draft.id);
      this.filePending = false;
      this.messagePending = true;
      await this.transport.sendEncrypted(state.account, state.credentials.password, envelope);
      await sessions.acknowledge(envelope.timestamp);
      this.messagePending = false;
      this.messageStatus = 'Encrypted file sent';
    });
  }

  private discardPendingAttachment(): void {
    this.run(async () => {
      const account = this.saved?.account;
      if (!account) throw new Error('Register the Signal test account first');
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const sessions = new OutgoingSessions(context.filesDir, account.uuid, sessionDestination(this.recipient.trim()));
      await sessions.discardPendingAttachment();
      this.filePending = false;
      this.messagePending = (await sessions.pendingMessage()) !== null;
      this.messageStatus = '';
    });
  }

  private readInbox(): void {
    this.run(async () => {
      const state = this.saved;
      if (!state || !state.account) throw new Error('Register the Signal test account first');
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      let latest: ReceivedText | null = null;
      let inbox: IncomingEnvelope[];
      try { inbox = await this.transport.encryptedInbox(state.account, state.credentials.password); }
      catch (error) { throw new Error(`Could not fetch the Signal inbox. ${(error as Error).message}`); }
      for (const envelope of inbox) {
        const pni = envelope.destinationUuid === 'PNI:' + state.account.pni;
        const receiver = new IncomingMessages(context.filesDir, state.account.uuid, pni ? 'pni' : 'aci',
          PORTABLE_WAVEFORMS_ENABLED, pni ? 'PNI:' + state.account.pni : state.account.uuid);
        const registration = pni ? state.credentials.pniRegistrationId : state.credentials.registrationId;
        const received = await receiver.accept(envelope, registration);
        try { await this.transport.acknowledgeIncoming(state.account, state.credentials.password, envelope.id); }
        catch (error) { throw new Error(`Could not acknowledge the Signal message. ${(error as Error).message}`); }
        if (received && (!latest || latest.timestamp < received.timestamp)) latest = received;
      }
      if (latest) this.showReceived(latest);
    });
  }

  private showReceived(message: ReceivedText | null): void {
    this.receivedText = message?.text ?? '';
    this.receivedAttachments = message?.attachments ?? [];
    this.attachmentStatus = '';
    this.clearAttachmentPreview();
  }

  private clearAttachmentPreview(): void {
    this.audioPlayer.close().catch(() => {});
    this.attachmentWaveform = [];
    this.attachmentPreview = '';
    const previous = this.attachmentImage;
    this.attachmentImage = null;
    this.attachmentImageName = '';
    if (previous) previous.release().catch(() => {});
  }

  private playAttachment(pointer: SignalAttachmentPointer): void {
    this.run(async () => {
      const owner = this.saved?.account?.uuid;
      if (!owner || !pointer.contentType.startsWith('audio/')) throw new Error('Select an audio attachment');
      this.clearAttachmentPreview();
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const path = context.cacheDir + '/signal-audio-' + Date.now() + '-' + (++this.audioSequence) + '.media';
      let retained = false;
      let file: fs.File | null = null;
      try {
        await this.useAttachment(pointer,async (attachment: VerifiedSignalAttachment) => {
          file = fs.openSync(path,fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
          fs.unlinkSync(path);
          const descriptor = file.fd;
          await attachment.readTo((chunk: Uint8Array) => writeAttachmentChunk(descriptor,chunk));
        });
        if (!this.attachmentViewActive || this.saved?.account?.uuid !== owner) throw new Error('Audio attachment account changed');
        if (file === null) throw new Error('Audio attachment descriptor is missing');
        const transferred = file;
        file = null;
        await this.audioPlayer.openFile(transferred);
        if (!this.attachmentViewActive || this.saved?.account?.uuid !== owner) throw new Error('Audio attachment account changed');
        await this.audioPlayer.play();
        retained = true;
      } finally {
        if (file) fs.closeSync(file);
        if (!retained) {
          await this.audioPlayer.close();
          if (fs.accessSync(path)) fs.unlinkSync(path);
        }
      }
    });
  }

  private toggleAudio(): void {
    this.run(async () => {
      if (this.audioState === 'playing') await this.audioPlayer.pause();
      else await this.audioPlayer.play();
    });
  }

  private previewAudioWaveform(pointer: SignalAttachmentPointer): void {
    this.run(async () => {
      const account = this.saved?.account;
      if (!account) throw new Error('Sign in to read audio');
      this.clearAttachmentPreview();
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const md = crypto.createMd('SHA256');
      await md.update({data: new util.TextEncoder().encodeInto(account.uuid)});
      const accountDigest = (await md.digest()).data;
      let accountKey = '';
      for (let i = 0; i < accountDigest.length; i++) accountKey += accountDigest[i].toString(16).padStart(2, '0');
      const attachmentMd = crypto.createMd('SHA256');
      await attachmentMd.update({data: new util.TextEncoder().encodeInto(account.uuid + ':' + pointer.remoteId + ':' + pointer.digest)});
      const digest = (await attachmentMd.digest()).data;
      let key = '';
      for (let i = 0; i < digest.length; i++) key += digest[i].toString(16).padStart(2, '0');
      const temporary = context.cacheDir + '/waveform-' + key + '.audio';
      const store = new AudioWaveforms(context.filesDir + '/waveforms-' + accountKey, WAVEFORM_GENERATOR_VERSION);
      const record = senderAudioWaveform(pointer.contentType,
        pointer.audioWaveform === undefined ? null : Uint8Array.from(pointer.audioWaveform), pointer.audioDurationSeconds);
      if (PORTABLE_WAVEFORMS_ENABLED && record !== null) {
        store.write(key, record);
        if (this.attachmentViewActive && this.saved?.account?.uuid === account.uuid) {
          this.attachmentWaveform = renderAudioWaveform(record.bars);
        }
        return;
      }
      try {
        await this.useAttachment(pointer, async (attachment: VerifiedSignalAttachment) => {
          const file = fs.openSync(temporary, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
          try { await attachment.readTo((chunk: Uint8Array) => writeAttachmentChunk(file.fd, chunk)); }
          finally { fs.closeSync(file.fd); }
          const waveform = await store.get(key, temporary);
          if (this.attachmentViewActive && this.saved?.account?.uuid === account.uuid) {
            this.attachmentWaveform = renderAudioWaveform(waveform.bars);
          }
        });
      } finally { if (fs.accessSync(temporary)) fs.unlinkSync(temporary); }
    });
  }

  private previewAttachment(pointer: SignalAttachmentPointer): void {
    this.run(async () => {
      this.clearAttachmentPreview();
      const kind = signalAttachmentPreviewKind(pointer);
      if (kind === 'none') return;
      await this.useAttachment(pointer, async (attachment: VerifiedSignalAttachment) => {
        const limit = kind === 'image' ? MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES : MAX_ATTACHMENT_TEXT_PREVIEW_BYTES;
        if (attachment.size > limit) throw new Error('Signal attachment is too large to preview');
        const plain = new Uint8Array(attachment.size);
        let offset = 0;
        try {
          await attachment.readTo((chunk: Uint8Array) => { plain.set(chunk, offset); offset += chunk.length; });
          if (!this.attachmentViewActive) return;
          if (kind === 'text') {
            this.attachmentPreview = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(plain);
          } else {
            await this.decodeAttachmentImage(pointer, plain);
          }
        } finally { plain.fill(0); }
      });
    });
  }

  private async decodeAttachmentImage(pointer: SignalAttachmentPointer, plain: Uint8Array): Promise<void> {
    if (!signalAttachmentImageMatches(pointer.contentType, plain)) throw new Error('Signal attachment image type mismatch');
    const source = image.createImageSource(plain.buffer);
    try {
      const size = (await source.getImageInfo()).size;
      if (size.width <= 0 || size.height <= 0 || size.width * size.height > 32 * 1024 * 1024) {
        throw new Error('Signal attachment image dimensions exceed the preview limit');
      }
      const scale = Math.min(1, 1024 / Math.max(size.width, size.height));
      const bitmap = await source.createPixelMap({ desiredSize: {
        width: Math.max(1, Math.round(size.width * scale)), height: Math.max(1, Math.round(size.height * scale)),
      } });
      if (this.attachmentViewActive) {
        this.attachmentImageName = pointer.name;
        this.attachmentImage = bitmap;
      } else {
        await bitmap.release();
      }
    } finally {
      await source.release();
    }
  }

  private async useAttachment(pointer: SignalAttachmentPointer, use: (attachment: VerifiedSignalAttachment) => Promise<void>): Promise<void> {
    const account = this.saved?.account;
    if (!account) throw new Error('Register the Signal test account first');
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await withSignalAttachment(context.filesDir, account.uuid, pointer,
      (write: (chunk: ArrayBuffer) => void) => this.transport.fetchAttachment(pointer, write), use);
  }

  private saveAttachment(pointer: SignalAttachmentPointer): void {
    this.run(async () => {
      this.attachmentStatus = '';
      await this.useAttachment(pointer, async (attachment: VerifiedSignalAttachment) => {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const options = new picker.DocumentSaveOptions();
        options.newFileNames = [pointer.name];
        const locations = await new picker.DocumentViewPicker(context).save(options);
        if (!locations.length) return;
        const file = fs.openSync(locations[0], fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
        try { await attachment.readTo((chunk: Uint8Array) => writeAttachmentChunk(file.fd, chunk)); }
        finally { fs.closeSync(file); }
        this.attachmentStatus = 'Attachment saved';
      });
    });
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Button('Back').id('signal-registration-back').enabled(!this.busy).onClick(this.onBack)
        Text('Signal test registration').fontSize(24).fontWeight(FontWeight.Medium)
        Text('Use a test phone number with the local verification service.')
        if (this.account) {
          Text('Test account registered').id('signal-registration-complete')
          Text(this.account.number).id('signal-registration-number-bound')
          Text(this.account.uuid).id('signal-registration-aci')
          Text(this.account.pni).id('signal-registration-pni')
          Button('Read encrypted inbox').id('signal-inbox-read').enabled(!this.busy).onClick(() => this.readInbox())
          if (this.receivedText) Text(this.receivedText).id('signal-inbox-text')
          ForEach(this.receivedAttachments, (pointer: SignalAttachmentPointer, index: number) => {
            if (pointer.contentType.startsWith('audio/')) {
              Button(`Play ${pointer.name}`).id('signal-attachment-play-' + index).enabled(!this.busy)
                .onClick(() => this.playAttachment(pointer))
              Button(`Waveform ${pointer.name}`).id('signal-attachment-waveform-' + index).enabled(!this.busy)
                .onClick(() => this.previewAudioWaveform(pointer))
            }
            if (signalAttachmentPreviewKind(pointer) !== 'none') {
              Button(`Preview ${pointer.name}`).id('signal-attachment-preview-' + index).enabled(!this.busy)
                .onClick(() => this.previewAttachment(pointer))
            }
            Button(`Save ${pointer.name}`).id('signal-attachment-save-' + index).enabled(!this.busy)
              .onClick(() => this.saveAttachment(pointer))
          }, (pointer: SignalAttachmentPointer, index: number) => pointer.remoteId + ':' + index)
          if (this.attachmentWaveform.length > 0) {
            Row({space: 2}) {
              ForEach(this.attachmentWaveform, (height: number) => {
                Rect().width(4).height(Math.max(2, height * 50)).fill('#5678a8')
              })
            }.height(54).id('signal-attachment-waveform')
          }
          if (this.audioState !== 'idle') {
            Text(this.audioState).id('signal-audio-state')
            Text(`${Math.floor(this.audioPositionMs / 1000)} / ${Math.floor(this.audioDurationMs / 1000)} s`)
              .id('signal-audio-position')
            Slider({value:this.audioPositionMs,min:0,max:Math.max(1,this.audioDurationMs),step:1})
              .id('signal-audio-seek').enabled(!this.busy && this.audioDurationMs > 0)
              .onChange((value: number, mode: SliderChangeMode) => {
                if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                  try { this.audioPlayer.seek(value); } catch(error) { this.error = (error as Error).message; }
                }
              })
            Button(this.audioState === 'playing' ? 'Pause' : 'Resume').id('signal-audio-toggle')
              .enabled(!this.busy && this.audioDurationMs > 0).onClick(() => this.toggleAudio())
            Button('Close audio').id('signal-audio-close').onClick(() => this.clearAttachmentPreview())
          }
          if (this.attachmentPreview) Text(this.attachmentPreview).id('signal-attachment-preview-text')
          if (this.attachmentImage) {
            Image(this.attachmentImage).id('signal-attachment-preview-image')
              .width('100%').height(260).objectFit(ImageFit.Contain).accessibilityText(this.attachmentImageName)
          }
          if (this.attachmentStatus) Text(this.attachmentStatus).id('signal-attachment-status')
          if (this.aciOneTime && this.pniOneTime) {
            Text(`${this.ecCount} EC and ${this.kyberCount} Kyber one-time pre-keys`).id('signal-one-time-count')
            Text(this.aciOneTime).id('signal-aci-one-time-batch')
            Text(this.pniOneTime).id('signal-pni-one-time-batch')
            if (this.uploaded) {
              Text('One-time pre-keys uploaded').id('signal-one-time-uploaded')
            } else {
              Button('Upload one-time pre-keys').id('signal-one-time-upload').enabled(!this.busy)
                .onClick(() => this.publishPreKeys())
            }
            Button('Check one-time pre-key supply').id('signal-one-time-refill').enabled(!this.busy)
              .onClick(() => this.syncPreKeySupply())
            if (this.refillStatus) Text(this.refillStatus).id('signal-one-time-refill-result')
            TextInput({ placeholder: 'Test recipient ID', text: this.recipient }).id('signal-prekey-recipient')
              .enabled(!this.busy).onChange((value: string) => {
                this.recipient = value;
                this.claimMessage = '';
                this.outgoingSession = '';
                this.messagePending = false;
                this.filePending = false;
                this.messageStatus = '';
              })
            Button('Open test recipient session').id('signal-prekey-claim').enabled(!this.busy && !!this.recipient.trim())
              .onClick(() => this.openRecipientSession())
            if (this.claimMessage) Text(this.claimMessage).id('signal-prekey-claim-result')
            if (this.outgoingSession) Text(this.outgoingSession).id('signal-outgoing-session-result')
            if (this.outgoingSession) {
              if (!this.messagePending && !this.filePending) {
                TextInput({ text: this.messageText, placeholder: 'Test message' }).id('signal-outbox-text')
                  .enabled(!this.busy).onChange((value: string) => this.messageText = value)
              }
              Button(this.messagePending ? 'Retry encrypted message' : 'Send encrypted message').id('signal-outbox-send')
                .enabled(!this.busy && !this.filePending && (this.messagePending || !!this.messageText.trim())).onClick(() => this.sendMessage())
              if (!this.messagePending) {
                Button(this.filePending ? 'Retry encrypted file' : 'Send encrypted file').id('signal-outbox-file')
                  .enabled(!this.busy).onClick(() => this.sendAttachment())
                if (this.filePending) {
                  Button('Discard pending file').id('signal-outbox-discard-file')
                    .enabled(!this.busy).onClick(() => this.discardPendingAttachment())
                }
              }
              if (this.messageStatus) Text(this.messageStatus).id('signal-outbox-result')
            }
          } else {
            Button('Prepare one-time pre-keys').id('signal-one-time-create').enabled(!this.busy)
              .onClick(() => this.run(() => this.readPreKeys(true)))
          }
        } else if (this.session?.verified) {
          Text('Phone number verified').id('signal-registration-verified')
          Button('Register test account').id('signal-registration-submit').enabled(!this.busy)
            .onClick(() => this.register())
        } else if (this.session) {
          Text(this.number)
          Button('Request test code').id('signal-registration-request-code')
            .enabled(this.session.allowedToRequestCode && !this.busy).onClick(() => this.requestCode())
          if (this.session.nextVerificationAttempt !== null) {
            TextInput({ placeholder: 'Six-digit code', text: this.code }).id('signal-registration-code-input')
              .type(InputType.Number).maxLength(6).enabled(!this.busy).onChange((value: string) => this.code = value)
            Button('Verify code').id('signal-registration-verify').enabled(!this.busy)
              .onClick(() => this.submitCode())
          }
        } else {
          TextInput({ placeholder: 'International test number', text: this.number }).id('signal-registration-number-input')
            .enabled(!this.busy && !this.saved).onChange((value: string) => this.number = value)
          Button('Continue').id('signal-registration-start').enabled(!this.busy).onClick(() => this.start())
        }
        if (this.error) Text(this.error).id('signal-registration-error').fontColor('#8A1F11')
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }
}
