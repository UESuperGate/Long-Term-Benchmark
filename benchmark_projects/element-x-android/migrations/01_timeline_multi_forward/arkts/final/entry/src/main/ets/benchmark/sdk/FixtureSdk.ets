/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK and platform services.
 * Production code only sees the interfaces from matrix/MatrixApi and featureflag/FeatureFlags.
 * Every externally visible call is appended to the effect log.
 */
import {
  CurrentUserMembership, EventContent, EventContentKind, JoinedRoom, MatrixClient, MessageContent, RoomId, RoomInfo,
  RoomListService, RoomTimeline
} from '../../matrix/MatrixApi';
import { FeatureFlagListener, FeatureFlagService, FeatureFlags, featureFlagDefault } from '../../featureflag/FeatureFlags';
import { TimelineEventItem, TimelineGroupedEvents, TimelineItem, TimelineVirtualItem } from '../../timeline/Timeline';

export class EffectLog {
  rows: Record<string, Object>[] = [];

  emit(row: Record<string, Object>): void {
    this.rows.push(row);
  }
}

function str(value: Record<string, Object>, key: string, fallback: string = ''): string {
  const v = value[key];
  return typeof v === 'string' ? v : fallback;
}

function bool(value: Record<string, Object>, key: string, fallback: boolean = false): boolean {
  const v = value[key];
  return typeof v === 'boolean' ? v : fallback;
}

function list(value: Record<string, Object>, key: string): Record<string, Object>[] {
  const v = value[key];
  return Array.isArray(v) ? v as Record<string, Object>[] : [];
}

class FixtureRoomTimeline implements RoomTimeline {
  private info: Record<string, Object>;
  private log: EffectLog;

  constructor(info: Record<string, Object>, log: EffectLog) {
    this.info = info;
    this.log = log;
  }

  send(content: MessageContent): void {
    const roomId = str(this.info, 'roomId');
    const outcome = str(this.info, 'send', 'ok');
    const row: Record<string, Object> = { 'name': 'send', 'roomId': roomId, 'body': content.body, 'result': outcome };
    this.log.emit(row);
    if (outcome === 'timeout') {
      throw new Error(`Timed out sending to ${roomId}`);
    } else if (outcome !== 'ok') {
      throw new Error(`homeserver rejected the event in ${roomId}`);
    }
  }
}

class FixtureRoom implements JoinedRoom {
  roomId: RoomId;
  private info: Record<string, Object>;
  private log: EffectLog;

  constructor(info: Record<string, Object>, log: EffectLog) {
    this.info = info;
    this.log = log;
    this.roomId = str(info, 'roomId');
  }

  timeline(): RoomTimeline {
    return new FixtureRoomTimeline(this.info, this.log);
  }
}

class FixtureRoomListService implements RoomListService {
  private rooms: Record<string, Object>[];
  private log: EffectLog;

  constructor(rooms: Record<string, Object>[], log: EffectLog) {
    this.rooms = rooms;
    this.log = log;
  }

  roomSummaries(): RoomInfo[] {
    return this.rooms.map((room: Record<string, Object>) => new RoomInfo(
      str(room, 'roomId'),
      str(room, 'name', str(room, 'roomId')),
      str(room, 'membership', 'JOINED') as CurrentUserMembership,
      bool(room, 'isSpace')
    ));
  }

  roomOrNull(roomId: RoomId): JoinedRoom | null {
    for (const room of this.rooms) {
      if (str(room, 'roomId') === roomId && str(room, 'membership', 'JOINED') === 'JOINED') {
        return new FixtureRoom(room, this.log);
      }
    }
    return null;
  }
}

export class FixtureMatrixClient implements MatrixClient {
  roomListService: RoomListService;
  private recent: RoomId[];

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.roomListService = new FixtureRoomListService(list(given, 'rooms'), log);
    const recent = given['recentlyVisitedRoomIds'];
    this.recent = Array.isArray(recent) ? recent as RoomId[] : [];
  }

  recentlyVisitedRoomIds(): RoomId[] {
    return this.recent.slice();
  }
}

export class FixtureFeatureFlagService implements FeatureFlagService {
  private values: Map<string, boolean> = new Map<string, boolean>();
  private listeners: Map<string, FeatureFlagListener[]> = new Map<string, FeatureFlagListener[]>();

  constructor(flags: Record<string, Object> | undefined) {
    if (flags !== undefined) {
      for (const key of Object.keys(flags)) {
        this.values.set(key, flags[key] === true);
      }
    }
  }

  isFeatureEnabled(flag: FeatureFlags): boolean {
    const value = this.values.get(flag as string);
    return value !== undefined ? value : featureFlagDefault(flag);
  }

  observe(flag: FeatureFlags, listener: FeatureFlagListener): void {
    const key = flag as string;
    const current = this.listeners.get(key) ?? [];
    current.push(listener);
    this.listeners.set(key, current);
    listener(this.isFeatureEnabled(flag));
  }

  /** A remote config or developer settings change. */
  set(name: string, enabled: boolean): void {
    this.values.set(name, enabled);
    for (const listener of (this.listeners.get(name) ?? []).slice()) {
      listener(enabled);
    }
  }
}

export class FixtureTimeline {
  static parse(items: Record<string, Object>[]): TimelineItem[] {
    return items.map((item: Record<string, Object>) => FixtureTimeline.parseItem(item));
  }

  static parseEvent(item: Record<string, Object>): TimelineEventItem {
    const kind = str(item, 'kind');
    let content: EventContent;
    switch (kind) {
      case 'text':
        content = new EventContent(EventContentKind.TEXT, str(item, 'body'));
        break;
      case 'image':
        content = new EventContent(EventContentKind.IMAGE, str(item, 'filename'));
        break;
      case 'file':
        content = new EventContent(EventContentKind.FILE, str(item, 'filename'));
        break;
      case 'location':
        content = new EventContent(EventContentKind.LOCATION, str(item, 'geoUri'), bool(item, 'isLive'));
        break;
      case 'poll':
        content = new EventContent(EventContentKind.POLL, str(item, 'question'));
        break;
      case 'redacted':
        content = new EventContent(EventContentKind.REDACTED, '');
        break;
      case 'state':
        content = new EventContent(EventContentKind.STATE, str(item, 'text'));
        break;
      default:
        throw new Error(`unknown timeline item kind ${kind}`);
    }
    const eventId = str(item, 'eventId');
    return new TimelineEventItem(eventId.length > 0 ? eventId : null, bool(item, 'isRemote', true), content);
  }

  static parseItem(item: Record<string, Object>): TimelineItem {
    const kind = str(item, 'kind');
    if (kind === 'group') {
      return new TimelineGroupedEvents(str(item, 'id'),
        list(item, 'events').map((event: Record<string, Object>) => FixtureTimeline.parseEvent(event)));
    }
    if (kind === 'virtual') {
      return new TimelineVirtualItem(str(item, 'id'));
    }
    return FixtureTimeline.parseEvent(item);
  }
}
