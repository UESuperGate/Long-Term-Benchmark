import fs from '@ohos.file.fs';
import native from 'libsignalprobe.so';
import { AudioWaveformRecord, canReuseAudioWaveform, decodeAudioWaveform, encodeAudioWaveform } from '../core/AudioWaveform';

interface DecodedWaveform { durationUs: number; bars: number[]; senderProvided: boolean; }

// The directory must belong to the active account's private attachment storage.
export class AudioWaveforms {
  private pending: Map<string, Promise<AudioWaveformRecord>> = new Map();
  private directory: string;
  private generatorVersion: number;
  constructor(directory: string, generatorVersion: number = 8300) {
    if (![7402,8284,8300].includes(generatorVersion)) throw new Error('Unknown waveform profile');
    this.generatorVersion = generatorVersion;
    this.directory = directory;
    if (!fs.accessSync(directory)) fs.mkdirSync(directory);
  }

  private path(attachmentId: string): string {
    if (!/^[a-zA-Z0-9_-]{1,128}$/.test(attachmentId)) throw new Error('Invalid attachment ID');
    return this.directory + '/' + attachmentId + '.waveform';
  }

  read(attachmentId: string): AudioWaveformRecord | null {
    const path = this.path(attachmentId);
    if (!fs.accessSync(path)) return null;
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      const length = fs.statSync(file.fd).size;
      const buffer = new ArrayBuffer(length);
      const read = fs.readSync(file.fd, buffer);
      if (read !== length) return null;
      return decodeAudioWaveform(new Uint8Array(buffer));
    } catch (_) { return null; }
    finally { fs.closeSync(file.fd); }
  }

  write(attachmentId: string, record: AudioWaveformRecord): void {
    const path = this.path(attachmentId);
    const temporary = path + '.pending';
    const bytes = encodeAudioWaveform(record);
    const file = fs.openSync(temporary, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const count = fs.writeSync(file.fd, bytes.slice(offset).buffer);
        if (count <= 0) throw new Error('Could not persist waveform');
        offset += count;
      }
      fs.fsyncSync(file.fd);
    } finally { fs.closeSync(file.fd); }
    fs.renameSync(temporary, path);
  }

  get(attachmentId: string, localPath: string | null): Promise<AudioWaveformRecord> {
    const key = this.path(attachmentId);
    const existing = this.pending.get(key);
    if (existing) return existing;
    const work = this.generate(attachmentId, localPath);
    this.pending.set(key, work);
    work.finally(() => { this.pending.delete(key); }).catch(() => {});
    return work;
  }

  // Borrows the descriptor until the returned promise settles; the caller
  // retains ownership. This permits decoding an already-unlinked private file.
  getFromDescriptor(attachmentId: string, descriptor: number): Promise<AudioWaveformRecord> {
    const key = this.path(attachmentId);
    const pending = this.pending.get(key);
    if (pending) return pending;
    const work = this.generateFromDescriptor(attachmentId, descriptor);
    this.pending.set(key, work);
    work.finally(() => { this.pending.delete(key); }).catch(() => {});
    return work;
  }

  private async generateFromDescriptor(attachmentId: string, descriptor: number): Promise<AudioWaveformRecord> {
    const cached = this.read(attachmentId);
    if (cached && canReuseAudioWaveform(cached, true, this.generatorVersion === 8300 ? 100 : 46)) return cached;
    this.write(attachmentId, {durationUs: 0, bars: new Uint8Array(), senderProvided: false});
    return this.decode(attachmentId, descriptor);
  }

  private async decode(attachmentId: string, descriptor: number): Promise<AudioWaveformRecord> {
    const raw: string = await native.decodeAudioWaveform(descriptor, 0, fs.statSync(descriptor).size, this.generatorVersion);
    const decoded = JSON.parse(raw) as DecodedWaveform;
    const record: AudioWaveformRecord = {
      durationUs: decoded.durationUs, bars: Uint8Array.from(decoded.bars), senderProvided: false
    };
    this.write(attachmentId, record);
    return record;
  }

  private async generate(attachmentId: string, localPath: string | null): Promise<AudioWaveformRecord> {
    const cached = this.read(attachmentId);
    if (cached && canReuseAudioWaveform(cached, localPath !== null, this.generatorVersion === 8300 ? 100 : 46)) return cached;
    if (localPath === null) throw new Error('No local audio or sender waveform');
    this.write(attachmentId, {durationUs: 0, bars: new Uint8Array(), senderProvided: false});
    const file = fs.openSync(localPath, fs.OpenMode.READ_ONLY);
    try {
      return await this.decode(attachmentId, file.fd);
    } finally { fs.closeSync(file.fd); }
  }
}
