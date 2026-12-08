/*
 * ArkTS port of the Element X Android v26.09.2 Matrix API used by the global search screen.
 * The Rust SDK sits behind these interfaces; the app binds them to fixture-backed leaves.
 */
export type RoomId = string;
export type EventId = string;

export enum CurrentUserMembership {
  JOINED = 'JOINED',
  INVITED = 'INVITED',
  LEFT = 'LEFT'
}

export class RoomInfo {
  id: RoomId;
  name: string;
  currentUserMembership: CurrentUserMembership;

  constructor(id: RoomId, name: string, currentUserMembership: CurrentUserMembership) {
    this.id = id;
    this.name = name;
    this.currentUserMembership = currentUserMembership;
  }
}

export enum RoomListFilterKind {
  None = 'None',
  Joined = 'Joined',
  NormalizedMatchRoomName = 'NormalizedMatchRoomName',
  All = 'All'
}

/** Filters understood by the SDK room list. */
export class RoomListFilter {
  kind: RoomListFilterKind;
  pattern: string;
  filters: RoomListFilter[];

  private constructor(kind: RoomListFilterKind, pattern: string = '', filters: RoomListFilter[] = []) {
    this.kind = kind;
    this.pattern = pattern;
    this.filters = filters;
  }

  static none(): RoomListFilter {
    return new RoomListFilter(RoomListFilterKind.None);
  }

  static joined(): RoomListFilter {
    return new RoomListFilter(RoomListFilterKind.Joined);
  }

  static normalizedMatchRoomName(pattern: string): RoomListFilter {
    return new RoomListFilter(RoomListFilterKind.NormalizedMatchRoomName, pattern);
  }

  static all(filters: RoomListFilter[]): RoomListFilter {
    return new RoomListFilter(RoomListFilterKind.All, '', filters);
  }
}

export interface RoomList {
  /** The rooms matching the current filter, in room list order. */
  summaries(): RoomInfo[];

  updateFilter(filter: RoomListFilter): void;
}

export interface RoomListService {
  createRoomList(): RoomList;
}

export class MessageSearchResult {
  roomId: RoomId;
  eventId: EventId;
  senderId: string;
  body: string;

  constructor(roomId: RoomId, eventId: EventId, senderId: string, body: string) {
    this.roomId = roomId;
    this.eventId = eventId;
    this.senderId = senderId;
    this.body = body;
  }
}

export class MessageSearchPaginationState {
  isLoading: boolean;
  endReached: boolean;

  constructor(isLoading: boolean, endReached: boolean) {
    this.isLoading = isLoading;
    this.endReached = endReached;
  }
}

export interface MessageSearch {
  results(): MessageSearchResult[];

  paginationState(): MessageSearchPaginationState;

  /** Returns false when the query could not be applied. */
  setQuery(query: string): boolean;
}

export interface MessageSearchService {
  createMessageSearch(): MessageSearch;
}

/** A long running SDK task, which can be polled and cancelled. */
export interface SdkPendingTask {
  isRunning(): boolean;

  close(): void;
}

export enum SearchBackfillStrategy {
  FOREGROUND = 'FOREGROUND',
  BACKGROUND = 'BACKGROUND'
}

/** Backfills the local search index from the server, so that message search can return older results. */
export interface SearchBackfillService {
  /** Starts a backfill, or returns null if one cannot be started (for instance because one is already running). */
  startSearchBackfill(strategy: SearchBackfillStrategy): SdkPendingTask | null;
}

export class SessionPaths {
  fileDirectory: string;

  constructor(fileDirectory: string) {
    this.fileDirectory = fileDirectory;
  }
}

export interface MatrixClient {
  roomListService: RoomListService;
  messageSearchService: MessageSearchService;
  searchBackfillService: SearchBackfillService;
  sessionPaths: SessionPaths;

  /** The room info, or null if the room is unknown to the session. */
  getRoomInfo(roomId: RoomId): RoomInfo | null;
}
