/*
 * Fixture-backed external leaves for OpenHarmony ArkTS.
 */
import {
  AnnouncementPreferencesStore, AppPreferencesStore, ClientSessionDelegate, DisplayedStatus, ExpandedListener,
  FeatureFlagService, FeatureFlags, FfiClient, FfiClientBuilder, FfiClientResult, LoggedInState,
  LoggedInStateListener, MatrixUser, PrefsListener, ProfileListener, RecoveryState, RoomInfo, SessionData,
  SessionsListener, SessionStore, UnreadCountListener, UserStatus
} from '../../matrix/MatrixApi';

export class EffectLog {
  rows: Record<string, Object | null>[] = [];

  emit(row: Record<string, Object | null>): void {
    this.rows.push(row);
  }
}

function strOrNull(value: Record<string, Object>, key: string): string | null {
  const v = value[key];
  if (typeof v === 'string' && v.length > 0) {
    return v;
  }
  return null;
}

function str(value: Record<string, Object>, key: string, fallback: string = ''): string {
  const v = value[key];
  return typeof v === 'string' ? v : fallback;
}

function num(value: Record<string, Object>, key: string, fallback: number = 0): number {
  const v = value[key];
  return typeof v === 'number' ? v : fallback;
}

function objList(value: Record<string, Object>, key: string): Record<string, Object>[] {
  const v = value[key];
  if (!Array.isArray(v)) {
    return [];
  }
  const items = v as Object[];
  const result: Record<string, Object>[] = [];
  for (let i = 0; i < items.length; i++) {
    result.push(items[i] as Record<string, Object>);
  }
  return result;
}

function parseDisplayedStatus(value: Record<string, Object>): DisplayedStatus | null {
  const raw = value['displayedStatus'];
  if (raw === undefined || raw === null) {
    return null;
  }
  const obj = raw as Record<string, Object>;
  return new DisplayedStatus(str(obj, 'type', 'UserSet'), strOrNull(obj, 'emoji'), strOrNull(obj, 'text'));
}

export class FixtureSessionStore implements SessionStore {
  private sessions: SessionData[] = [];
  private sessionsListeners: SessionsListener[] = [];
  private loggedInListeners: LoggedInStateListener[] = [];

  constructor(given: Record<string, Object>) {
    const rows = objList(given, 'sessions');
    const explicitLatest = strOrNull(given, 'latestSessionId') ?? (rows.length > 0 ? str(rows[0], 'userId') : null);
    for (let i = 0; i < rows.length; i++) {
      const row = rows[i];
      const userId = str(row, 'userId');
      const pos = row['position'] !== undefined ? num(row, 'position', i) : i;
      const usage = userId === explicitLatest ? rows.length + 1 : rows.length - i;
      this.sessions.push(new SessionData(
        userId,
        strOrNull(row, 'displayName'),
        strOrNull(row, 'avatarUrl'),
        strOrNull(row, 'avatarThumbnail'),
        pos,
        usage,
        row['isTokenValid'] !== false
      ));
    }
  }

  get latestSessionId(): string | null {
    const latest = this.getLatestSession();
    return latest !== null ? latest.userId : null;
  }

  getAllSessions(): SessionData[] {
    return this.sessions.slice();
  }

  getSession(sessionId: string): SessionData | null {
    for (const s of this.sessions) {
      if (s.userId === sessionId) {
        return s;
      }
    }
    return null;
  }

  getLatestSession(): SessionData | null {
    if (this.sessions.length === 0) {
      return null;
    }
    let best = this.sessions[0];
    for (let i = 1; i < this.sessions.length; i++) {
      if (this.sessions[i].lastUsageIndex > best.lastUsageIndex) {
        best = this.sessions[i];
      }
    }
    return best;
  }

  setLatestSession(sessionId: string): void {
    const idx = this.sessions.findIndex((s: SessionData) => s.userId === sessionId);
    if (idx < 0) {
      return;
    }
    const latest = this.getLatestSession();
    if (latest !== null && latest.userId === sessionId) {
      return;
    }
    let maxUsage = 0;
    for (const s of this.sessions) {
      if (s.lastUsageIndex > maxUsage) {
        maxUsage = s.lastUsageIndex;
      }
    }
    const old = this.sessions[idx];
    this.sessions[idx] = old.withUsage(old.position, maxUsage + 1);
    this.notifyListeners();
  }

  addSession(sessionData: SessionData): void {
    let maxPos = -1;
    let maxUsage = 0;
    for (const s of this.sessions) {
      if (s.position > maxPos) {
        maxPos = s.position;
      }
      if (s.lastUsageIndex > maxUsage) {
        maxUsage = s.lastUsageIndex;
      }
    }
    this.sessions = this.sessions.filter((s: SessionData) => s.userId !== sessionData.userId);
    this.sessions.push(sessionData.withUsage(maxPos + 1, maxUsage + 1));
    this.notifyListeners();
  }

  updateData(sessionData: SessionData): void {
    const idx = this.sessions.findIndex((s: SessionData) => s.userId === sessionData.userId);
    if (idx < 0) {
      return;
    }
    this.sessions[idx] = sessionData;
    this.notifyListeners();
  }

  removeSession(sessionId: string): void {
    const before = this.sessions.length;
    this.sessions = this.sessions.filter((s: SessionData) => s.userId !== sessionId);
    if (this.sessions.length !== before) {
      this.notifyListeners();
    }
  }

  addSessionsListener(listener: SessionsListener): void {
    this.sessionsListeners.push(listener);
    listener(this.sessions.slice());
  }

  addLoggedInStateListener(listener: LoggedInStateListener): void {
    this.loggedInListeners.push(listener);
    listener(this.currentLoggedInState());
  }

  private currentLoggedInState(): LoggedInState {
    const latest = this.getLatestSession();
    if (latest === null) {
      return LoggedInState.notLoggedIn();
    }
    return LoggedInState.loggedIn(latest.userId, latest.isTokenValid);
  }

  private notifyListeners(): void {
    const snapshot = this.sessions.slice();
    for (const listener of this.sessionsListeners.slice()) {
      listener(snapshot);
    }
    const state = this.currentLoggedInState();
    for (const listener of this.loggedInListeners.slice()) {
      listener(state);
    }
  }
}

export class FixtureFeatureFlagService implements FeatureFlagService {
  private multiAccountEnabled: boolean;

  constructor(given: Record<string, Object>) {
    this.multiAccountEnabled = given['multiAccountEnabled'] !== false;
  }

  isFeatureEnabled(flag: FeatureFlags): boolean {
    if (flag === FeatureFlags.MultiAccount) {
      return this.multiAccountEnabled;
    }
    return false;
  }
}

export class FixtureAppPreferencesStore implements AppPreferencesStore {
  private otherAccountsExpanded: boolean;
  private listeners: ExpandedListener[] = [];

  constructor(given: Record<string, Object>) {
    this.otherAccountsExpanded = given['isOtherAccountsSectionExpanded'] !== false;
  }

  isOtherAccountsExpanded(): boolean {
    return this.otherAccountsExpanded;
  }

  setOtherAccountsExpanded(expanded: boolean): void {
    this.otherAccountsExpanded = expanded;
    for (const listener of this.listeners.slice()) {
      listener(expanded);
    }
  }

  addOtherAccountsExpandedListener(listener: ExpandedListener): void {
    this.listeners.push(listener);
  }
}

export class FixtureAnnouncementPreferences implements AnnouncementPreferencesStore {
  private statuses: Map<string, number> = new Map<string, number>();
  private listeners: PrefsListener[] = [];

  constructor(given: Record<string, Object>) {
    const raw = given['announcements'];
    if (raw !== undefined && raw !== null) {
      const obj = raw as Record<string, Object>;
      const keys = Object.keys(obj);
      for (const key of keys) {
        const val = str(obj, key, 'NeverShown');
        let ord = 0;
        if (val === 'Show') {
          ord = 1;
        } else if (val === 'Shown') {
          ord = 2;
        }
        this.statuses.set(key, ord);
      }
    }
  }

  getStatusOrdinal(key: string): number | null {
    const v = this.statuses.get(key);
    return v !== undefined ? v : null;
  }

  setStatusOrdinal(key: string, ordinal: number): void {
    this.statuses.set(key, ordinal);
    this.notify();
  }

  clear(): void {
    this.statuses.clear();
    this.notify();
  }

  addListener(listener: PrefsListener): void {
    this.listeners.push(listener);
  }

  private notify(): void {
    for (const listener of this.listeners.slice()) {
      listener();
    }
  }
}

class FixtureClient implements FfiClient {
  userId: string;
  private sdk: FixtureSdk;
  private profile: MatrixUser;
  private unread: number;
  private recovery: RecoveryState;
  private fullScreenBanner: boolean;
  private batteryBanner: boolean;
  private lastDevice: boolean;
  private backupSteady: boolean;
  private roomList: RoomInfo[] = [];
  private log: EffectLog;
  private profileListeners: ProfileListener[] = [];
  private unreadListeners: UnreadCountListener[] = [];

  constructor(sdk: FixtureSdk, userId: string, json: Record<string, Object>, log: EffectLog) {
    this.sdk = sdk;
    this.userId = userId;
    this.log = log;
    const status = parseDisplayedStatus(json);
    const raw = status !== null ? new UserStatus(status.emoji, status.text) : null;
    this.profile = new MatrixUser(
      userId,
      strOrNull(json, 'displayName'),
      strOrNull(json, 'avatarUrl'),
      status,
      raw,
      strOrNull(json, 'avatarThumbnail')
    );
    this.unread = num(json, 'unreadCount', 0);
    this.recovery = str(json, 'recoveryState', 'ENABLED') as RecoveryState;
    this.fullScreenBanner = json['showFullScreenIntentBanner'] === true;
    this.batteryBanner = json['showBatteryOptimizationBanner'] === true;
    this.lastDevice = json['isLastDevice'] === true;
    this.backupSteady = json['isBackupUploadSteady'] !== false;
    for (const r of objList(json, 'rooms')) {
      this.roomList.push(new RoomInfo(str(r, 'roomId'), str(r, 'name')));
    }
  }

  userProfile(): MatrixUser {
    return this.profile;
  }

  recoveryState(): RecoveryState {
    return this.recovery;
  }

  showFullScreenIntentBanner(): boolean {
    return this.fullScreenBanner;
  }

  showBatteryOptimizationBanner(): boolean {
    return this.batteryBanner;
  }

  isLastDevice(): boolean {
    return this.lastDevice;
  }

  isBackupUploadSteady(): boolean {
    return this.backupSteady;
  }

  rooms(): RoomInfo[] {
    return this.roomList.slice();
  }

  totalUnreadCount(): number {
    return this.unread;
  }

  dismissFullScreenIntentBanner(): void {
    this.fullScreenBanner = false;
  }

  dismissBatteryOptimizationBanner(): void {
    this.batteryBanner = false;
  }

  addProfileListener(listener: ProfileListener): void {
    this.profileListeners.push(listener);
  }

  addUnreadCountListener(listener: UnreadCountListener): void {
    this.unreadListeners.push(listener);
  }

  logout(_userInitiated: boolean): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'logout';
    row['sessionId'] = this.userId;
    this.log.emit(row);
    this.sdk.removeBuiltClient(this.userId);
  }

  update(displayName: string | null, displayedStatus: DisplayedStatus | null, unreadCount: number | null): void {
    const raw = displayedStatus !== null ? new UserStatus(displayedStatus.emoji, displayedStatus.text) : null;
    this.profile = new MatrixUser(
      this.profile.userId,
      displayName !== null ? displayName : this.profile.displayName,
      this.profile.avatarUrl,
      displayedStatus,
      raw,
      this.profile.avatarThumbnail
    );
    for (const listener of this.profileListeners.slice()) {
      listener(this.profile);
    }
    if (unreadCount !== null) {
      this.unread = unreadCount;
      for (const listener of this.unreadListeners.slice()) {
        listener(this.unread);
      }
    }
  }
}

export class FixtureSdk implements FfiClientBuilder {
  private sessionSpecs: Map<string, Record<string, Object>> = new Map<string, Record<string, Object>>();
  private builtClients: Map<string, FixtureClient> = new Map<string, FixtureClient>();
  private delegates: Map<string, ClientSessionDelegate> = new Map<string, ClientSessionDelegate>();
  private log: EffectLog;

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    for (const row of objList(given, 'sessions')) {
      this.sessionSpecs.set(str(row, 'userId'), row);
    }
  }

  registerSession(spec: Record<string, Object>): void {
    this.sessionSpecs.set(str(spec, 'userId'), spec);
  }

  build(userId: string, sessionDelegate: ClientSessionDelegate): FfiClientResult {
    const json = this.sessionSpecs.get(userId);
    if (json === undefined) {
      return new FfiClientResult(null, new Error(`No stored session for ${userId}`));
    }
    if (json['restoreFails'] === true) {
      return new FfiClientResult(null, new Error(`Could not restore ${userId}`));
    }
    this.delegates.set(userId, sessionDelegate);
    let client = this.builtClients.get(userId);
    if (client === undefined) {
      client = new FixtureClient(this, userId, json, this.log);
      this.builtClients.set(userId, client);
    }
    return new FfiClientResult(client, null);
  }

  removeBuiltClient(userId: string): void {
    this.builtClients.delete(userId);
  }

  updateProfile(userId: string, displayName: string | null, displayedStatus: DisplayedStatus | null,
    unreadCount: number | null): void {
    const client = this.builtClients.get(userId);
    if (client !== undefined) {
      client.update(displayName, displayedStatus, unreadCount);
    }
  }
}
