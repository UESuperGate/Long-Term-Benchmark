import { SignalHttpClient } from '../transport/SignalHttpClient';
import { AppDependencies } from '../account/AppDependencies';
import { StatusCodeError } from '../transport/NetworkResult';
import { MessageBackupTier } from '../preferences/SignalStoreNamespaces';
import { SignalStore } from '../preferences/SignalStore';

const BACKUP_RESERVE_PATH = 'https://chat.signal.org/v1/archives/backup';

export class MessageBackupsCheckoutRepository {
  async reserveBackupId(): Promise<'ready' | 'server_rejection' | 'network_error'> {
    const client = new SignalHttpClient(AppDependencies.getAppVersion());
    const result = await client.getText(BACKUP_RESERVE_PATH);
    if (result.isSuccess()) {
      return 'ready';
    }
    if (result instanceof StatusCodeError && result.code === 403) {
      return 'server_rejection';
    }
    return 'network_error';
  }

  enableFreeTier(): void {
    const store = SignalStore.get();
    store.backup.backupTier = MessageBackupTier.FREE;
    store.uiHints.markHasEverEnabledRemoteBackups();
    store.backup.lastVerifyKeyTime = Date.now();
  }

  currentTier(): MessageBackupTier {
    return SignalStore.get().backup.backupTier;
  }

  hasPersistedTier(): boolean {
    return SignalStore.get().backup.backupTier !== MessageBackupTier.NONE;
  }
}