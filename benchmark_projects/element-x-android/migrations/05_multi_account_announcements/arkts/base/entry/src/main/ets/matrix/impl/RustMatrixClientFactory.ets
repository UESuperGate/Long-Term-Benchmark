/*
 * ArkTS port of libraries/matrix/impl/RustMatrixClientFactory.kt and MatrixSessionCache.
 */
import {
  ClientResult, ClientSessionDelegate, FfiClient, FfiClientBuilder, MatrixClient, MatrixClientProvider,
  MatrixUser, ProfileListener, RecoveryState, RoomInfo, SessionId, SessionStore, UnreadCountListener
} from '../MatrixApi';

export class RustMatrixClient implements MatrixClient {
  sessionId: SessionId;
  private ffiClient: FfiClient;
  private sessionStore: SessionStore;

  constructor(sessionId: SessionId, ffiClient: FfiClient, sessionStore: SessionStore) {
    this.sessionId = sessionId;
    this.ffiClient = ffiClient;
    this.sessionStore = sessionStore;
  }

  userProfile(): MatrixUser {
    return this.ffiClient.userProfile();
  }

  recoveryState(): RecoveryState {
    return this.ffiClient.recoveryState();
  }

  showFullScreenIntentBanner(): boolean {
    return this.ffiClient.showFullScreenIntentBanner();
  }

  showBatteryOptimizationBanner(): boolean {
    return this.ffiClient.showBatteryOptimizationBanner();
  }

  isLastDevice(): boolean {
    return this.ffiClient.isLastDevice();
  }

  isBackupUploadSteady(): boolean {
    return this.ffiClient.isBackupUploadSteady();
  }

  rooms(): RoomInfo[] {
    return this.ffiClient.rooms();
  }

  totalUnreadCount(): number {
    return this.ffiClient.totalUnreadCount();
  }

  dismissFullScreenIntentBanner(): void {
    this.ffiClient.dismissFullScreenIntentBanner();
  }

  dismissBatteryOptimizationBanner(): void {
    this.ffiClient.dismissBatteryOptimizationBanner();
  }

  addProfileListener(listener: ProfileListener): void {
    this.ffiClient.addProfileListener(listener);
  }

  addUnreadCountListener(listener: UnreadCountListener): void {
    this.ffiClient.addUnreadCountListener(listener);
  }

  logout(userInitiated: boolean, _ignoreSdkError: boolean): void {
    this.ffiClient.logout(userInitiated);
    if (userInitiated) {
      this.sessionStore.removeSession(this.sessionId);
    }
  }
}

class PerClientSessionDelegate implements ClientSessionDelegate {
  private sessionId: SessionId;
  private sessionStore: SessionStore;

  constructor(sessionId: SessionId, sessionStore: SessionStore) {
    this.sessionId = sessionId;
    this.sessionStore = sessionStore;
  }

  didReceiveAuthError(_isSoftLogout: boolean): void {
    const existing = this.sessionStore.getSession(this.sessionId);
    if (existing !== null) {
      this.sessionStore.updateData(existing.withTokenValid(false));
    }
  }
}

export class RustMatrixClientFactory {
  private ffiClientBuilder: FfiClientBuilder;
  private sessionStore: SessionStore;

  constructor(ffiClientBuilder: FfiClientBuilder, sessionStore: SessionStore) {
    this.ffiClientBuilder = ffiClientBuilder;
    this.sessionStore = sessionStore;
  }

  restore(sessionId: SessionId): ClientResult {
    const delegate = new PerClientSessionDelegate(sessionId, this.sessionStore);
    const result = this.ffiClientBuilder.build(sessionId, delegate);
    if (result.client === null) {
      return ClientResult.failure(result.error !== null ? result.error : new Error(`Could not restore ${sessionId}`));
    }
    return ClientResult.success(new RustMatrixClient(sessionId, result.client, this.sessionStore));
  }
}

export class MatrixSessionCache implements MatrixClientProvider {
  private sessionStore: SessionStore;
  private clientFactory: RustMatrixClientFactory;
  private clients: Map<SessionId, MatrixClient> = new Map<SessionId, MatrixClient>();
  private cacheOrder: SessionId[] = [];

  constructor(sessionStore: SessionStore, clientFactory: RustMatrixClientFactory) {
    this.sessionStore = sessionStore;
    this.clientFactory = clientFactory;
  }

  cachedSessionIds(): SessionId[] {
    return this.cacheOrder.slice();
  }

  getOrNull(sessionId: SessionId): MatrixClient | null {
    const found = this.clients.get(sessionId);
    return found !== undefined ? found : null;
  }

  getOrRestore(sessionId: SessionId): ClientResult {
    const existing = this.clients.get(sessionId);
    if (existing !== undefined) {
      return ClientResult.success(existing);
    }
    const session = this.sessionStore.getSession(sessionId);
    if (session === null) {
      return ClientResult.failure(new Error(`Unknown session ${sessionId}`));
    }
    if (!session.isTokenValid) {
      return ClientResult.failure(new Error(`Invalid token for ${sessionId}`));
    }
    const restored = this.clientFactory.restore(sessionId);
    if (restored.client !== null) {
      this.clients.set(sessionId, restored.client);
      if (!this.cacheOrder.includes(sessionId)) {
        this.cacheOrder.push(sessionId);
      }
    }
    return restored;
  }

  remove(sessionId: SessionId): void {
    this.clients.delete(sessionId);
    this.cacheOrder = this.cacheOrder.filter((id: SessionId) => id !== sessionId);
  }

  removeAll(): void {
    this.clients.clear();
    this.cacheOrder = [];
  }
}
