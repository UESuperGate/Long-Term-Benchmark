import { AccountInstance } from './AccountInstance';

export interface PriorityFileItem {
  fileId: string;
  priority: number;
}

export interface DownloadTaskItem {
  id: string;
  name: string;
  status: string;
}

export interface SaveToGalleryPolicy {
  enabled: boolean;
  maxMb: number;
}

export class FileLoader {
  private readonly account: AccountInstance;
  priorityQueue: PriorityFileItem[] = [];
  downloads: DownloadTaskItem[] = [];
  privateRule: SaveToGalleryPolicy = { enabled: true, maxMb: 100 };
  groupRule: SaveToGalleryPolicy = { enabled: false, maxMb: 50 };
  galleryExceptions: Map<string, boolean> = new Map<string, boolean>();
  wifiBytes: number = 0;
  mobileBytes: number = 0;
  audioBuffersAllocated: number = 0;
  audioPlaybackSpeed: number = 1.0;

  constructor(account: AccountInstance) {
    this.account = account;
    this.restore();
  }

  enqueueFile(fileId: string, priority: number): void {
    this.priorityQueue.push({ fileId, priority });
    this.priorityQueue.sort((a: PriorityFileItem, b: PriorityFileItem) => b.priority - a.priority);
  }

  updateDownload(id: string, name: string, status: string): void {
    for (let i = 0; i < this.downloads.length; i++) {
      if (this.downloads[i].id === id) {
        this.downloads[i].status = status;
        this.persist();
        return;
      }
    }
    this.downloads.push({ id, name, status });
    this.persist();
  }

  shouldSaveToGallery(chatId: string, chatType: string, sizeMb: number): boolean {
    const exc = this.galleryExceptions.get(chatId);
    if (exc !== undefined) {
      return exc;
    }
    const rule = chatType === 'private' ? this.privateRule : this.groupRule;
    return rule.enabled && sizeMb <= rule.maxMb;
  }

  setGalleryException(chatId: string, enabled: boolean): void {
    this.galleryExceptions.set(chatId, enabled);
    this.persist();
  }

  resetDataUsage(tab: string, confirm: boolean): boolean {
    if (!confirm) {
      return false;
    }
    if (tab === 'wifi') {
      this.wifiBytes = 0;
    } else {
      this.mobileBytes = 0;
    }
    return true;
  }

  decodeAudioFrames(sampleRate: number, speed: number, cancelMidway: boolean): boolean {
    if (sampleRate <= 0) {
      return false;
    }
    this.audioBuffersAllocated = 4;
    this.audioPlaybackSpeed = speed;
    if (cancelMidway) {
      this.audioBuffersAllocated = 0;
      return false;
    }
    this.audioBuffersAllocated = 0;
    return true;
  }

  private persist(): void {
    this.account.storage.putJson('file', 'downloads', JSON.stringify(this.downloads));
    const pairs: string[] = [];
    this.galleryExceptions.forEach((v: boolean, k: string) => pairs.push(`${k}=${v ? '1' : '0'}`));
    this.account.storage.putString('file', 'gal_exc', pairs.join(';'));
  }

  private restore(): void {
    const dRaw = this.account.storage.getJson('file', 'downloads');
    if (dRaw !== null) {
      this.downloads = JSON.parse(dRaw) as DownloadTaskItem[];
    }
    const ge = this.account.storage.getString('file', 'gal_exc');
    if (ge !== null && ge.length > 0) {
      this.galleryExceptions.clear();
      const parts = ge.split(';');
      for (let i = 0; i < parts.length; i++) {
        const kv = parts[i].split('=');
        if (kv.length === 2) {
          this.galleryExceptions.set(kv[0], kv[1] === '1');
        }
      }
    }
  }
}
