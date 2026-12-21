import { ConnectionsManager } from './ConnectionsManager';
import { DiskStorageAdapter, MessagesStorage } from './MessagesStorage';

export class AccountInstance {
  accountId: string;
  isPremium: boolean = true;
  readonly storage: MessagesStorage;
  readonly connections: ConnectionsManager;
  private authTokens: Map<string, string> = new Map<string, string>();
  backupExcludesSecrets: boolean = true;

  constructor(accountId: string = 'acc_primary', diskAdapter?: DiskStorageAdapter) {
    this.accountId = accountId;
    this.storage = new MessagesStorage(diskAdapter);
    this.connections = new ConnectionsManager(this.storage);
  }

  storeAuthToken(userId: string, token: string): void {
    this.authTokens.set(userId, token);
    this.storage.putString('auth', `tok_${userId}`, token);
  }

  readAuthToken(userId: string): string | null {
    const mem = this.authTokens.get(userId);
    if (mem !== undefined) {
      return mem;
    }
    return this.storage.getString('auth', `tok_${userId}`);
  }

  logoutUser(userId: string): void {
    this.authTokens.delete(userId);
    this.storage.adapter.remove(`auth:tok_${userId}`);
    this.connections.bumpEpoch();
  }

  switchAccount(nextAccountId: string): number {
    this.accountId = nextAccountId;
    return this.connections.bumpEpoch();
  }
}
