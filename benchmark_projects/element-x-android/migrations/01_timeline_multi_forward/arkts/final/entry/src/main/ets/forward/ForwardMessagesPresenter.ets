/*
 * ArkTS port of features/forward/impl/ForwardMessagesPresenter.kt, libraries/matrix/impl RoomContentForwarder.kt
 * and libraries/architecture AsyncAction (Element X Android v26.10.1).
 */
import { EventId, ForwardEventException, JoinedRoom, MessageContent, RoomId, RoomListService } from '../matrix/MatrixApi';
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
   * Forwards the events with the given [eventIds] from the [fromTimeline] to the given [toRoomIds].
   * The events are sent to each room in the order they are provided in [eventIds], it is up to the caller to sort them.
   */
  forward(fromTimeline: Timeline, eventIds: EventId[], toRoomIds: RoomId[]): void {
    const contents: MessageContent[] = [];
    for (const eventId of eventIds) {
      const content = fromTimeline.getEventContentByEventId(eventId);
      if (content === null || !content.isMessageKind()) {
        throw new ForwardEventException(toRoomIds);
      }
      contents.push(content.toMessageContentWithoutRelation());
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
        const timeline = targetRoom.timeline();
        // Send the contents sequentially, so that they are received in the same order
        for (const content of contents) {
          timeline.send(content);
        }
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
  private eventIds: EventId[];
  private timeline: Timeline;
  private forwarder: RoomContentForwarder;
  private forwardingActionState: AsyncAction<RoomId[]> = new AsyncAction<RoomId[]>(AsyncActionStatus.Uninitialized);

  constructor(eventIds: EventId[], timeline: Timeline, forwarder: RoomContentForwarder) {
    this.eventIds = eventIds;
    this.timeline = timeline;
    this.forwarder = forwarder;
  }

  get state(): ForwardMessagesState {
    return new ForwardMessagesState(this.forwardingActionState);
  }

  onRoomSelected(roomIds: RoomId[]): void {
    this.forwardEvents(this.eventIds, roomIds);
  }

  clearError(): void {
    this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Uninitialized);
  }

  private forwardEvents(eventIds: EventId[], roomIds: RoomId[]): void {
    this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Loading);
    try {
      this.forwarder.forward(this.timeline, eventIds, roomIds);
      this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Success, roomIds);
    } catch (error) {
      this.forwardingActionState = new AsyncAction<RoomId[]>(AsyncActionStatus.Failure, null, error as Error);
    }
  }
}
