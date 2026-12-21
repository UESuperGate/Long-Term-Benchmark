import { AccountInstance } from './AccountInstance';

export interface ChatStorageStats {
  chatId: string;
  photosBytes: number;
  videosBytes: number;
  filesBytes: number;
  ttlDays: number;
}

export class CacheByChatsController {
  private readonly account: AccountInstance;
  entries: ChatStorageStats[] = [];
  exceptions: Map<string, number> = new Map<string, number>();

  constructor(account: AccountInstance) {
    this.account = account;
    const raw = this.account.storage.getString('cache', 'exceptions');
    if (raw !== null && raw.length > 0) {
      const parts = raw.split(';');
      for (let i = 0; i < parts.length; i++) {
        const kv = parts[i].split('=');
        if (kv.length === 2) {
          this.exceptions.set(kv[0], Number(kv[1]));
        }
      }
    }
  }

  computeBreakdown(): ChatStorageStats {
    let p = 0;
    let v = 0;
    let f = 0;
    for (let i = 0; i < this.entries.length; i++) {
      p += this.entries[i].photosBytes;
      v += this.entries[i].videosBytes;
      f += this.entries[i].filesBytes;
    }
    return { chatId: 'total', photosBytes: p, videosBytes: v, filesBytes: f, ttlDays: 0 };
  }

  setException(chatId: string, ttlDays: number): boolean {
    if (ttlDays < 0) {
      this.exceptions.delete(chatId);
    } else {
      this.exceptions.set(chatId, ttlDays);
    }
    const pairs: string[] = [];
    this.exceptions.forEach((v: number, k: string) => pairs.push(`${k}=${v}`));
    this.account.storage.putString('cache', 'exceptions', pairs.join(';'));
    return true;
  }

  clearCategory(category: string, confirm: boolean): boolean {
    if (!confirm) {
      return false;
    }
    for (let i = 0; i < this.entries.length; i++) {
      if (category === 'photos') {
        this.entries[i].photosBytes = 0;
      } else if (category === 'videos') {
        this.entries[i].videosBytes = 0;
      } else if (category === 'files') {
        this.entries[i].filesBytes = 0;
      }
    }
    return true;
  }
}
