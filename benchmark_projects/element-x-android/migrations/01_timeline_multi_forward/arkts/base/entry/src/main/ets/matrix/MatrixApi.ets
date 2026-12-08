/*
 * ArkTS port of the Element X Android v26.09.4 Matrix API types used by timeline forwarding.
 * The Rust SDK sits behind these interfaces; the app binds them to fixture-backed leaves.
 */
export type EventId = string;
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

export enum EventContentKind {
  TEXT = 'text',
  IMAGE = 'image',
  FILE = 'file',
  LOCATION = 'location',
  POLL = 'poll',
  REDACTED = 'redacted',
  STATE = 'state'
}

/** Content of a message-like event, as the SDK exposes it. */
export class EventContent {
  kind: EventContentKind;
  /** Body for text, filename for media, geo uri for locations, question for polls, text for state events. */
  value: string;
  isLive: boolean;

  constructor(kind: EventContentKind, value: string, isLive: boolean = false) {
    this.kind = kind;
    this.value = value;
    this.isLive = isLive;
  }

  /** A message-like event whose kind is a plain message (text or media), i.e. what can be re-sent elsewhere. */
  isMessageKind(): boolean {
    return this.kind === EventContentKind.TEXT || this.kind === EventContentKind.IMAGE ||
      this.kind === EventContentKind.FILE || this.kind === EventContentKind.LOCATION;
  }

  toMessageContentWithoutRelation(): MessageContent {
    switch (this.kind) {
      case EventContentKind.TEXT:
        return new MessageContent(this.value);
      case EventContentKind.IMAGE:
        return new MessageContent(`image:${this.value}`);
      case EventContentKind.FILE:
        return new MessageContent(`file:${this.value}`);
      case EventContentKind.LOCATION:
        return new MessageContent(`location:${this.value}`);
      default:
        throw new Error(`${this.kind} is not a message`);
    }
  }
}

/** Content sent to a room, without any relation to the original event. */
export class MessageContent {
  body: string;

  constructor(body: string) {
    this.body = body;
  }
}

export class ForwardEventException extends Error {
  roomIds: RoomId[];

  constructor(roomIds: RoomId[]) {
    super(`Failed to deliver event to ${JSON.stringify(roomIds)} rooms`);
    this.name = 'ForwardEventException';
    this.roomIds = roomIds;
  }
}

/** Timeline of a joined room, which messages can be sent through. */
export interface RoomTimeline {
  /** Sends [content]. Throws when the homeserver rejects it or it times out. */
  send(content: MessageContent): void;
}

export interface JoinedRoom {
  roomId: RoomId;
  timeline(): RoomTimeline;
}

export interface RoomListService {
  /** Every room known to the session, in room list order. */
  roomSummaries(): RoomInfo[];

  roomOrNull(roomId: RoomId): JoinedRoom | null;
}

export interface MatrixClient {
  roomListService: RoomListService;

  /** The ids of the most recently visited rooms, most recent first. */
  recentlyVisitedRoomIds(): RoomId[];
}
