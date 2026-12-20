// Ported from io.element.android.{libraries.cryptography, libraries.encrypted-db, libraries.session-storage, libraries.preferences, libraries.pushstore, libraries.permissions, features.migration, features.cachecleaner}
// Source boundary: Element X Android v0.5.0 (5a2d19f7f25f).

export interface SessionStorageDescriptor {
  userId: string;
  deviceId: string;
  homeserverUrl: string;
  sessionPath: string;
  hasPassphrase: boolean;
  schemaVersion: number;
}

export interface ElementUserPreferences {
  richTextEditorEnabled: boolean;
  sendReadReceipts: boolean;
  showDeveloperMode: boolean;
  shareAnalytics: boolean;
  pushNotificationsEnabled: boolean;
}

export function defaultElementPreferences(): ElementUserPreferences {
  return {
    richTextEditorEnabled: true,
    sendReadReceipts: true,
    showDeveloperMode: false,
    shareAnalytics: false,
    pushNotificationsEnabled: true,
  };
}

export class PushStorageRegistry {
  private pushKey: string = '';
  private registeredUserIds: string[] = [];

  setPushKey(key: string): void {
    this.pushKey = key.trim();
  }

  getPushKey(): string {
    return this.pushKey;
  }

  markUserRegistered(userId: string): void {
    if (!this.registeredUserIds.includes(userId)) {
      this.registeredUserIds.push(userId);
    }
  }

  isRegistered(userId: string): boolean {
    return this.registeredUserIds.includes(userId);
  }
}

export interface CacheClearEstimate {
  mediaCacheBytes: number;
  storeBytes: number;
  freedBytes: number;
}

export function planCacheClean(mediaCacheBytes: number, storeBytes: number, cleanMedia: boolean): CacheClearEstimate {
  const safeMedia = Math.max(0, mediaCacheBytes);
  const safeStore = Math.max(0, storeBytes);
  return {
    mediaCacheBytes: cleanMedia ? 0 : safeMedia,
    storeBytes: safeStore,
    freedBytes: cleanMedia ? safeMedia : 0,
  };
}

export function validateSessionDescriptor(desc: SessionStorageDescriptor): boolean {
  return (
    desc.userId.startsWith('@') &&
    desc.deviceId.trim().length > 0 &&
    desc.homeserverUrl.startsWith('http') &&
    desc.schemaVersion >= 1
  );
}
