/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK and the system notification manager.
 * Production code only sees the interfaces from matrix/MatrixApi and push/Notifications.
 * Every externally visible call is appended to the effect log.
 */
import {
  HeartBeatListener, MatrixClient, MatrixClientProvider, MembershipChange, RoomId, RoomInfo, RoomListService, RoomListState,
  RoomListStateListener, RoomMembershipListener, RoomMembershipObserver, RoomMembershipUpdate, SessionId, Subscription,
  SyncService
} from '../../matrix/MatrixApi';
import { javaStringHashCode, NotificationDisplayer, NotificationManager, StatusBarNotification } from '../../push/Notifications';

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

function num(value: Record<string, Object>, key: string): number {
  const v = value[key];
  return typeof v === 'number' ? v : 0;
}

class ListenerSubscription<T> implements Subscription {
  private owner: Listeners<T>;
  private listener: (value: T) => void;

  constructor(owner: Listeners<T>, listener: (value: T) => void) {
    this.owner = owner;
    this.listener = listener;
  }

  cancel(): void {
    this.owner.remove(this.listener);
  }
}

class Listeners<T> {
  private items: ((value: T) => void)[] = [];

  add(listener: (value: T) => void): Subscription {
    this.items.push(listener);
    return new ListenerSubscription<T>(this, listener);
  }

  remove(listener: (value: T) => void): void {
    this.items = this.items.filter((item: (value: T) => void) => item !== listener);
  }

  fire(value: T): void {
    for (const item of this.items.slice()) {
      item(value);
    }
  }
}

/** The system notification shade, seeded from the fixture. Ids follow the platform's per-session offsets. */
export class FixtureNotificationManager implements NotificationManager, NotificationDisplayer {
  private sessionId: string;
  private log: EffectLog;
  private idsByKind: Map<string, number> = new Map<string, number>();
  private shown: StatusBarNotification[] = [];

  constructor(given: Record<string, Object>, sessionId: string, log: EffectLog) {
    this.sessionId = sessionId;
    this.log = log;
    const offset = Math.abs(javaStringHashCode(sessionId) % 100000) * 10;
    this.idsByKind.set('fallback', offset - 1);
    this.idsByKind.set('summary', offset);
    this.idsByKind.set('message', offset + 1);
    this.idsByKind.set('event', offset + 2);
    this.idsByKind.set('invite', offset + 3);
    const rows = Array.isArray(given['notifications']) ? given['notifications'] as Record<string, Object>[] : [];
    for (const row of rows) {
      const kind = str(row, 'kind');
      const tag = row['tag'] !== undefined && row['tag'] !== null ? str(row, 'tag') : (kind === 'fallback' ? 'FALLBACK' : null);
      this.shown.push(new StatusBarNotification(tag, this.idsByKind.get(kind) ?? 0, sessionId));
    }
  }

  private kindOf(id: number): string {
    let kind = 'unknown';
    this.idsByKind.forEach((value: number, key: string) => {
      if (value === id) {
        kind = key;
      }
    });
    return kind;
  }

  activeNotifications(): StatusBarNotification[] {
    return this.shown.slice();
  }

  cancelNotification(tag: string | null, id: number): void {
    const before = this.shown.length;
    this.shown = this.shown.filter((n: StatusBarNotification) => !(n.tag === tag && n.id === id));
    if (this.shown.length !== before) {
      const row: Record<string, Object | null> = { 'name': 'cancelNotification', 'kind': this.kindOf(id), 'tag': tag };
      this.log.emit(row);
    }
  }

  snapshot(): Record<string, Object | null>[] {
    return this.shown.map((n: StatusBarNotification) => {
      const row: Record<string, Object | null> = { 'kind': this.kindOf(n.id), 'tag': n.tag };
      return row;
    });
  }
}

class FixtureSyncService implements SyncService {
  heartBeat: Listeners<number> = new Listeners<number>();

  addHeartBeatListener(listener: HeartBeatListener): Subscription {
    return this.heartBeat.add((_value: number) => listener());
  }
}

class FixtureRoomListService implements RoomListService {
  state: Listeners<RoomListState> = new Listeners<RoomListState>();

  addStateListener(listener: RoomListStateListener): Subscription {
    return this.state.add(listener);
  }
}

class FixtureMembershipObserver implements RoomMembershipObserver {
  updates: Listeners<RoomMembershipUpdate> = new Listeners<RoomMembershipUpdate>();

  addListener(listener: RoomMembershipListener): Subscription {
    return this.updates.add(listener);
  }
}

export class FixtureMatrixClient implements MatrixClient, MatrixClientProvider {
  sessionId: SessionId;
  syncService: SyncService;
  roomListService: RoomListService;
  roomMembershipObserver: RoomMembershipObserver;
  private rooms: Map<string, RoomInfo> = new Map<string, RoomInfo>();
  private totalUnread: Object;
  private restoreFailures: number;
  private sync: FixtureSyncService = new FixtureSyncService();
  private roomList: FixtureRoomListService = new FixtureRoomListService();
  private membership: FixtureMembershipObserver = new FixtureMembershipObserver();

  constructor(given: Record<string, Object>) {
    this.sessionId = str(given, 'sessionId', '@me:example.org');
    this.totalUnread = given['totalUnreadCount'] !== undefined ? given['totalUnreadCount'] : 0;
    this.restoreFailures = num(given, 'clientRestoreFailures');
    this.syncService = this.sync;
    this.roomListService = this.roomList;
    this.roomMembershipObserver = this.membership;
    this.applyRooms(given['rooms']);
  }

  private applyRooms(value: Object | undefined): void {
    if (!Array.isArray(value)) {
      return;
    }
    for (const row of value as Record<string, Object>[]) {
      const unread = row['unread'] !== undefined ? row['unread'] as Record<string, Object> : {} as Record<string, Object>;
      const roomId = str(row, 'roomId');
      this.rooms.set(roomId, new RoomInfo(roomId, str(row, 'name'), num(unread, 'notifications'), num(unread, 'messages'),
        num(unread, 'mentions')));
    }
  }

  /** A sync response arrived: apply the room updates it carried, then notify heartbeat listeners. */
  receiveSyncResponse(event: Record<string, Object>): void {
    this.applyRooms(event['rooms']);
    if (event['totalUnreadCount'] !== undefined) {
      this.totalUnread = event['totalUnreadCount'];
    }
    this.sync.heartBeat.fire(0);
  }

  setRoomListState(state: RoomListState): void {
    this.roomList.state.fire(state);
  }

  receiveMembershipUpdate(event: Record<string, Object>): void {
    this.membership.updates.fire(new RoomMembershipUpdate(str(event, 'roomId'), event['isSpace'] === true,
      event['isUserInRoom'] === true, str(event, 'change') as MembershipChange));
  }

  getRoomInfo(roomId: RoomId): RoomInfo | null {
    return this.rooms.get(roomId) ?? null;
  }

  totalUnreadCount(): number | null {
    return typeof this.totalUnread === 'number' ? this.totalUnread as number : null;
  }

  getOrRestore(sessionId: SessionId): MatrixClient | null {
    if (sessionId !== this.sessionId) {
      return null;
    }
    if (this.restoreFailures > 0) {
      this.restoreFailures--;
      return null;
    }
    return this;
  }
}
