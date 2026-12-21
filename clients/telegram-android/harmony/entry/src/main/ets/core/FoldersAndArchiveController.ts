import { AccountInstance } from './AccountInstance';

export interface SharedFolderEntry {
  slug: string;
  title: string;
  chatIds: string[];
}

export class FoldersAndArchiveController {
  private readonly account: AccountInstance;
  folders: SharedFolderEntry[] = [];
  joinedChatIds: Set<string> = new Set<string>();
  maxFolderLinks: number = 3;
  autoArchiveNonContacts: boolean = false;
  keepChatsArchived: boolean = true;
  archiveEligible: boolean = true;
  chatWallpapers: Map<string, string> = new Map<string, string>();
  voipPausedByFocus: boolean = false;

  constructor(account: AccountInstance) {
    this.account = account;
    this.restore();
  }

  joinSharedFolder(slug: string, title: string, selectedChats: string[], confirm: boolean): boolean {
    if (!confirm || this.folders.length >= this.maxFolderLinks) {
      return false;
    }
    this.folders.push({ slug, title, chatIds: selectedChats.slice() });
    for (let i = 0; i < selectedChats.length; i++) {
      this.joinedChatIds.add(selectedChats[i]);
    }
    this.persist();
    return true;
  }

  removeSharedFolder(slug: string, leaveChats: string[]): boolean {
    const next: SharedFolderEntry[] = [];
    let found = false;
    for (let i = 0; i < this.folders.length; i++) {
      if (this.folders[i].slug === slug) {
        found = true;
      } else {
        next.push(this.folders[i]);
      }
    }
    this.folders = next;
    for (let i = 0; i < leaveChats.length; i++) {
      this.joinedChatIds.delete(leaveChats[i]);
    }
    this.persist();
    return found;
  }

  setArchiveSettings(autoArchive: boolean, keepArchived: boolean, shouldFail: boolean = false): boolean {
    if (!this.archiveEligible || shouldFail) {
      return false;
    }
    this.autoArchiveNonContacts = autoArchive;
    this.keepChatsArchived = keepArchived;
    this.persist();
    return true;
  }

  setChatWallpaper(chatId: string, wallpaperId: string, apply: boolean): boolean {
    if (!apply) {
      return false;
    }
    if (wallpaperId.length === 0) {
      this.chatWallpapers.delete(chatId);
    } else {
      this.chatWallpapers.set(chatId, wallpaperId);
    }
    this.persist();
    return true;
  }

  setVoipAudioFocus(hasFocus: boolean): void {
    this.voipPausedByFocus = !hasFocus;
  }

  private persist(): void {
    this.account.storage.putJson('folders', 'list', JSON.stringify(this.folders));
    this.account.storage.putBoolean('archive', 'auto_mute', this.autoArchiveNonContacts);
    this.account.storage.putBoolean('archive', 'keep_archived', this.keepChatsArchived);
    const wpPairs: string[] = [];
    this.chatWallpapers.forEach((v: string, k: string) => wpPairs.push(`${k}=${v}`));
    this.account.storage.putString('wallpapers', 'per_chat', wpPairs.join(';'));
  }

  private restore(): void {
    const fRaw = this.account.storage.getJson('folders', 'list');
    if (fRaw !== null) {
      this.folders = JSON.parse(fRaw) as SharedFolderEntry[];
    }
    this.autoArchiveNonContacts = this.account.storage.getBoolean('archive', 'auto_mute', false);
    this.keepChatsArchived = this.account.storage.getBoolean('archive', 'keep_archived', true);
    const wp = this.account.storage.getString('wallpapers', 'per_chat');
    if (wp !== null && wp.length > 0) {
      this.chatWallpapers.clear();
      const parts = wp.split(';');
      for (let i = 0; i < parts.length; i++) {
        const kv = parts[i].split('=');
        if (kv.length === 2) {
          this.chatWallpapers.set(kv[0], kv[1]);
        }
      }
    }
  }
}
