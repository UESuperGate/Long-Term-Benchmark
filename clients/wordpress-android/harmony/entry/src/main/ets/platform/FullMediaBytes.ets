import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { FullScope } from '../core/FullContract';
import { UploadFile } from '../core/UploadQueue';

export interface FullStoredMedia { path: string; source: string; size: number; }

function scopeHash(scope: FullScope): string {
  return encodeURIComponent(scope.accountId) + '_' + scope.siteId + '_' + scope.localId;
}

export class FullMediaBytes {
  private root: string;
  private sequence: number = 0;
  constructor(context: common.UIAbilityContext) {
    this.root = context.filesDir + '/full-media-bytes';
    fs.mkdirSync(this.root, true);
  }
  private path(scope: FullScope, extension: string): string {
    return this.root + '/' + scopeHash(scope) + '-' + Date.now() + '-' + Math.floor(Math.random() * 1000000000) + '-' + (++this.sequence) + '.' + extension;
  }
  write(scope: FullScope, file: UploadFile): FullStoredMedia {
    if (!file.base64 || file.base64.length > 44 * 1024 * 1024) throw new Error('Choose a file smaller than 32 MB');
    const bytes = new util.Base64Helper().decodeSync(file.base64);
    const path = this.path(scope, file.mime.startsWith('image/') ? 'img' : 'bin');
    this.writeBytes(path, bytes);
    return { path: path, source: file.mime.startsWith('image/') ? 'file://' + path : '', size: bytes.length };
  }
  writeBytes(path: string, bytes: Uint8Array): void {
    if (!path.startsWith(this.root + '/') || path.slice(this.root.length + 1).includes('/') ||
      bytes.length === 0 || bytes.length > 32 * 1024 * 1024) throw new Error('Invalid local media');
    const stage = path + '.tmp';
    const target = fs.openSync(stage, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.READ_WRITE);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const chunk = bytes.slice(offset, Math.min(bytes.length, offset + 1024 * 1024));
        const written = fs.writeSync(target.fd, chunk.buffer);
        if (written <= 0) throw new Error('Could not store media bytes');
        offset += written;
      }
      fs.fsyncSync(target.fd);
    } finally { fs.closeSync(target); }
    fs.renameSync(stage, path);
  }
  read(scope: FullScope, path: string): Uint8Array {
    if (!this.owns(scope, path) || !fs.accessSync(path)) throw new Error('Local media file is missing');
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      const size = fs.statSync(file.fd).size;
      if (size < 1 || size > 32 * 1024 * 1024) throw new Error('Invalid local media size');
      const bytes = new Uint8Array(size);
      let offset = 0;
      while (offset < size) {
        const chunk = new ArrayBuffer(Math.min(1024 * 1024, size - offset));
        const count = fs.readSync(file.fd, chunk);
        if (count <= 0) throw new Error('Could not read saved media');
        bytes.set(new Uint8Array(chunk, 0, count), offset); offset += count;
      }
      return bytes;
    } finally { fs.closeSync(file); }
  }
  encoded(scope: FullScope, path: string): string { return new util.Base64Helper().encodeToStringSync(this.read(scope, path)); }
  revisionPath(scope: FullScope): string { return this.path(scope, 'img'); }
  private owns(scope: FullScope, path: string): boolean {
    const prefix = this.root + '/' + scopeHash(scope) + '-';
    return path.startsWith(prefix) && /^\d+-\d+-\d+\.(img|bin)$/.test(path.slice(prefix.length));
  }
  remove(scope: FullScope, path: string): void {
    if (!this.owns(scope, path)) throw new Error('Invalid site media path');
    if (fs.accessSync(path)) fs.unlinkSync(path);
  }
}
