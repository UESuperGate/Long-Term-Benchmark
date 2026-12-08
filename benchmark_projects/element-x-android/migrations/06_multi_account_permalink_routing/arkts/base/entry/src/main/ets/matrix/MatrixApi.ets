/*
 * ArkTS port of Element X Android v26.11.0 Matrix API, permalinks, and session storage.
 */
export type SessionId = string;
export type RoomId = string;
export type RoomAlias = string;
export type EventId = string;
export type ThreadId = string;
export type UserId = string;

export enum RoomIdOrAliasKind {
  Id = 'Id',
  Alias = 'Alias'
}

export class RoomIdOrAlias {
  kind: RoomIdOrAliasKind;
  identifier: string;

  constructor(kind: RoomIdOrAliasKind, identifier: string) {
    this.kind = kind;
    this.identifier = identifier;
  }

  static fromId(roomId: RoomId): RoomIdOrAlias {
    return new RoomIdOrAlias(RoomIdOrAliasKind.Id, roomId);
  }

  static fromAlias(roomAlias: RoomAlias): RoomIdOrAlias {
    return new RoomIdOrAlias(RoomIdOrAliasKind.Alias, roomAlias);
  }
}

export enum CurrentUserMembership {
  JOINED = 'JOINED',
  INVITED = 'INVITED',
  LEFT = 'LEFT'
}

export class RoomInfo {
  id: RoomId;
  name: string;
  currentUserMembership: CurrentUserMembership;

  constructor(id: RoomId, name: string, currentUserMembership: CurrentUserMembership = CurrentUserMembership.JOINED) {
    this.id = id;
    this.name = name;
    this.currentUserMembership = currentUserMembership;
  }
}

export class ResolvedRoomAlias {
  roomId: RoomId;
  servers: string[];

  constructor(roomId: RoomId, servers: string[] = []) {
    this.roomId = roomId;
    this.servers = servers;
  }
}

export class UserStatus {
  emoji: string | null;
  text: string | null;

  constructor(emoji: string | null = null, text: string | null = null) {
    this.emoji = emoji;
    this.text = text;
  }
}

export class DisplayedStatus {
  type: string;
  emoji: string | null;
  text: string | null;

  constructor(type: string, emoji: string | null = null, text: string | null = null) {
    this.type = type;
    this.emoji = emoji;
    this.text = text;
  }
}

export class MatrixUser {
  userId: SessionId;
  displayName: string | null;
  avatarUrl: string | null;
  displayedStatus: DisplayedStatus | null;
  rawStatus: UserStatus | null;
  avatarThumbnail: string | null;

  constructor(
    userId: SessionId,
    displayName: string | null = null,
    avatarUrl: string | null = null,
    displayedStatus: DisplayedStatus | null = null,
    rawStatus: UserStatus | null = null,
    avatarThumbnail: string | null = null
  ) {
    this.userId = userId;
    this.displayName = displayName;
    this.avatarUrl = avatarUrl;
    this.displayedStatus = displayedStatus;
    this.rawStatus = rawStatus;
    this.avatarThumbnail = avatarThumbnail;
  }

  withStatus(displayedStatus: DisplayedStatus | null, rawStatus: UserStatus | null): MatrixUser {
    return new MatrixUser(this.userId, this.displayName, this.avatarUrl, displayedStatus, rawStatus, this.avatarThumbnail);
  }
}

export enum PermalinkKind {
  RoomLink = 'RoomLink',
  RoomEmailInviteLink = 'RoomEmailInviteLink',
  UserLink = 'UserLink',
  FallbackLink = 'FallbackLink'
}

export class PermalinkData {
  kind: PermalinkKind;
  roomIdOrAlias: RoomIdOrAlias | null;
  eventId: EventId | null;
  threadId: ThreadId | null;
  viaParameters: string[];
  userId: UserId | null;
  email: string | null;
  signUrl: string | null;
  token: string | null;
  uri: string | null;

  constructor(
    kind: PermalinkKind,
    roomIdOrAlias: RoomIdOrAlias | null = null,
    eventId: EventId | null = null,
    threadId: ThreadId | null = null,
    viaParameters: string[] = [],
    userId: UserId | null = null,
    email: string | null = null,
    signUrl: string | null = null,
    token: string | null = null,
    uri: string | null = null
  ) {
    this.kind = kind;
    this.roomIdOrAlias = roomIdOrAlias;
    this.eventId = eventId;
    this.threadId = threadId;
    this.viaParameters = viaParameters;
    this.userId = userId;
    this.email = email;
    this.signUrl = signUrl;
    this.token = token;
    this.uri = uri;
  }

  static roomLink(
    roomIdOrAlias: RoomIdOrAlias,
    eventId: EventId | null = null,
    threadId: ThreadId | null = null,
    viaParameters: string[] = []
  ): PermalinkData {
    return new PermalinkData(PermalinkKind.RoomLink, roomIdOrAlias, eventId, threadId, viaParameters);
  }

  static userLink(userId: UserId): PermalinkData {
    return new PermalinkData(PermalinkKind.UserLink, null, null, null, [], userId);
  }

  static emailInvite(roomId: RoomId, email: string, signUrl: string, token: string): PermalinkData {
    return new PermalinkData(
      PermalinkKind.RoomEmailInviteLink,
      RoomIdOrAlias.fromId(roomId),
      null,
      null,
      [],
      null,
      email,
      signUrl,
      token
    );
  }

  static fallback(uri: string): PermalinkData {
    return new PermalinkData(PermalinkKind.FallbackLink, null, null, null, [], null, null, null, null, uri);
  }
}

export interface PermalinkParser {
  parse(uriString: string): PermalinkData;
}

export class RoomInfoResult {
  value: RoomInfo | null;
  ok: boolean;

  constructor(value: RoomInfo | null, ok: boolean) {
    this.value = value;
    this.ok = ok;
  }

  static success(value: RoomInfo | null): RoomInfoResult {
    return new RoomInfoResult(value, true);
  }

  static failure(): RoomInfoResult {
    return new RoomInfoResult(null, false);
  }
}

export class AliasResult {
  value: ResolvedRoomAlias | null;
  ok: boolean;

  constructor(value: ResolvedRoomAlias | null, ok: boolean) {
    this.value = value;
    this.ok = ok;
  }

  static success(value: ResolvedRoomAlias | null): AliasResult {
    return new AliasResult(value, true);
  }

  static failure(): AliasResult {
    return new AliasResult(null, false);
  }
}

export class DmResult {
  roomId: RoomId | null;
  ok: boolean;

  constructor(roomId: RoomId | null, ok: boolean) {
    this.roomId = roomId;
    this.ok = ok;
  }

  static success(roomId: RoomId | null): DmResult {
    return new DmResult(roomId, true);
  }

  static failure(): DmResult {
    return new DmResult(null, false);
  }
}

export type ProfileListener = (profile: MatrixUser) => void;

export interface MatrixClient {
  sessionId: SessionId;
  userProfile(): MatrixUser;
  getRoomInfo(roomId: RoomId): RoomInfoResult;
  resolveRoomAlias(roomAlias: RoomAlias): AliasResult;
  findDM(userId: UserId): DmResult;
  addProfileListener(listener: ProfileListener): void;
  logout(userInitiated: boolean, ignoreSdkError: boolean): void;
}

export function clientHasJoined(client: MatrixClient, roomId: RoomId): boolean {
  const res = client.getRoomInfo(roomId);
  return res.ok && res.value !== null && res.value.currentUserMembership === CurrentUserMembership.JOINED;
}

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

export interface MatrixClientProvider {
  getOrNull(sessionId: SessionId): MatrixClient | null;
  getOrRestore(sessionId: SessionId): ClientResult;
}

// --- SDK (FFI) boundary ---------------------------------------------------------------------------------------

export interface ClientSessionDelegate {
  didReceiveAuthError(isSoftLogout: boolean): void;
}

export interface FfiClient {
  userId: string;
  userProfile(): MatrixUser;
  getRoomInfo(roomId: RoomId): RoomInfoResult;
  resolveRoomAlias(roomAlias: RoomAlias): AliasResult;
  findDM(userId: UserId): DmResult;
  addProfileListener(listener: ProfileListener): void;
  logout(userInitiated: boolean): void;
}

export class FfiClientResult {
  client: FfiClient | null;
  error: Error | null;

  constructor(client: FfiClient | null, error: Error | null) {
    this.client = client;
    this.error = error;
  }
}

export interface FfiClientBuilder {
  build(userId: string, sessionDelegate: ClientSessionDelegate): FfiClientResult;
}

// --- libraries/sessionstorage ---------------------------------------------------------------------------------

export class SessionData {
  userId: string;
  displayName: string | null;
  avatarUrl: string | null;
  userAvatarData: string | null;
  position: number;
  lastUsageIndex: number;
  isTokenValid: boolean;

  constructor(
    userId: string,
    displayName: string | null = null,
    avatarUrl: string | null = null,
    userAvatarData: string | null = null,
    position: number = 0,
    lastUsageIndex: number = 0,
    isTokenValid: boolean = true
  ) {
    this.userId = userId;
    this.displayName = displayName;
    this.avatarUrl = avatarUrl;
    this.userAvatarData = userAvatarData;
    this.position = position;
    this.lastUsageIndex = lastUsageIndex;
    this.isTokenValid = isTokenValid;
  }

  toMatrixUser(): MatrixUser {
    return new MatrixUser(this.userId, this.displayName, this.avatarUrl, null, null, this.userAvatarData);
  }

  withUsage(position: number, lastUsageIndex: number): SessionData {
    return new SessionData(
      this.userId,
      this.displayName,
      this.avatarUrl,
      this.userAvatarData,
      position,
      lastUsageIndex,
      this.isTokenValid
    );
  }

  withTokenValid(valid: boolean): SessionData {
    return new SessionData(
      this.userId,
      this.displayName,
      this.avatarUrl,
      this.userAvatarData,
      this.position,
      this.lastUsageIndex,
      valid
    );
  }
}

export class LoggedInState {
  isLoggedIn: boolean;
  sessionId: string;
  isTokenValid: boolean;

  constructor(isLoggedIn: boolean, sessionId: string = '', isTokenValid: boolean = true) {
    this.isLoggedIn = isLoggedIn;
    this.sessionId = sessionId;
    this.isTokenValid = isTokenValid;
  }

  static notLoggedIn(): LoggedInState {
    return new LoggedInState(false, '', false);
  }

  static loggedIn(sessionId: string, isTokenValid: boolean): LoggedInState {
    return new LoggedInState(true, sessionId, isTokenValid);
  }
}

export type SessionsListener = (sessions: SessionData[]) => void;
export type LoggedInStateListener = (state: LoggedInState) => void;

export interface SessionStore {
  getAllSessions(): SessionData[];
  getSession(sessionId: string): SessionData | null;
  getLatestSession(): SessionData | null;
  setLatestSession(sessionId: string): void;
  addSession(sessionData: SessionData): void;
  updateData(sessionData: SessionData): void;
  removeSession(sessionId: string): void;
  addSessionsListener(listener: SessionsListener): void;
  addLoggedInStateListener(listener: LoggedInStateListener): void;
}
