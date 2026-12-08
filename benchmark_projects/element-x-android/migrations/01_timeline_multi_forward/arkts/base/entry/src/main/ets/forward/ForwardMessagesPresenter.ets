/*
 * ArkTS port of features/forward/impl/ForwardMessagesPresenter.kt, libraries/matrix/impl RoomContentForwarder.kt
 * and libraries/architecture AsyncAction (Element X Android v26.09.4).
 */
import { EventId, ForwardEventException, RoomId, RoomListService, JoinedRoom } from '../matrix/MatrixApi';
import { Timeline } from '../timeline/Timeline';

export enum AsyncActionStatus {
  Uninitialized = 'uninitialized',
  Loading = 'loading',
  Success = 'success',
  Failure = 'failure'
}

export class AsyncAction<T> {
  status: AsyncActionStatus;
  data: T | null;
  error: Error | null;

  constructor(status: AsyncActionStatus, data: T | null = null, error: Error | null = null) {
    this.status = status;
    this.data = data;
    this.error = error;
  }
}

export class RoomContentForwarder {
  private roomListService: RoomListService;

  constructor(roomListService: RoomListService) {
    this.roomListService = roomListService;
  }

  /**
   * Forwards the event with the given [eventId] from the [fromTimeline] to the given [toRoomIds].
   */
  forward(fromTimeline: Timeline, eventId: EventId, toRoomIds: RoomId[]): void {
    const content = fromTimeline.getEventContentByEventId(eventId);
    if (content === null || !content.isMessageKind()) {
      throw new ForwardEventException(toRoomIds);
    }
    const targetRooms: JoinedRoom[] = [];
    for (const roomId of Array.from(new Set<RoomId>(toRoomIds))) {
      const room = this.roomListService.roomOrNull(roomId);
      if (room !== null) {
        targetRooms.push(room);
      }
    }
    const failedForwardingTo: RoomId[] = [];
    for (const targetRoom of targetRooms) {
      try {
        targetRoom.timeline().send(content.toMessageContentWithoutRelation());
      } catch (error) {
        failedForwardingTo.push(targetRoom.roomId);
      }
    }
    if (failedForwardingTo.length > 0) {
      throw new ForwardEventException(failedForwardingTo);
    }
  }
}

export class ForwardMessagesState {
  forwardAction: AsyncAction<RoomId[]>;

  constructor(forwardAction: AsyncAction<RoomId[]>) {
    this.forwardAction = forwardAction;
  }
}

export class ForwardMessagesPresenter {
  private eventId: EventId;
  private timeline: Timeline;
  private forwarder: RoomContentForwarder;
  private forwardingActionState: AsyncAction<RoomId[]> = new AsyncAction<RoomId[]>(AsyncActionStatus.Uninitialized);

  constructor(eventId: EventId, timeline: Timeline, forwarder: RoomContentForwarder) {
    this.eventId = eventId;
    this.timeline = timeline;
    this.forwarder = forwarder;
  }

  get state(): ForwardMessagesState {
    return new ForwardMessagesState(this.forwardingActionState);
  }

  onRoomSelected(roomIds: RoomId[]): void {
    this.forwardEvent(this.eventId, roomIds);
  }

  clearError(): void {
    this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Uninitialized);
  }

  private forwardEvent(eventId: EventId, roomIds: RoomId[]): void {
    this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Loading);
    try {
      this.forwarder.forward(this.timeline, eventId, roomIds);
      this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Success, roomIds);
    } catch (error) {
      this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Failure, null, error as Error);
    }
  }
}
