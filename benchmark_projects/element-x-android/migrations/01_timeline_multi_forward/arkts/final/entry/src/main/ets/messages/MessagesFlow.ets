/*
 * ArkTS port of features/messages/impl/MessagesFlowNode.kt and features/forward/impl/ForwardMessagesNode.kt
 * (Element X Android v26.10.1): the back stack of the room screen and the forward flow it pushes.
 */
import { EventId, MatrixClient, RoomId } from '../matrix/MatrixApi';
import { FeatureFlagService } from '../featureflag/FeatureFlags';
import { AsyncActionStatus, ForwardMessagesPresenter, RoomContentForwarder } from '../forward/ForwardMessagesPresenter';
import { AsyncIndicator, AsyncIndicatorState, SnackbarDispatcher } from '../designsystem/Feedback';
import { RoomSelectMode, RoomSelectPresenter } from '../roomselect/RoomSelect';
import { TimelineSelectionOwner } from '../timeline/SelectionState';
import { Timeline } from '../timeline/Timeline';
import { TimelinePresenter } from '../timeline/TimelinePresenter';
import { MessagesNavigator, MessagesPresenter } from './MessagesPresenter';

/** ForwardMessagesNode: the maximum number of rooms content can be forwarded to at once. */
const MAX_NUMBER_OF_ROOMS: number = 5;

/** Navigation requests leaving the room screen. */
export interface MessagesFlowCallback {
  navigateToRoom(roomId: RoomId): void;
}

/** The forward screen: a room selector on top of the forward presenter. */
export class ForwardFlow {
  eventIds: EventId[];
  roomSelectPresenter: RoomSelectPresenter;
  forwardPresenter: ForwardMessagesPresenter;

  constructor(eventIds: EventId[], roomSelectPresenter: RoomSelectPresenter, forwardPresenter: ForwardMessagesPresenter) {
    this.eventIds = eventIds;
    this.roomSelectPresenter = roomSelectPresenter;
    this.forwardPresenter = forwardPresenter;
  }
}

export enum NavTargetKind {
  Messages = 'Messages',
  ForwardEvent = 'ForwardEvent'
}

export class NavTarget {
  kind: NavTargetKind;
  eventIds: EventId[];

  constructor(kind: NavTargetKind, eventIds: EventId[] = []) {
    this.kind = kind;
    this.eventIds = eventIds;
  }
}

class FlowMessagesNavigator implements MessagesNavigator {
  private flow: MessagesFlow;

  constructor(flow: MessagesFlow) {
    this.flow = flow;
  }

  forwardEvents(eventIds: EventId[]): void {
    this.flow.pushForward(eventIds);
  }
}

export class MessagesFlow {
  roomId: RoomId;
  timelinePresenter: TimelinePresenter;
  messagesPresenter: MessagesPresenter;
  forwardFlow: ForwardFlow | null = null;
  private timeline: Timeline;
  private client: MatrixClient;
  private callback: MessagesFlowCallback;
  private backstack: NavTarget[] = [new NavTarget(NavTargetKind.Messages)];
  private forwarder: RoomContentForwarder;
  private asyncIndicatorState: AsyncIndicatorState;
  /** The stashed room screen, which owns the selection the forward flow was started for. */
  private timelineSelectionOwner: TimelineSelectionOwner;

  constructor(roomId: RoomId, timeline: Timeline, client: MatrixClient, featureFlagService: FeatureFlagService,
    snackbarDispatcher: SnackbarDispatcher, asyncIndicatorState: AsyncIndicatorState, callback: MessagesFlowCallback) {
    this.roomId = roomId;
    this.timeline = timeline;
    this.client = client;
    this.callback = callback;
    this.asyncIndicatorState = asyncIndicatorState;
    this.forwarder = new RoomContentForwarder(client.roomListService);
    this.timelinePresenter = new TimelinePresenter(timeline, featureFlagService, snackbarDispatcher);
    this.timelineSelectionOwner = this.timelinePresenter;
    this.messagesPresenter = new MessagesPresenter(this.timelinePresenter, featureFlagService, new FlowMessagesNavigator(this));
  }

  get currentTarget(): NavTarget {
    return this.backstack[this.backstack.length - 1];
  }

  pushForward(eventIds: EventId[]): void {
    this.backstack.push(new NavTarget(NavTargetKind.ForwardEvent, eventIds));
    this.forwardFlow = new ForwardFlow(
      eventIds,
      new RoomSelectPresenter(RoomSelectMode.forward(this.roomId), MAX_NUMBER_OF_ROOMS, this.client),
      new ForwardMessagesPresenter(eventIds, this.timeline, this.forwarder)
    );
  }

  /** RoomSelectEntryPoint.Callback.onRoomSelected, wired by ForwardMessagesNode. */
  onRoomSelected(roomIds: RoomId[]): void {
    const flow = this.forwardFlow;
    if (flow === null) {
      return;
    }
    flow.forwardPresenter.onRoomSelected(roomIds);
    // ForwardMessagesView calls onForwardSuccess once the action succeeds.
    const action = flow.forwardPresenter.state.forwardAction;
    if (action.status === AsyncActionStatus.Success && action.data !== null) {
      this.onDone(action.data);
    }
  }

  /** RoomSelectEntryPoint.Callback.onCancel: the selection is kept, so the user can pick other rooms or messages. */
  onCancel(): void {
    this.popForward();
  }

  clearForwardError(): void {
    if (this.forwardFlow !== null) {
      this.forwardFlow.forwardPresenter.clearError();
    }
  }

  /** ForwardEntryPoint.Callback.onDone. */
  private onDone(roomIds: RoomId[]): void {
    const numberOfMessages = this.forwardFlow !== null ? this.forwardFlow.eventIds.length : 0;
    this.popForward();
    // Exit selection mode only if forwarding actually happened.
    if (roomIds.length > 0) {
      this.timelineSelectionOwner.exitTimelineSelection();
    }
    if (roomIds.length === 1) {
      this.callback.navigateToRoom(roomIds[0]);
    } else if (roomIds.length > 1) {
      this.asyncIndicatorState.enqueue(new AsyncIndicator('screen_room_messages_forwarded', numberOfMessages));
    }
  }

  private popForward(): void {
    if (this.currentTarget.kind === NavTargetKind.ForwardEvent) {
      this.backstack.pop();
    }
    this.forwardFlow = null;
  }
}
