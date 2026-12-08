/*
 * Page owner of the room screen: the production entry point that wires the timeline, the forward
 * flow and the room selector to the session leaves, renders their state for pages/Index, and is the
 * public observation surface described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { EventContent, EventContentKind, ForwardEventException, RoomId } from '../matrix/MatrixApi';
import { AsyncIndicator, AsyncIndicatorState, SnackbarDispatcher, SnackbarMessage } from '../designsystem/Feedback';
import { AsyncAction, AsyncActionStatus } from '../forward/ForwardMessagesPresenter';
import { ConfirmSelectionAction, HandleAction, TimelineItemAction } from '../messages/MessagesPresenter';
import { SelectionState } from '../timeline/SelectionState';
import { ExitSelectionMode, ToggleSelection } from '../timeline/TimelinePresenter';
import { MessagesFlow, MessagesFlowCallback, NavTargetKind } from '../messages/MessagesFlow';
import { RoomSelectPresenter, SearchBarResultType, SelectRoomInfo, ToggleSelectedRoom, UpdateQuery } from '../roomselect/RoomSelect';
import { canBeForwarded, Timeline, TimelineEventItem, TimelineGroupedEvents, TimelineItem } from '../timeline/Timeline';
import { EffectLog, FixtureFeatureFlagService, FixtureMatrixClient, FixtureTimeline } from './sdk/FixtureSdk';

class LoggingSnackbarDispatcher implements SnackbarDispatcher {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  post(message: SnackbarMessage): void {
    const row: Record<string, Object> = { 'name': 'snackbar', 'message': message.messageKey };
    this.log.emit(row);
  }
}

class LoggingAsyncIndicatorState implements AsyncIndicatorState {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  enqueue(indicator: AsyncIndicator): void {
    const row: Record<string, Object> = { 'name': 'asyncIndicator', 'text': indicator.textKey };
    if (indicator.quantity !== null) {
      row['quantity'] = indicator.quantity;
    }
    this.log.emit(row);
  }
}

class LoggingFlowCallback implements MessagesFlowCallback {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  navigateToRoom(roomId: RoomId): void {
    const row: Record<string, Object> = { 'name': 'navigateToRoom', 'roomId': roomId };
    this.log.emit(row);
  }
}

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function ids(rooms: SelectRoomInfo[]): string[] {
  return rooms.map((room: SelectRoomInfo) => room.roomId);
}

export class ForwardFeatureOwner {
  /** Session-wide UI feedback hosts, rendered by pages/Index. */
  snackbarDispatcher: SnackbarDispatcher;
  asyncIndicatorState: AsyncIndicatorState;
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private timeline: Timeline = new Timeline([]);
  private flags: FixtureFeatureFlagService = new FixtureFeatureFlagService(undefined);
  private flow: MessagesFlow | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
    this.snackbarDispatcher = new LoggingSnackbarDispatcher(this.log);
    this.asyncIndicatorState = new LoggingAsyncIndicatorState(this.log);
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('ForwardFeatureOwner.mount');
    const timeline = given['timeline'];
    this.timeline = new Timeline(FixtureTimeline.parse(Array.isArray(timeline) ? timeline as Record<string, Object>[] : []));
    const flags = given['featureFlags'];
    this.flags = new FixtureFeatureFlagService(flags !== undefined ? flags as Record<string, Object> : undefined);
    this.flow = new MessagesFlow(
      text(given, 'currentRoomId'),
      this.timeline,
      new FixtureMatrixClient(given, this.log),
      this.flags,
      this.snackbarDispatcher,
      this.asyncIndicatorState,
      new LoggingFlowCallback(this.log)
    );
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`ForwardFeatureOwner.${name}`);
    const flow = this.requireFlow();
    switch (name) {
      case 'messageActionForward':
        flow.messagesPresenter.handleEvent(new HandleAction(TimelineItemAction.Forward, text(event, 'eventId')));
        break;
      case 'toggleSelection':
        flow.timelinePresenter.handleEvent(new ToggleSelection(text(event, 'eventId')));
        break;
      case 'exitSelectionMode':
        flow.timelinePresenter.handleEvent(new ExitSelectionMode());
        break;
      case 'confirmSelectionAction':
        flow.messagesPresenter.handleEvent(new ConfirmSelectionAction());
        break;
      case 'timelineUpdated':
        this.timeline.update(FixtureTimeline.parse(event['timeline'] as Record<string, Object>[]));
        break;
      case 'featureFlagChanged':
        this.flags.set(text(event, 'flag'), event['enabled'] === true);
        break;
      case 'roomSelectToggleRoom':
        this.roomSelect().handleEvent(new ToggleSelectedRoom(text(event, 'roomId')));
        break;
      case 'roomSelectSearch':
        this.roomSelect().handleEvent(new UpdateQuery(text(event, 'query')));
        break;
      case 'roomSelectConfirm':
        flow.onRoomSelected(ids(this.roomSelect().state.selectedRooms));
        break;
      case 'roomSelectCancel':
        flow.onCancel();
        break;
      case 'clearForwardError':
        flow.clearForwardError();
        break;
      default:
        throw new Error(`Unsupported room screen event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const flow = this.requireFlow();
    const timelineState = flow.timelinePresenter.state;
    const timeline: Record<string, Object> = {
      'itemCount': timelineState.timelineItems.length,
      'items': this.timelineItemsJson(timelineState.timelineItems),
      'selection': this.selectionJson(timelineState.selectionState),
      'selectedCount': timelineState.selectedCount
    };
    const result: Record<string, Object | null> = {
      'screen': flow.currentTarget.kind === NavTargetKind.ForwardEvent ? 'forward' : 'messages',
      'currentRoomId': flow.roomId,
      'timeline': timeline,
      'forward': null
    };
    const forward = flow.forwardFlow;
    if (forward !== null) {
      const select = forward.roomSelectPresenter.state;
      const roomNames: Record<string, Object> = {};
      for (const r of select.suggestions) {
        roomNames[r.roomId] = r.name;
      }
      for (const r of select.selectedRooms) {
        roomNames[r.roomId] = r.name;
      }
      const resultState: Record<string, Object> = { 'type': select.resultState.type as string };
      if (select.resultState.type === SearchBarResultType.Results) {
        resultState['roomIds'] = ids(select.resultState.results);
        for (const r of select.resultState.results) {
          roomNames[r.roomId] = r.name;
        }
      }
      const roomSelect: Record<string, Object> = {
        'maxNumberOfRooms': select.maxNumberOfRooms,
        'canSelectMoreRooms': select.canSelectMoreRooms,
        'selectedRoomIds': ids(select.selectedRooms),
        'suggestionRoomIds': ids(select.suggestions),
        'roomNames': roomNames,
        'query': select.searchQuery,
        'result': resultState
      };
      const forwardJson: Record<string, Object> = {
        'eventIds': forward.eventIds.slice(),
        'roomSelect': roomSelect,
        'action': this.actionJson(forward.forwardPresenter.state.forwardAction)
      };
      result['forward'] = forwardJson;
    }
    return result;
  }

  private timelineItemsJson(items: TimelineItem[]): Record<string, Object | null>[] {
    const rows: Record<string, Object | null>[] = [];
    for (const item of items) {
      if (item instanceof TimelineEventItem) {
        const row: Record<string, Object | null> = {
          'identifier': item.eventId ?? `local-${item.content.kind}`,
          'kind': 'event',
          'eventId': item.eventId,
          'canBeForwarded': canBeForwarded(item.content),
          'label': this.eventLabel(item.content)
        };
        rows.push(row);
      } else if (item instanceof TimelineGroupedEvents) {
        const row: Record<string, Object | null> = {
          'identifier': item.id,
          'kind': 'group',
          'eventId': null,
          'canBeForwarded': false,
          'label': `Group (${item.events.length} events)`
        };
        rows.push(row);
      } else {
        const row: Record<string, Object | null> = {
          'identifier': item.id,
          'kind': 'virtual',
          'eventId': null,
          'canBeForwarded': false,
          'label': item.id
        };
        rows.push(row);
      }
    }
    return rows;
  }

  private eventLabel(content: EventContent): string {
    switch (content.kind) {
      case EventContentKind.TEXT:
        return content.value;
      case EventContentKind.IMAGE:
        return `[image] ${content.value}`;
      case EventContentKind.FILE:
        return `[file] ${content.value}`;
      case EventContentKind.LOCATION:
        return `[location] ${content.value}`;
      case EventContentKind.POLL:
        return `[poll] ${content.value}`;
      case EventContentKind.REDACTED:
        return '[deleted]';
      case EventContentKind.STATE:
        return content.value;
    }
  }

  effects(): Record<string, Object>[] {
    return JSON.parse(JSON.stringify(this.log.rows)) as Record<string, Object>[];
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }

  private selectionJson(selection: SelectionState): Record<string, Object> {
    if (!selection.active) {
      const disabled: Record<string, Object> = { 'mode': 'disabled' };
      return disabled;
    }
    const active: Record<string, Object> = {
      'mode': 'active',
      'action': selection.action as string,
      'selectedEventIds': selection.selectedEventIds.slice()
    };
    return active;
  }

  private actionJson(action: AsyncAction<RoomId[]>): Record<string, Object> {
    const json: Record<string, Object> = { 'status': action.status as string };
    if (action.status === AsyncActionStatus.Success && action.data !== null) {
      json['roomIds'] = action.data;
    } else if (action.status === AsyncActionStatus.Failure) {
      json['failedRoomIds'] = action.error instanceof ForwardEventException ? action.error.roomIds : [];
    }
    return json;
  }

  private requireFlow(): MessagesFlow {
    if (this.flow === null) {
      throw new Error('the room screen is not mounted');
    }
    return this.flow;
  }

  private roomSelect(): RoomSelectPresenter {
    const forward = this.requireFlow().forwardFlow;
    if (forward === null) {
      throw new Error('the forward screen is not displayed');
    }
    return forward.roomSelectPresenter;
  }
}
