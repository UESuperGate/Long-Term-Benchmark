/*
 * Fixture-backed external leaves for OpenHarmony ArkTS.
 */
import {
  AliasResult, ClientSessionDelegate, CurrentUserMembership, DisplayedStatus, DmResult,
  FfiClient, FfiClientBuilder, FfiClientResult, LoggedInState, LoggedInStateListener, MatrixUser,
  ProfileListener, ResolvedRoomAlias, RoomAlias, RoomId, RoomInfo, RoomInfoResult, SessionData,
  SessionsListener, SessionStore, UserId, UserStatus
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

function boolVal(value: Record<string, Object>, key: string, fallback: boolean = false): boolean {
  const v = value[key];
  return typeof v === 'boolean' ? v : fallback;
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

function parseMembership(raw: string): CurrentUserMembership {
  if (raw === 'INVITED') {
    return CurrentUserMembership.INVITED;
  }
  if (raw === 'LEFT') {
    return CurrentUserMembership.LEFT;
  }
  return CurrentUserMembership.JOINED;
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
    return this.sessions.slice().sort((a: SessionData, b: SessionData) => b.lastUsageIndex - a.lastUsageIndex);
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
    listener(this.getAllSessions());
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
    const snap = this.getAllSessions();
    for (const listener of this.sessionsListeners.slice()) {
      listener(snap);
    }
    const state = this.currentLoggedInState();
    for (const listener of this.loggedInListeners.slice()) {
      listener(state);
    }
  }
}

class RoomSpec {
  info: RoomInfo;
  lookupFails: boolean;

  constructor(info: RoomInfo, lookupFails: boolean) {
    this.info = info;
    this.lookupFails = lookupFails;
  }
}

class LookupSpec {
  roomId: RoomId | null;
  fails: boolean;

  constructor(roomId: RoomId | null, fails: boolean) {
    this.roomId = roomId;
    this.fails = fails;
  }
}

class FixtureClient implements FfiClient {
  userId: string;
  private profile: MatrixUser;
  private profileListeners: ProfileListener[] = [];
  private roomsMap: Map<string, RoomSpec> = new Map<string, RoomSpec>();
  private aliasesMap: Map<string, LookupSpec> = new Map<string, LookupSpec>();
  private dmMap: Map<string, LookupSpec> = new Map<string, LookupSpec>();
  private log: EffectLog;
  private onLogout: (uid: string) => void;

  constructor(userId: string, json: Record<string, Object>, log: EffectLog, onLogout: (uid: string) => void) {
    this.userId = userId;
    this.log = log;
    this.onLogout = onLogout;
    const status = parseDisplayedStatus(json);
    const rawStatus = status !== null ? new UserStatus(status.emoji, status.text) : null;
    this.profile = new MatrixUser(
      userId,
      strOrNull(json, 'displayName'),
      strOrNull(json, 'avatarUrl'),
      status,
      rawStatus,
      strOrNull(json, 'avatarThumbnail')
    );

    const roomsArr = objList(json, 'rooms');
    for (let i = 0; i < roomsArr.length; i++) {
      const obj = roomsArr[i];
      const rid = str(obj, 'roomId');
      const rname = str(obj, 'name', rid);
      const membership = parseMembership(str(obj, 'membership', 'JOINED'));
      const fails = boolVal(obj, 'lookupFails', false);
      this.roomsMap.set(rid, new RoomSpec(new RoomInfo(rid, rname, membership), fails));
    }

    const aliasesRaw = json['roomAliases'];
    if (aliasesRaw !== undefined && aliasesRaw !== null) {
      const aliasesObj = aliasesRaw as Record<string, Object>;
      const keys = Object.keys(aliasesObj);
      for (let i = 0; i < keys.length; i++) {
        const alias = keys[i];
        const entry = aliasesObj[alias];
        if (typeof entry === 'string' && entry.length > 0) {
          this.aliasesMap.set(alias, new LookupSpec(entry, false));
        } else if (entry !== undefined && entry !== null && typeof entry === 'object') {
          const obj = entry as Record<string, Object>;
          this.aliasesMap.set(alias, new LookupSpec(strOrNull(obj, 'roomId'), boolVal(obj, 'fails', false)));
        } else {
          this.aliasesMap.set(alias, new LookupSpec(null, false));
        }
      }
    }

    const dmRaw = json['dmRooms'];
    if (dmRaw !== undefined && dmRaw !== null) {
      const dmObj = dmRaw as Record<string, Object>;
      const keys = Object.keys(dmObj);
      for (let i = 0; i < keys.length; i++) {
        const target = keys[i];
        const entry = dmObj[target];
        if (typeof entry === 'string' && entry.length > 0) {
          this.dmMap.set(target, new LookupSpec(entry, false));
        } else if (entry !== undefined && entry !== null && typeof entry === 'object') {
          const obj = entry as Record<string, Object>;
          this.dmMap.set(target, new LookupSpec(strOrNull(obj, 'roomId'), boolVal(obj, 'fails', false)));
        } else {
          this.dmMap.set(target, new LookupSpec(null, false));
        }
      }
    }
  }

  userProfile(): MatrixUser {
    return this.profile;
  }

  getRoomInfo(roomId: RoomId): RoomInfoResult {
    const spec = this.roomsMap.get(roomId);
    if (spec === undefined) {
      return RoomInfoResult.success(null);
    }
    if (spec.lookupFails) {
      return RoomInfoResult.failure();
    }
    return RoomInfoResult.success(spec.info);
  }

  resolveRoomAlias(roomAlias: RoomAlias): AliasResult {
    const spec = this.aliasesMap.get(roomAlias);
    if (spec === undefined) {
      return AliasResult.success(null);
    }
    if (spec.fails) {
      return AliasResult.failure();
    }
    return AliasResult.success(spec.roomId !== null ? new ResolvedRoomAlias(spec.roomId) : null);
  }

  findDM(userId: UserId): DmResult {
    const spec = this.dmMap.get(userId);
    if (spec === undefined) {
      return DmResult.success(null);
    }
    if (spec.fails) {
      return DmResult.failure();
    }
    return DmResult.success(spec.roomId);
  }

  addProfileListener(listener: ProfileListener): void {
    this.profileListeners.push(listener);
  }

  logout(_userInitiated: boolean): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'logout';
    row['sessionId'] = this.userId;
    this.log.emit(row);
    this.onLogout(this.userId);
  }

  updateRoomMembership(roomId: string, membership: CurrentUserMembership, name: string | null): void {
    const existing = this.roomsMap.get(roomId);
    const resolvedName = name !== null ? name : (existing !== undefined ? existing.info.name : roomId);
    this.roomsMap.set(roomId, new RoomSpec(new RoomInfo(roomId, resolvedName, membership), false));
  }

  update(displayName: string | null, displayedStatus: DisplayedStatus | null): void {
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
  }
}

export class FixtureSdk implements FfiClientBuilder {
  private log: EffectLog;
  private sessionSpecs: Map<string, Record<string, Object>> = new Map<string, Record<string, Object>>();
  private builtClients: Map<string, FixtureClient> = new Map<string, FixtureClient>();
  private delegates: Map<string, ClientSessionDelegate> = new Map<string, ClientSessionDelegate>();

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    const rows = objList(given, 'sessions');
    for (let i = 0; i < rows.length; i++) {
      const cloned = JSON.parse(JSON.stringify(rows[i])) as Record<string, Object>;
      this.sessionSpecs.set(str(cloned, 'userId'), cloned);
    }
  }

  registerSession(spec: Record<string, Object>): void {
    const cloned = JSON.parse(JSON.stringify(spec)) as Record<string, Object>;
    this.sessionSpecs.set(str(cloned, 'userId'), cloned);
  }

  setRestoreState(userId: string, restoreFails: boolean | null): void {
    const spec = this.sessionSpecs.get(userId);
    if (spec !== undefined && restoreFails !== null) {
      spec['restoreFails'] = restoreFails;
    }
  }

  updateRoomMembership(userId: string, roomId: string, membership: CurrentUserMembership, name: string | null): void {
    const existing = this.builtClients.get(userId);
    if (existing !== undefined) {
      existing.updateRoomMembership(roomId, membership, name);
    }
    const spec = this.sessionSpecs.get(userId);
    if (spec === undefined) {
      return;
    }
    let rooms = spec['rooms'] as Record<string, Object>[] | undefined;
    if (!Array.isArray(rooms)) {
      rooms = [];
      spec['rooms'] = rooms;
    }
    let updated = false;
    for (let i = 0; i < rooms.length; i++) {
      const obj = rooms[i];
      if (str(obj, 'roomId') === roomId) {
        obj['membership'] = membership as string;
        if (name !== null) {
          obj['name'] = name;
        }
        updated = true;
        break;
      }
    }
    if (!updated) {
      const row: Record<string, Object> = {};
      row['roomId'] = roomId;
      row['name'] = name !== null ? name : roomId;
      row['membership'] = membership as string;
      rooms.push(row);
    }
  }

  updateProfile(userId: string, displayName: string | null, displayedStatus: DisplayedStatus | null): void {
    const client = this.builtClients.get(userId);
    if (client !== undefined) {
      client.update(displayName, displayedStatus);
    }
  }

  build(userId: string, sessionDelegate: ClientSessionDelegate): FfiClientResult {
    const json = this.sessionSpecs.get(userId);
    if (json === undefined) {
      return new FfiClientResult(null, new Error(`No stored session for ${userId}`));
    }
    if (boolVal(json, 'restoreFails', false)) {
      return new FfiClientResult(null, new Error(`Could not restore ${userId}`));
    }
    this.delegates.set(userId, sessionDelegate);
    let client = this.builtClients.get(userId);
    if (client === undefined) {
      client = new FixtureClient(userId, json, this.log, (uid: string) => {
        this.builtClients.delete(uid);
      });
      this.builtClients.set(userId, client);
    }
    return new FfiClientResult(client, null);
  }
}
