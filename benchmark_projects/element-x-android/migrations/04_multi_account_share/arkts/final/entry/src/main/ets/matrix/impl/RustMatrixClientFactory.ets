/*
 * ArkTS port of libraries/matrix/impl/{RustMatrixClient,RustMatrixClientFactory,RustClientSessionDelegate}.kt
 * (Element X Android v26.10.1) and appnav/session/MatrixSessionCache.kt.
 */
import {
  ClientResult, ClientSessionDelegate, FfiClient, FfiClientBuilder, MatrixClient, MatrixClientProvider, RoomId,
  RoomListService, SendResult, SessionData, SessionId, SessionStore, SessionVerificationService
} from '../MatrixApi';

export class RustMatrixClient implements MatrixClient {
  sessionId: SessionId;
  roomListService: RoomListService;
  sessionVerificationService: SessionVerificationService;
  private innerClient: FfiClient;

  constructor(innerClient: FfiClient) {
    this.innerClient = innerClient;
    this.sessionId = innerClient.userId;
    this.roomListService = innerClient.roomListService;
    this.sessionVerificationService = innerClient.sessionVerificationService;
  }

  sendText(roomId: RoomId, body: string): SendResult {
    return this.innerClient.sendText(roomId, body);
  }
}

/**
 * Receives the auth errors of the client it is bound to, and marks the session token as invalid
 * so that the app can show the signed out screen.
 */
export class RustClientSessionDelegate implements ClientSessionDelegate {
  private sessionStore: SessionStore;
  private client: MatrixClient | null = null;

  constructor(sessionStore: SessionStore) {
    this.sessionStore = sessionStore;
  }

  bindClient(client: MatrixClient): void {
    this.client = client;
  }

  didReceiveAuthError(isSoftLogout: boolean): void {
    if (this.client === null) {
      return;
    }
    const existingData = this.sessionStore.getSession(this.client.sessionId);
    if (existingData === null) {
      return;
    }
    this.sessionStore.updateData(existingData.withTokenValid(false));
  }
}

export class RustMatrixClientFactory {
  private clientBuilder: FfiClientBuilder;
  private sessionStore: SessionStore;

  constructor(clientBuilder: FfiClientBuilder, sessionStore: SessionStore) {
    this.clientBuilder = clientBuilder;
    this.sessionStore = sessionStore;
  }

  /**
   * Create a new [RustClientSessionDelegate]. Each client must have its own instance, since the delegate
   * keeps a reference to the client it handles the auth errors for.
   */
  private createSessionDelegate(): RustClientSessionDelegate {
    return new RustClientSessionDelegate(this.sessionStore);
  }

  create(sessionData: SessionData): ClientResult {
    // Use a dedicated delegate for this client, so that an auth error only affects this session
    const sessionDelegate = this.createSessionDelegate();
    const result = this.clientBuilder.build(sessionData.userId, sessionDelegate);
    if (result.client === null) {
      return ClientResult.failure(result.error ?? new Error(`Could not build the client of ${sessionData.userId}`));
    }
    const client = new RustMatrixClient(result.client);
    sessionDelegate.bindClient(client);
    return ClientResult.success(client);
  }
}

/** Keeps the clients of the restored sessions in memory. */
export class MatrixSessionCache implements MatrixClientProvider {
  private sessionStore: SessionStore;
  private matrixClientFactory: RustMatrixClientFactory;
  private clients: Map<SessionId, MatrixClient> = new Map<SessionId, MatrixClient>();

  constructor(sessionStore: SessionStore, matrixClientFactory: RustMatrixClientFactory) {
    this.sessionStore = sessionStore;
    this.matrixClientFactory = matrixClientFactory;
  }

  cachedSessionIds(): SessionId[] {
    return Array.from(this.clients.keys());
  }

  getOrNull(sessionId: SessionId): MatrixClient | null {
    return this.clients.get(sessionId) ?? null;
  }

  getOrRestore(sessionId: SessionId): ClientResult {
    const cached = this.clients.get(sessionId);
    if (cached !== undefined) {
      return ClientResult.success(cached);
    }
    const sessionData = this.sessionStore.getSession(sessionId);
    if (sessionData === null) {
      return ClientResult.failure(new Error(`No session data for ${sessionId}`));
    }
    if (!sessionData.isTokenValid) {
      return ClientResult.failure(new Error(`The token of ${sessionId} is not valid`));
    }
    const result = this.matrixClientFactory.create(sessionData);
    if (result.client !== null) {
      this.clients.set(sessionId, result.client);
    }
    return result;
  }

  remove(sessionId: SessionId): void {
    this.clients.delete(sessionId);
  }
}
