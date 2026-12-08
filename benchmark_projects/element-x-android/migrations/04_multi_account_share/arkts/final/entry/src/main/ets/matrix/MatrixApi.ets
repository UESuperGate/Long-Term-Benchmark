/*
 * ArkTS port of the Element X Android v26.09.4 Matrix API and session storage used by the root flow, the share flow
 * and the room selector. The Rust SDK sits behind the Ffi* interfaces, which the app binds to fixture-backed leaves.
 */
export type SessionId = string;
export type RoomId = string;

export enum CurrentUserMembership {
  JOINED = 'JOINED',
  INVITED = 'INVITED',
  LEFT = 'LEFT'
}

export class RoomInfo {
  id: RoomId;
  name: string;
  currentUserMembership: CurrentUserMembership;
  isSpace: boolean;

  constructor(id: RoomId, name: string, currentUserMembership: CurrentUserMembership, isSpace: boolean) {
    this.id = id;
    this.name = name;
    this.currentUserMembership = currentUserMembership;
    this.isSpace = isSpace;
  }
}

export enum SessionVerifiedStatus {
  Unknown = 'Unknown',
  NotVerified = 'NotVerified',
  Verified = 'Verified'
}

export type VerificationListener = (status: SessionVerifiedStatus) => void;

export interface SessionVerificationService {
  sessionVerifiedStatus(): SessionVerifiedStatus;

  addListener(listener: VerificationListener): void;
}

export interface RoomListService {
  /** Every room of the session, in room list order. */
  roomSummaries(): RoomInfo[];
}

/** Outcome of a send: null on success, otherwise the error. */
export type SendResult = Error | null;

export interface MatrixClient {
  sessionId: SessionId;
  roomListService: RoomListService;
  sessionVerificationService: SessionVerificationService;

  /** Sends a plain text message to a joined room of this session. */
  sendText(roomId: RoomId, body: string): SendResult;
}

/** The client of a session, or the error which prevented getting it. */
export class ClientResult {
  client: MatrixClient | null;
  error: Error | null;

  constructor(client: MatrixClient | null, error: Error | null) {
    this.client = client;
    this.error = error;
  }

  static success(client: MatrixClient): ClientResult {
    return new ClientResult(client, null);
  }

  static failure(error: Error): ClientResult {
    return new ClientResult(null, error);
  }
}

/** Gives access to the client of any stored session. */
export interface MatrixClientProvider {
  /** The client of [sessionId] if it is already in memory. */
  getOrNull(sessionId: SessionId): MatrixClient | null;

  /** The client of [sessionId], restoring the session if it is not in memory yet. */
  getOrRestore(sessionId: SessionId): ClientResult;
}

// --- SDK (FFI) boundary ---------------------------------------------------------------------------------------

/** Called by the SDK client when the homeserver rejects its access token. */
export interface ClientSessionDelegate {
  didReceiveAuthError(isSoftLogout: boolean): void;
}

/** A client built by the SDK for one stored session. */
export interface FfiClient {
  userId: string;
  roomListService: RoomListService;
  sessionVerificationService: SessionVerificationService;

  sendText(roomId: RoomId, body: string): SendResult;
}

/** The FFI client of a session, or the error which prevented building it. */
export class FfiClientResult {
  client: FfiClient | null;
  error: Error | null;

  constructor(client: FfiClient | null, error: Error | null) {
    this.client = client;
    this.error = error;
  }
}

export interface FfiClientBuilder {
  /** Restores the stored session of [userId]. The SDK reports auth errors of that client to [sessionDelegate]. */
  build(userId: string, sessionDelegate: ClientSessionDelegate): FfiClientResult;
}

// --- libraries/sessionstorage ---------------------------------------------------------------------------------

export class SessionData {
  userId: string;
  displayName: string | null;
  isTokenValid: boolean;

  constructor(userId: string, displayName: string | null, isTokenValid: boolean) {
    this.userId = userId;
    this.displayName = displayName;
    this.isTokenValid = isTokenValid;
  }

  withTokenValid(isTokenValid: boolean): SessionData {
    return new SessionData(this.userId, this.displayName, isTokenValid);
  }
}

export type SessionsListener = (sessions: SessionData[]) => void;

export interface SessionStore {
  getAllSessions(): SessionData[];

  getSession(sessionId: string): SessionData | null;

  getLatestSession(): SessionData | null;

  setLatestSession(sessionId: string): void;

  updateData(sessionData: SessionData): void;

  removeSession(sessionId: string): void;

  /** Called with the stored sessions now and whenever they change. */
  addSessionsListener(listener: SessionsListener): void;
}
