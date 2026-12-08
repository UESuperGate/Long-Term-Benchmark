/*
 * ArkTS port of the Element X Android v26.09.4 Matrix API used by notification cleanup and the home screen.
 * The Rust SDK sits behind these interfaces; the app binds them to fixture-backed leaves.
 */
export type SessionId = string;
export type RoomId = string;
export type ThreadId = string;
export type EventId = string;

export class MatrixPatterns {
  /** Whether [str] looks like a Matrix room id: `!opaque:server.name`. */
  static isRoomId(str: string | null): boolean {
    return str !== null && /^![^:|\s]+:[A-Za-z0-9.\-]+(:\d+)?$/.test(str);
  }
}

export class RoomInfo {
  id: RoomId;
  name: string;
  numUnreadNotifications: number;
  numUnreadMessages: number;
  numUnreadMentions: number;

  constructor(id: RoomId, name: string, numUnreadNotifications: number, numUnreadMessages: number, numUnreadMentions: number) {
    this.id = id;
    this.name = name;
    this.numUnreadNotifications = numUnreadNotifications;
    this.numUnreadMessages = numUnreadMessages;
    this.numUnreadMentions = numUnreadMentions;
  }
}

/** A listener registration which can be removed. */
export interface Subscription {
  cancel(): void;
}

export type HeartBeatListener = () => void;

export interface SyncService {
  /** Called every time the sync received a response from the server, even if it was empty. */
  addHeartBeatListener(listener: HeartBeatListener): Subscription;
}

export enum RoomListState {
  Idle = 'Idle',
  Running = 'Running',
  Error = 'Error'
}

export type RoomListStateListener = (state: RoomListState) => void;

export interface RoomListService {
  addStateListener(listener: RoomListStateListener): Subscription;
}

export interface MatrixClient {
  sessionId: SessionId;
  syncService: SyncService;
  roomListService: RoomListService;

  /** The room info, or null if the room is unknown to the session. */
  getRoomInfo(roomId: RoomId): RoomInfo | null;

  /** The total number of unread notifications across all rooms, or null if it cannot be read. */
  totalUnreadCount(): number | null;
}

export interface MatrixClientProvider {
  /** The client of [sessionId], restoring the session if it is not in memory yet; null if that fails. */
  getOrRestore(sessionId: SessionId): MatrixClient | null;
}

export enum MembershipChange {
  JOINED = 'JOINED',
  LEFT = 'LEFT',
  INVITATION_REJECTED = 'INVITATION_REJECTED',
  KNOCK_RETRACTED = 'KNOCK_RETRACTED',
  KICKED = 'KICKED',
  BANNED = 'BANNED'
}

export class RoomMembershipUpdate {
  roomId: RoomId;
  isSpace: boolean;
  isUserInRoom: boolean;
  change: MembershipChange;

  constructor(roomId: RoomId, isSpace: boolean, isUserInRoom: boolean, change: MembershipChange) {
    this.roomId = roomId;
    this.isSpace = isSpace;
    this.isUserInRoom = isUserInRoom;
    this.change = change;
  }

  equals(other: RoomMembershipUpdate | null): boolean {
    return other !== null && this.roomId === other.roomId && this.isSpace === other.isSpace &&
      this.isUserInRoom === other.isUserInRoom && this.change === other.change;
  }
}

export type RoomMembershipListener = (update: RoomMembershipUpdate) => void;

export interface RoomMembershipObserver {
  addListener(listener: RoomMembershipListener): Subscription;
}
