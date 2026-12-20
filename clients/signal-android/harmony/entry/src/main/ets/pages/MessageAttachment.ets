import { common } from '@kit.AbilityKit';
import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import image from '@ohos.multimedia.image';
import picker from '@ohos.file.picker';
import { RegistrationTransport } from '../platform/RegistrationTransport';
import { CONTROLLED_REGISTRATION_ORIGIN } from '../platform/RegistrationProfile';
import { AudioWaveforms } from '../platform/AudioWaveforms';
import { AttachmentAudioPlayer, AttachmentPlayback } from '../platform/AttachmentAudioPlayer';
import { AudioWaveformRecord, canReuseAudioWaveform, renderAudioWaveform, senderAudioWaveform } from '../core/AudioWaveform';
import { PORTABLE_WAVEFORMS_ENABLED, WAVEFORM_GENERATOR_VERSION } from '../platform/WaveformProfile';
import { MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES, MAX_ATTACHMENT_TEXT_PREVIEW_BYTES, SignalAttachmentPointer,
  VerifiedSignalAttachment, signalAttachmentImageMatches, signalAttachmentPreviewKind,
  withSignalAttachment, writeAttachmentChunk } from '../platform/SignalAttachment';

function hexBytes(bytes: Uint8Array): string {
  let value = '';
  for (const byte of bytes) value += byte.toString(16).padStart(2, '0');
  return value;
}

@Component
export struct MessageAttachment {
  @Prop @Watch('sourceChanged') pointer: SignalAttachmentPointer | null = null;
  @Prop @Watch('sourceChanged') owner: string = '';
  controlId: string = 'signal-message-attachment';
  @State private busy: boolean = false;
  @State private error: string = '';
  @State private text: string = '';
  @State private bitmap: image.PixelMap | null = null;
  @State private bars: number[] = [];
  @State private state: string = 'idle';
  @State private playbackPosition: number = 0;
  @State private duration: number = 0;
  private active: boolean = false;
  private sourceEpoch: number = 0;
  private sourceSignature: string = '';
  private transport: RegistrationTransport = new RegistrationTransport(CONTROLLED_REGISTRATION_ORIGIN);
  private player: AttachmentAudioPlayer = new AttachmentAudioPlayer((value: AttachmentPlayback) => {
    if (!this.active) return;
    this.state = value.state; this.playbackPosition = value.positionMs; this.duration = value.durationMs;
    if (value.error) this.error = value.error;
  });

  aboutToAppear(): void {
    this.active = true;
    this.resetSource();
  }

  private sourceChanged(): void {
    if (this.active && this.sourceSignature !== this.owner + '\n' + JSON.stringify(this.pointer)) this.resetSource();
  }

  private resetSource(): void {
    // This comparison remains private; it never becomes an ID, log or URL.
    // A parent refresh of unchanged data must not interrupt current playback.
    this.sourceSignature = this.owner + '\n' + JSON.stringify(this.pointer);
    this.sourceEpoch++;
    this.busy = false; this.error = ''; this.text = ''; this.bars = [];
    this.player.close().catch(() => {});
    const old = this.bitmap; this.bitmap = null;
    if (old) old.release().catch(() => {});
    if (this.pointer?.contentType.toLowerCase().startsWith('audio/')) {
      this.run(async () => { if (this.pointer) await this.waveform(this.pointer); });
    }
  }
  aboutToDisappear(): void {
    this.active = false;
    this.sourceEpoch++; this.busy = false;
    this.player.close().catch(() => {});
    const old = this.bitmap; this.bitmap = null;
    if (old) old.release().catch(() => {});
  }

  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }

  private current(ticket: number, owner: string): boolean {
    return this.active && this.sourceEpoch === ticket && this.owner === owner;
  }

  private playbackLabel(): string {
    if (this.busy && this.state === 'idle') return 'Loading audio';
    if (this.state === 'playing') return 'Playing';
    if (this.state === 'paused') return 'Paused';
    if (this.state === 'completed') return 'Playback ended';
    if (this.state === 'loading') return 'Loading audio';
    return 'Audio ready';
  }

  private async run(operation: () => Promise<void>): Promise<void> {
    if (this.busy) return;
    const ticket = this.sourceEpoch;
    this.busy = true; this.error = '';
    try { await operation(); }
    catch (error) { if (this.active && this.sourceEpoch === ticket) this.error = (error as Error).message || 'Could not open attachment'; }
    finally { if (this.sourceEpoch === ticket) this.busy = false; }
  }

  private async use(pointer: SignalAttachmentPointer,
    operation: (attachment: VerifiedSignalAttachment) => Promise<void>): Promise<void> {
    if (!this.owner) throw new Error('Sign in to open an attachment');
    await withSignalAttachment(this.context().filesDir, this.owner, pointer,
      write => this.transport.fetchAttachment(pointer, write), operation);
  }

  private async anonymousFile(pointer: SignalAttachmentPointer, ticket: number): Promise<fs.File> {
    const owner = this.owner;
    const nonce = hexBytes((await crypto.createRandom().generateRandom(12)).data);
    const path = this.context().cacheDir + '/signal-media-' + nonce;
    let opened: fs.File | null = null;
    try {
      await this.use(pointer, async attachment => {
        if (!this.current(ticket, owner)) throw new Error('Attachment account changed');
        opened = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
        // Unlink before writing any plaintext, including waveform generation.
        fs.unlinkSync(path);
        const descriptor = opened.fd;
        await attachment.readTo(chunk => writeAttachmentChunk(descriptor, chunk));
      });
      if (!this.current(ticket, owner) || !opened) throw new Error('Attachment was closed');
      const result = opened; opened = null;
      return result;
    } finally {
      if (opened) fs.closeSync(opened);
      if (fs.accessSync(path)) fs.unlinkSync(path);
    }
  }

  private async waveform(pointer: SignalAttachmentPointer): Promise<void> {
    const owner = this.owner;
    const ticket = this.sourceEpoch;
    const accountHash = crypto.createMd('SHA256');
    await accountHash.update({data: new util.TextEncoder().encodeInto(owner)});
    const directory = this.context().filesDir + '/waveforms-' + hexBytes((await accountHash.digest()).data);
    const digest = crypto.createMd('SHA256');
    await digest.update({data: new util.TextEncoder().encodeInto(owner + ':' + pointer.remoteId + ':' + pointer.digest)});
    const key = hexBytes((await digest.digest()).data);
    if (!this.current(ticket, owner)) return;
    const cache = new AudioWaveforms(directory, WAVEFORM_GENERATOR_VERSION);
    let record: AudioWaveformRecord | null = senderAudioWaveform(pointer.contentType,
      pointer.audioWaveform === undefined ? null : Uint8Array.from(pointer.audioWaveform), pointer.audioDurationSeconds);
    if (PORTABLE_WAVEFORMS_ENABLED && record) cache.write(key, record);
    else {
      record = cache.read(key);
      if (!record || !canReuseAudioWaveform(record, true, WAVEFORM_GENERATOR_VERSION === 8300 ? 100 : 46)) {
        const file = await this.anonymousFile(pointer, ticket);
        try {
          record = await cache.getFromDescriptor(key, file.fd);
          if (!this.current(ticket, owner)) return;
        } finally { fs.closeSync(file); }
      }
    }
    if (record && this.current(ticket, owner)) this.bars = renderAudioWaveform(record.bars);
  }

  private async play(pointer: SignalAttachmentPointer): Promise<void> {
    const owner = this.owner;
    const ticket = this.sourceEpoch;
    await this.player.close();
    if (!this.current(ticket, owner)) return;
    await this.waveform(pointer);
    if (!this.current(ticket, owner)) return;
    const file = await this.anonymousFile(pointer, ticket);
    await this.player.openFile(file); // Takes ownership immediately, even on error/cancellation.
    if (!this.current(ticket, owner)) return; // Lifecycle cancellation already closed this generation.
    await this.player.play();
  }

  private async preview(pointer: SignalAttachmentPointer): Promise<void> {
    const owner = this.owner;
    const ticket = this.sourceEpoch;
    const kind = signalAttachmentPreviewKind(pointer);
    if (kind === 'none') throw new Error('Save this file to open it');
    await this.use(pointer, async attachment => {
      const limit = kind === 'image' ? MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES : MAX_ATTACHMENT_TEXT_PREVIEW_BYTES;
      if (attachment.size > limit) throw new Error('Attachment exceeds preview limit');
      const bytes = new Uint8Array(attachment.size); let offset = 0;
      try {
        await attachment.readTo(chunk => { bytes.set(chunk, offset); offset += chunk.length; });
        if (!this.current(ticket, owner)) return;
        if (kind === 'text') this.text = util.TextDecoder.create('utf-8', {fatal: true}).decodeToString(bytes);
        else {
          if (!signalAttachmentImageMatches(pointer.contentType, bytes)) throw new Error('Attachment image type mismatch');
          const source = image.createImageSource(bytes.buffer);
          try {
            const size = (await source.getImageInfo()).size;
            if (size.width <= 0 || size.height <= 0 || size.width * size.height > 32 * 1024 * 1024)
              throw new Error('Attachment dimensions exceed preview limit');
            const scale = Math.min(1, 1024 / Math.max(size.width, size.height));
            const bitmap = await source.createPixelMap({desiredSize: {
              width: Math.max(1, Math.round(size.width * scale)), height: Math.max(1, Math.round(size.height * scale))}});
            if (this.current(ticket, owner)) { const old = this.bitmap; this.bitmap = bitmap; if (old) await old.release(); }
            else await bitmap.release();
          } finally { await source.release(); }
        }
      } finally { bytes.fill(0); }
    });
  }

  private async save(pointer: SignalAttachmentPointer): Promise<void> {
    const owner = this.owner;
    const ticket = this.sourceEpoch;
    const context = this.context();
    const options = new picker.DocumentSaveOptions(); options.newFileNames = [pointer.name];
    const locations = await new picker.DocumentViewPicker(context).save(options);
    if (!locations.length || !this.current(ticket, owner)) return;
    await this.use(pointer, async attachment => {
      if (!this.current(ticket, owner)) return;
      const file = fs.openSync(locations[0], fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try { await attachment.readTo(chunk => writeAttachmentChunk(file.fd, chunk)); }
      finally { fs.closeSync(file); }
    });
  }

  build() {
    Column({space: 8}) {
      if (this.pointer) {
        Text(this.pointer.name).id(this.controlId + '-name')
        if (((this.pointer.flags ?? 0) & 1) !== 0) {
          Text('Voice message').id(this.controlId + '-voice-message')
        }
        if (this.pointer.contentType.toLowerCase().startsWith('audio/')) {
          Button('Play audio').id(this.controlId + '-play').enabled(!this.busy)
            .onClick(() => this.run(async () => { if (this.pointer) await this.play(this.pointer); }))
          Button(this.state === 'playing' ? 'Pause' : 'Resume').id(this.controlId + '-toggle')
            .enabled(!this.busy && this.duration > 0).onClick(() => this.run(async () => {
              if (this.state === 'playing') await this.player.pause(); else await this.player.play();
            }))
          if (this.bars.length) {
            Row({space: 2}) {
              ForEach(this.bars, (value: number, index: number) => {
                Rect().width(3).height(Math.max(2, value * 36)).fill('#3A76F0')
              }, (_value: number, index: number) => String(index))
            }.id(this.controlId + '-waveform').height(40)
          }
          Text(this.playbackLabel()).id(this.controlId + '-state')
          if (this.duration > 0) {
            Text(String(Math.floor(this.playbackPosition / 1000)) + ' / ' + String(Math.floor(this.duration / 1000)) + ' s')
              .id(this.controlId + '-position')
          }
          Slider({value: this.playbackPosition, min: 0, max: Math.max(1, this.duration), step: 1})
            .id(this.controlId + '-seek').enabled(!this.busy && this.duration > 0)
            .onChange((value: number, mode: SliderChangeMode) => {
              if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.run(async () => this.player.seek(value));
            })
          Button('Stop').id(this.controlId + '-close').enabled(!this.busy && this.duration > 0)
            .onClick(() => this.run(async () => this.player.close()))
        } else {
          Button('Preview').id(this.controlId + '-preview').enabled(!this.busy)
            .onClick(() => this.run(async () => { if (this.pointer) await this.preview(this.pointer); }))
        }
        if (this.text) { Text(this.text).id(this.controlId + '-text').copyOption(CopyOptions.InApp) }
        if (this.bitmap) { Image(this.bitmap).id(this.controlId + '-image').width('100%').height(240).objectFit(ImageFit.Contain) }
        Button('Save file').id(this.controlId + '-save').enabled(!this.busy)
          .onClick(() => this.run(async () => { if (this.pointer) await this.save(this.pointer); }))
        if (this.error) { Text(this.error).id(this.controlId + '-error').fontColor('#A02020') }
      }
    }.width('100%').padding(8)
  }
}
