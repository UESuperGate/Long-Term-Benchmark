/*
 * ArkTS port of libraries/matrix/impl/RustMatrixClientFactory.kt and MatrixSessionCache.
 */
import {
  AliasResult, ClientResult, ClientSessionDelegate, DmResult, FfiClient, FfiClientBuilder,
  MatrixClient, MatrixClientProvider, MatrixUser, ProfileListener, RoomId, RoomAlias, RoomInfoResult,
  SessionId, SessionStore, UserId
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

  getRoomInfo(roomId: RoomId): RoomInfoResult {
    return this.ffiClient.getRoomInfo(roomId);
  }

  resolveRoomAlias(roomAlias: RoomAlias): AliasResult {
    return this.ffiClient.resolveRoomAlias(roomAlias);
  }

  findDM(userId: UserId): DmResult {
    return this.ffiClient.findDM(userId);
  }

  addProfileListener(listener: ProfileListener): void {
    this.ffiClient.addProfileListener(listener);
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
    return this.clients.get(sessionId) ?? null;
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
