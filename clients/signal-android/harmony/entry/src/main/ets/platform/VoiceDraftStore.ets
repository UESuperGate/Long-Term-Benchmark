import fs from '@ohos.file.fs';
import util from '@ohos.util';
import asset from '@ohos.security.asset';
import { BusinessError } from '@ohos.base';
import { sealSignalAttachment, withSignalAttachment, SignalAttachmentPointer, writeAttachmentChunk } from './SignalAttachment';

export interface VoicePreview {
  namespace: string;
  attachment: SignalAttachmentPointer;
  peaks: number[];
  elapsed: number;
}

export class VoiceDraftStore {
  private alias: Uint8Array;
  private directory: string;
  constructor(directory: string, conversation: string) {
    this.directory = directory;
    this.alias = new util.TextEncoder().encodeInto('voice.preview.v1:' + conversation);
  }

  private query(): asset.AssetMap {
    const attributes: asset.AssetMap = new Map();
    attributes.set(asset.Tag.ALIAS, this.alias);
    return attributes;
  }

  async read(): Promise<VoicePreview | null> {
    const query = this.query();
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let rows: asset.AssetMap[];
    try { rows = await asset.query(query); }
    catch (error) {
      if ((error as BusinessError).code === 24000002) return null;
      throw error as Error;
    }
    if (!rows.length) return null;
    const bytes = rows[0].get(asset.Tag.SECRET) as Uint8Array;
    try {
      const value = JSON.parse(new util.TextDecoder('utf-8', { fatal: true }).decodeToString(bytes)) as VoicePreview;
      this.path(value);
      return value;
    } finally { bytes.fill(0); }
  }

  path(value: VoicePreview): string {
    if (!/^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(value.namespace) ||
      !/^[A-Za-z0-9+/]{43}=$/.test(value.attachment.digest)) throw new Error('Corrupted audio draft');
    return this.directory + '/signal.attachment.' + value.namespace + '.' +
      value.attachment.digest.slice(0, -1).replace(/\+/g, '-').replace(/\//g, '_') + '.enc';
  }

  async save(fd: number, peaks: number[], elapsed: number): Promise<void> {
    if (await this.read()) throw new Error('Discard the previous draft before recording');
    const namespace = util.generateRandomUUID(true).toLowerCase();
    const size = fs.statSync(fd).size;
    const temp = this.directory + '/voice-' + namespace + '.tmp';
    const out = fs.openSync(temp, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    let cleanup = temp;
    try {
      const sealed = await sealSignalAttachment(fd, out.fd, size);
      fs.fsyncSync(out.fd);
      const pointer: SignalAttachmentPointer = { contentType: 'audio/aac', name: 'voice.aac', remoteId: '',
        cdn: 0, size: size, flags: 1, digest: sealed.digest, key: sealed.key };
      const value: VoicePreview = { namespace: namespace, attachment: pointer, peaks: peaks, elapsed: elapsed };
      const path = this.path(value);
      fs.renameSync(temp, path);
      cleanup = path;
      const bytes = new util.TextEncoder().encodeInto(JSON.stringify(value));
      try {
        const attrs = this.query();
        attrs.set(asset.Tag.SECRET, bytes);
        attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
        await asset.add(attrs);
        cleanup = '';
      } finally { bytes.fill(0); }
    } finally {
      fs.closeSync(out);
      if (cleanup && fs.accessSync(cleanup)) fs.unlinkSync(cleanup);
    }
  }

  async open(value: VoicePreview): Promise<fs.File> {
    const temp = this.directory + '/preview-' + util.generateRandomUUID(true);
    const file = fs.openSync(temp, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    try {
      fs.unlinkSync(temp);
      await withSignalAttachment(this.directory, value.namespace, value.attachment,
        async () => { throw new Error('Recording missing or damaged'); },
        async attachment => attachment.readTo(chunk => writeAttachmentChunk(file.fd, chunk)));
      fs.lseek(file.fd, 0);
      return file;
    } catch (error) {
      fs.closeSync(file);
      throw error as Error;
    }
  }

  private archiveStore(id: string): VoiceDraftStore {
    const store = new VoiceDraftStore(this.directory, '');
    store.alias = new util.TextEncoder().encodeInto('voice.sent.v1:' + id);
    return store;
  }

  async archived(id: string): Promise<VoicePreview | null> {
    return this.archiveStore(id).read();
  }

  async archive(value: VoicePreview): Promise<void> {
    const current = await this.read();
    if (!current || current.namespace !== value.namespace) throw new Error('Draft changed');
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(current));
    try {
      const attrs = this.archiveStore(value.namespace).query();
      attrs.set(asset.Tag.SECRET, bytes);
      attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
      await asset.add(attrs);
    } finally { bytes.fill(0); }
  }

  async releaseDraft(value: VoicePreview): Promise<void> {
    if ((await this.read())?.namespace === value.namespace) await asset.remove(this.query());
  }

  async discard(value: VoicePreview): Promise<void> {
    const current = await this.read();
    if (current?.namespace !== value.namespace) throw new Error('Draft changed');
    const path = this.path(value);
    await asset.remove(this.query());
    if (fs.accessSync(path)) fs.unlinkSync(path);
  }
}
