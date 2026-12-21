import fs from '@ohos.file.fs';
import { DiskStorageAdapter } from '../core/MessagesStorage';

export class TelegramPreferencesStore implements DiskStorageAdapter {
  private readonly filePath: string;
  private cache: Map<string, string> = new Map<string, string>();

  constructor(baseDir: string) {
    this.filePath = `${baseDir}/telegram_prefs_v1.json`;
    this.loadFromDisk();
  }

  read(key: string): string | null {
    const val = this.cache.get(key);
    return val !== undefined ? val : null;
  }

  write(key: string, value: string): void {
    this.cache.set(key, value);
    this.flushToDisk();
  }

  remove(key: string): void {
    this.cache.delete(key);
    this.flushToDisk();
  }

  clear(): void {
    this.cache.clear();
    this.flushToDisk();
  }

  private loadFromDisk(): void {
    try {
      if (!fs.accessSync(this.filePath)) {
        return;
      }
      const text = fs.readTextSync(this.filePath);
      const pairs = JSON.parse(text) as string[][];
      this.cache.clear();
      for (let i = 0; i < pairs.length; i++) {
        if (pairs[i].length === 2) {
          this.cache.set(pairs[i][0], pairs[i][1]);
        }
      }
    } catch (_err) {
      // Fresh install starts empty.
    }
  }

  private flushToDisk(): void {
    try {
      const pairs: string[][] = [];
      this.cache.forEach((v: string, k: string) => pairs.push([k, v]));
      const tmp = `${this.filePath}.tmp`;
      const f = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
      fs.writeSync(f.fd, JSON.stringify(pairs));
      fs.closeSync(f.fd);
      fs.renameSync(tmp, this.filePath);
    } catch (_err) {
      // Best-effort flush inside sandboxed UI runtime.
    }
  }
}
