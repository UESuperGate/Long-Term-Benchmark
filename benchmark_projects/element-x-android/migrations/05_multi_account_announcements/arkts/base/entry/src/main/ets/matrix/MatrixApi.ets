/*
 * ArkTS port of the Element X Android Matrix API, preferences, feature flags, and session storage.
 */
export type SessionId = string;
export type RoomId = string;

export enum RecoveryState {
  UNKNOWN = 'UNKNOWN',
  WAITING_FOR_SYNC = 'WAITING_FOR_SYNC',
  DISABLED = 'DISABLED',
  INCOMPLETE = 'INCOMPLETE',
  ENABLED = 'ENABLED'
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

export class RoomInfo {
  id: RoomId;
  name: string;

  constructor(id: RoomId, name: string) {
    this.id = id;
    this.name = name;
  }
}

export type ProfileListener = (profile: MatrixUser) => void;
export type UnreadCountListener = (count: number) => void;

export interface MatrixClient {
  sessionId: SessionId;
  userProfile(): MatrixUser;
  recoveryState(): RecoveryState;
  showFullScreenIntentBanner(): boolean;
  showBatteryOptimizationBanner(): boolean;
  isLastDevice(): boolean;
  isBackupUploadSteady(): boolean;
  rooms(): RoomInfo[];
  totalUnreadCount(): number;
  dismissFullScreenIntentBanner(): void;
  dismissBatteryOptimizationBanner(): void;
  addProfileListener(listener: ProfileListener): void;
  addUnreadCountListener(listener: UnreadCountListener): void;
  logout(userInitiated: boolean, ignoreSdkError: boolean): void;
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
  recoveryState(): RecoveryState;
  showFullScreenIntentBanner(): boolean;
  showBatteryOptimizationBanner(): boolean;
  isLastDevice(): boolean;
  isBackupUploadSteady(): boolean;
  rooms(): RoomInfo[];
  totalUnreadCount(): number;
  dismissFullScreenIntentBanner(): void;
  dismissBatteryOptimizationBanner(): void;
  addProfileListener(listener: ProfileListener): void;
  addUnreadCountListener(listener: UnreadCountListener): void;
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

  withTokenValid(isTokenValid: boolean): SessionData {
    return new SessionData(this.userId, this.displayName, this.avatarUrl, this.userAvatarData,
      this.position, this.lastUsageIndex, isTokenValid);
  }

  withUsage(position: number, lastUsageIndex: number): SessionData {
    return new SessionData(this.userId, this.displayName, this.avatarUrl, this.userAvatarData,
      position, lastUsageIndex, this.isTokenValid);
  }

  toMatrixUserBase(): MatrixUser {
    return new MatrixUser(this.userId, this.displayName, this.avatarUrl, null, null, null);
  }

  toMatrixUserFinal(): MatrixUser {
    return new MatrixUser(this.userId, this.displayName, this.avatarUrl, null, null, this.userAvatarData);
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

// --- libraries/featureflag & preferences -----------------------------------------------------------------------

export enum FeatureFlags {
  MultiAccount = 'feature.multi_account'
}

export interface FeatureFlagService {
  isFeatureEnabled(flag: FeatureFlags): boolean;
}

export type ExpandedListener = (expanded: boolean) => void;

export interface AppPreferencesStore {
  isOtherAccountsExpanded(): boolean;
  setOtherAccountsExpanded(expanded: boolean): void;
  addOtherAccountsExpandedListener(listener: ExpandedListener): void;
}

export type PrefsListener = () => void;

export interface AnnouncementPreferencesStore {
  getStatusOrdinal(key: string): number | null;
  setStatusOrdinal(key: string, ordinal: number): void;
  clear(): void;
  addListener(listener: PrefsListener): void;
}
