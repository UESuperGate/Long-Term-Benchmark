/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK and platform services.
 * Production code only sees the interfaces from matrix/MatrixApi and core/Platform.
 * Every externally visible SDK call is appended to the effect log.
 */
import { fileIo } from '@kit.CoreFileKit';
import { Cancellable, FeatureFlagService, FeatureFlags, PollCondition, PollDone, Poller } from '../../core/Platform';
import {
  CurrentUserMembership, MatrixClient, MessageSearch, MessageSearchPaginationState, MessageSearchResult,
  MessageSearchService, RoomId, RoomInfo, RoomList, RoomListFilter, RoomListFilterKind, RoomListService, SdkPendingTask,
  SearchBackfillService, SearchBackfillStrategy, SessionPaths
} from '../../matrix/MatrixApi';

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

function normalize(value: string): string {
  return value.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').trim();
}

function matches(filter: RoomListFilter, room: RoomInfo): boolean {
  switch (filter.kind) {
    case RoomListFilterKind.None:
      return true;
    case RoomListFilterKind.Joined:
      return room.currentUserMembership === CurrentUserMembership.JOINED;
    case RoomListFilterKind.NormalizedMatchRoomName:
      return normalize(room.name).includes(normalize(filter.pattern));
    case RoomListFilterKind.All:
      return filter.filters.every((inner: RoomListFilter) => matches(inner, room));
    default:
      return false;
  }
}

class PollEntry implements Cancellable {
  condition: PollCondition;
  onDone: PollDone;
  active: boolean = true;

  constructor(condition: PollCondition, onDone: PollDone) {
    this.condition = condition;
    this.onDone = onDone;
  }

  cancel(): void {
    this.active = false;
  }
}

/** Polls registered by production code; the fixture clock advances when the SDK reports progress. */
export class FixturePoller implements Poller {
  private entries: PollEntry[] = [];

  pollWhile(intervalMs: number, condition: PollCondition, onDone: PollDone): Cancellable {
    const entry = new PollEntry(condition, onDone);
    this.entries.push(entry);
    return entry;
  }

  advance(): void {
    for (const entry of this.entries.slice()) {
      if (entry.active && !entry.condition()) {
        entry.active = false;
        entry.onDone();
      }
    }
    this.entries = this.entries.filter((entry: PollEntry) => entry.active);
  }
}

class FixtureRoomList implements RoomList {
  private rooms: RoomInfo[];
  private filter: RoomListFilter = RoomListFilter.none();

  constructor(rooms: RoomInfo[]) {
    this.rooms = rooms;
  }

  summaries(): RoomInfo[] {
    return this.rooms.filter((room: RoomInfo) => matches(this.filter, room));
  }

  updateFilter(filter: RoomListFilter): void {
    this.filter = filter;
  }
}

class FixtureRoomListService implements RoomListService {
  private rooms: RoomInfo[];

  constructor(rooms: RoomInfo[]) {
    this.rooms = rooms;
  }

  createRoomList(): RoomList {
    return new FixtureRoomList(this.rooms);
  }
}

class FixtureMessageSearch implements MessageSearch {
  private searches: Record<string, Object>;
  private currentResults: MessageSearchResult[] = [];
  private pagination: MessageSearchPaginationState = new MessageSearchPaginationState(false, false);

  constructor(searches: Record<string, Object>) {
    this.searches = searches;
  }

  results(): MessageSearchResult[] {
    return this.currentResults;
  }

  paginationState(): MessageSearchPaginationState {
    return this.pagination;
  }

  setQuery(query: string): boolean {
    const entry = this.searches[query] as Record<string, Object> | undefined;
    const rows = entry !== undefined && Array.isArray(entry['results']) ? entry['results'] as Record<string, Object>[] : [];
    this.currentResults = rows.map((row: Record<string, Object>) =>
    new MessageSearchResult(str(row, 'roomId'), str(row, 'eventId'), str(row, 'senderId'), str(row, 'body')));
    const endReached = entry !== undefined ? entry['endReached'] !== false : query.length > 0;
    this.pagination = new MessageSearchPaginationState(false, endReached);
    return true;
  }
}

class FixtureMessageSearchService implements MessageSearchService {
  private searches: Record<string, Object>;

  constructor(searches: Record<string, Object>) {
    this.searches = searches;
  }

  createMessageSearch(): MessageSearch {
    return new FixtureMessageSearch(this.searches);
  }
}

class FixtureTask implements SdkPendingTask {
  finished: boolean = false;
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  isRunning(): boolean {
    return !this.finished;
  }

  close(): void {
    const row: Record<string, Object> = { 'name': 'closeSearchBackfill' };
    this.log.emit(row);
  }
}

class FixtureSearchBackfillService implements SearchBackfillService {
  tasks: FixtureTask[] = [];
  private log: EffectLog;
  private alreadyRunning: boolean;

  constructor(log: EffectLog, alreadyRunning: boolean) {
    this.log = log;
    this.alreadyRunning = alreadyRunning;
  }

  startSearchBackfill(strategy: SearchBackfillStrategy): SdkPendingTask | null {
    const row: Record<string, Object> = { 'name': 'startSearchBackfill', 'strategy': strategy as string };
    this.log.emit(row);
    if (this.alreadyRunning) {
      return null;
    }
    const task = new FixtureTask(this.log);
    this.tasks.push(task);
    return task;
  }
}

export class FixtureMatrixClient implements MatrixClient {
  roomListService: RoomListService;
  messageSearchService: MessageSearchService;
  searchBackfillService: SearchBackfillService;
  sessionPaths: SessionPaths;
  private rooms: RoomInfo[];
  private backfill: FixtureSearchBackfillService;

  constructor(given: Record<string, Object>, log: EffectLog, sessionPaths: SessionPaths) {
    const rows = Array.isArray(given['rooms']) ? given['rooms'] as Record<string, Object>[] : [];
    this.rooms = rows.map((room: Record<string, Object>) =>
    new RoomInfo(str(room, 'roomId'), str(room, 'name'), str(room, 'membership', 'JOINED') as CurrentUserMembership));
    const searches = given['messageSearch'] !== undefined ? given['messageSearch'] as Record<string, Object> : {} as Record<string, Object>;
    const backfill = given['searchBackfill'] !== undefined ? given['searchBackfill'] as Record<string, Object> : {} as Record<string, Object>;
    this.sessionPaths = sessionPaths;
    this.roomListService = new FixtureRoomListService(this.rooms);
    this.messageSearchService = new FixtureMessageSearchService(searches);
    this.backfill = new FixtureSearchBackfillService(log, backfill['alreadyRunning'] === true);
    this.searchBackfillService = this.backfill;
  }

  /** The SDK reports that the running backfills are complete. */
  finishBackfills(): void {
    for (const task of this.backfill.tasks) {
      task.finished = true;
    }
  }

  getRoomInfo(roomId: RoomId): RoomInfo | null {
    const room = this.rooms.find((candidate: RoomInfo) => candidate.id === roomId);
    return room !== undefined ? room : null;
  }
}

export class FixtureFeatureFlagService implements FeatureFlagService {
  private flags: Record<string, Object> | undefined;

  constructor(flags: Record<string, Object> | undefined) {
    this.flags = flags;
  }

  isFeatureEnabled(flag: FeatureFlags): boolean {
    return this.flags !== undefined && this.flags[flag as string] === true;
  }
}

function exists(path: string): boolean {
  try {
    return fileIo.accessSync(path);
  } catch (error) {
    return false;
  }
}

/** The session file directory, reset for every mount and seeded with the fixture's persisted files. */
export class FixtureSessionFiles {
  static readonly SEARCH_HISTORY_FILE_NAME: string = 'search_history';

  static prepare(root: string, given: Record<string, Object>): SessionPaths {
    if (exists(root)) {
      fileIo.rmdirSync(root);
    }
    fileIo.mkdirSync(root);
    const value = given['persistedSearchHistory'];
    if (value !== undefined) {
      const file = fileIo.openSync(`${root}/${FixtureSessionFiles.SEARCH_HISTORY_FILE_NAME}`,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
      fileIo.writeSync(file.fd, typeof value === 'string' ? value : JSON.stringify(value));
      fileIo.closeSync(file);
    }
    return new SessionPaths(root);
  }

  /** Re-reads the persisted search history from disk, as a fresh process would. */
  static readSearchHistory(root: string): Object | null {
    const path = `${root}/${FixtureSessionFiles.SEARCH_HISTORY_FILE_NAME}`;
    if (!exists(path)) {
      return null;
    }
    const text = fileIo.readTextSync(path);
    try {
      return JSON.parse(text) as Object;
    } catch (error) {
      return text;
    }
  }
}
