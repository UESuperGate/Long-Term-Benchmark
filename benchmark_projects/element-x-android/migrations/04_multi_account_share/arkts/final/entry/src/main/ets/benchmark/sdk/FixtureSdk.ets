/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK (FFI clients) and the encrypted session store.
 * Production code only sees the interfaces from matrix/MatrixApi. Every message sent is appended to the effect log.
 */
import {
  ClientSessionDelegate, CurrentUserMembership, FfiClient, FfiClientBuilder, FfiClientResult, RoomId, RoomInfo,
  RoomListService, SendResult, SessionData, SessionsListener, SessionStore, SessionVerificationService,
  SessionVerifiedStatus, VerificationListener
} from '../../matrix/MatrixApi';

export class EffectLog {
  rows: Record<string, Object | null>[] = [];

  emit(row: Record<string, Object | null>): void {
    this.rows.push(row);
  }
}

function str(value: Record<string, Object>, key: string, fallback: string = ''): string {
  const v = value[key];
  return typeof v === 'string' ? v : fallback;
}

function list(value: Record<string, Object>, key: string): Record<string, Object>[] {
  const v = value[key];
  return Array.isArray(v) ? v as Record<string, Object>[] : [];
}

export class FixtureSessionStore implements SessionStore {
  private sessions: SessionData[];
  private latest: string | null;
  private listeners: SessionsListener[] = [];

  constructor(given: Record<string, Object>) {
    this.sessions = list(given, 'sessions').map((row: Record<string, Object>) => {
      const name = str(row, 'displayName');
      return new SessionData(str(row, 'userId'), name.length > 0 ? name : null, row['isTokenValid'] !== false);
    });
    const latest = str(given, 'latestSessionId');
    this.latest = latest.length > 0 ? latest : (this.sessions.length > 0 ? this.sessions[0].userId : null);
  }

  get latestSessionId(): string | null {
    return this.latest;
  }

  getAllSessions(): SessionData[] {
    return this.sessions.slice();
  }

  getSession(sessionId: string): SessionData | null {
    return this.sessions.find((session: SessionData) => session.userId === sessionId) ?? null;
  }

  getLatestSession(): SessionData | null {
    return this.latest !== null ? this.getSession(this.latest) : null;
  }

  setLatestSession(sessionId: string): void {
    this.latest = sessionId;
  }

  updateData(sessionData: SessionData): void {
    const index = this.sessions.findIndex((session: SessionData) => session.userId === sessionData.userId);
    if (index < 0) {
      return;
    }
    this.sessions[index] = sessionData;
    this.notifyListeners();
  }

  removeSession(sessionId: string): void {
    const before = this.sessions.length;
    this.sessions = this.sessions.filter((session: SessionData) => session.userId !== sessionId);
    if (this.sessions.length !== before) {
      this.notifyListeners();
    }
  }

  addSessionsListener(listener: SessionsListener): void {
    this.listeners.push(listener);
    listener(this.sessions.slice());
  }

  private notifyListeners(): void {
    for (const listener of this.listeners.slice()) {
      listener(this.sessions.slice());
    }
  }
}

class FixtureRoomListService implements RoomListService {
  private rooms: Record<string, Object>[];

  constructor(rooms: Record<string, Object>[]) {
    this.rooms = rooms;
  }

  roomSummaries(): RoomInfo[] {
    return this.rooms.map((room: Record<string, Object>) => new RoomInfo(str(room, 'roomId'), str(room, 'name'),
      str(room, 'membership', 'JOINED') as CurrentUserMembership, room['isSpace'] === true));
  }
}

class FixtureVerificationService implements SessionVerificationService {
  private sdk: FixtureSdk;
  private userId: string;

  constructor(sdk: FixtureSdk, userId: string) {
    this.sdk = sdk;
    this.userId = userId;
  }

  sessionVerifiedStatus(): SessionVerifiedStatus {
    return this.sdk.verificationOf(this.userId);
  }

  addListener(listener: VerificationListener): void {
    this.sdk.addVerificationListener(this.userId, listener);
  }
}

class FixtureClient implements FfiClient {
  userId: string;
  roomListService: RoomListService;
  sessionVerificationService: SessionVerificationService;
  private rooms: Record<string, Object>[];
  private log: EffectLog;

  constructor(sdk: FixtureSdk, userId: string, json: Record<string, Object>, log: EffectLog) {
    this.userId = userId;
    this.rooms = list(json, 'rooms');
    this.log = log;
    this.roomListService = new FixtureRoomListService(this.rooms);
    this.sessionVerificationService = new FixtureVerificationService(sdk, userId);
  }

  sendText(roomId: RoomId, body: string): SendResult {
    const room = this.rooms.find((candidate: Record<string, Object>) => str(candidate, 'roomId') === roomId);
    const outcome = room === undefined ? 'unknown_room' : str(room, 'send', 'ok');
    const row: Record<string, Object | null> = { 'name': 'send', 'sessionId': this.userId, 'roomId': roomId, 'body': body, 'result': outcome };
    this.log.emit(row);
    return outcome === 'ok' ? null : new Error(`send failed: ${outcome}`);
  }
}

/** The SDK side of every stored session: rooms, verification state and the delegate given when its client was built. */
export class FixtureSdk implements FfiClientBuilder {
  private sessions: Map<string, Record<string, Object>> = new Map<string, Record<string, Object>>();
  private verification: Map<string, SessionVerifiedStatus> = new Map<string, SessionVerifiedStatus>();
  private verificationListeners: Map<string, VerificationListener[]> = new Map<string, VerificationListener[]>();
  private delegates: Map<string, ClientSessionDelegate> = new Map<string, ClientSessionDelegate>();
  private log: EffectLog;

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    for (const row of list(given, 'sessions')) {
      const userId = str(row, 'userId');
      this.sessions.set(userId, row);
      this.verification.set(userId, str(row, 'verification', 'Verified') as SessionVerifiedStatus);
    }
  }

  build(userId: string, sessionDelegate: ClientSessionDelegate): FfiClientResult {
    const json = this.sessions.get(userId);
    if (json === undefined) {
      return new FfiClientResult(null, new Error(`No stored session for ${userId}`));
    }
    if (json['restoreFails'] === true) {
      return new FfiClientResult(null, new Error(`Could not restore ${userId}`));
    }
    this.delegates.set(userId, sessionDelegate);
    return new FfiClientResult(new FixtureClient(this, userId, json, this.log), null);
  }

  /** The homeserver rejected the access token of [userId]'s client. */
  authError(userId: string, isSoftLogout: boolean): void {
    const delegate = this.delegates.get(userId);
    if (delegate !== undefined) {
      delegate.didReceiveAuthError(isSoftLogout);
    }
  }

  verificationOf(userId: string): SessionVerifiedStatus {
    return this.verification.get(userId) ?? SessionVerifiedStatus.Unknown;
  }

  addVerificationListener(userId: string, listener: VerificationListener): void {
    const current = this.verificationListeners.get(userId) ?? [];
    current.push(listener);
    this.verificationListeners.set(userId, current);
  }

  /** The session of [userId] changed its verification state, for instance after verifying it. */
  setVerification(userId: string, status: SessionVerifiedStatus): void {
    this.verification.set(userId, status);
    for (const listener of (this.verificationListeners.get(userId) ?? []).slice()) {
      listener(status);
    }
  }
}
