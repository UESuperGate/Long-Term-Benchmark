/*
 * ArkTS port of features/messages/impl/.../timeline/{TimelineEvent,TimelineState,TimelinePresenter}.kt
 * (Element X Android v26.10.1).
 */
import { SnackbarDispatcher, SnackbarMessage } from '../designsystem/Feedback';
import { FeatureFlagService, FeatureFlags } from '../featureflag/FeatureFlags';
import { EventId } from '../matrix/MatrixApi';
import { MAX_SELECTION_COUNT, SelectionAction, SelectionState, TimelineSelectionOwner } from './SelectionState';
import { Timeline, TimelineEventItem, TimelineItem } from './Timeline';

export class JumpToLive {
}

export class EnterSelectionMode {
  action: SelectionAction;
  eventId: EventId;

  constructor(action: SelectionAction, eventId: EventId) {
    this.action = action;
    this.eventId = eventId;
  }
}

export class ToggleSelection {
  eventId: EventId;

  constructor(eventId: EventId) {
    this.eventId = eventId;
  }
}

export class ExitSelectionMode {
}

export type TimelineEvent = JumpToLive | EnterSelectionMode | ToggleSelection | ExitSelectionMode;

export class TimelineState {
  timelineItems: TimelineItem[];
  isLive: boolean;
  selectionState: SelectionState;

  constructor(timelineItems: TimelineItem[], isLive: boolean, selectionState: SelectionState) {
    this.timelineItems = timelineItems;
    this.isLive = isLive;
    this.selectionState = selectionState;
  }

  get isSelectionModeActive(): boolean {
    return this.selectionState.active;
  }

  get selectedCount(): number {
    return this.selectionState.active ? this.selectionState.selectedEventIds.length : 0;
  }

  /**
   * The selected event ids, sorted from the oldest to the most recent one, as they appear in the timeline.
   * The selection itself is kept in the order the events were tapped, which is not necessarily the order they must be acted on.
   */
  selectedEventIdsInTimelineOrder(): EventId[] {
    if (!this.selectionState.active) {
      return [];
    }
    const selected = this.selectionState.selectedEventIds;
    const result: EventId[] = [];
    for (const item of this.timelineItems) {
      if (item instanceof TimelineEventItem && item.eventId !== null && selected.includes(item.eventId)) {
        result.push(item.eventId);
      }
    }
    // Most recent item is first in the timeline, so reverse the result.
    return result.reverse();
  }
}

export class TimelinePresenter implements TimelineSelectionOwner {
  /**
   * Selection is held by the presenter instance, so that it survives this timeline being stashed
   * while another screen (i.e. the forward screen) is on top of it.
   */
  private selectionState: SelectionState = SelectionState.disabled();
  private isMultiSelectEnabled: boolean = false;
  private timelineItems: TimelineItem[];
  private isLive: boolean = true;
  private snackbarDispatcher: SnackbarDispatcher;

  constructor(timeline: Timeline, featureFlagService: FeatureFlagService, snackbarDispatcher: SnackbarDispatcher) {
    this.snackbarDispatcher = snackbarDispatcher;
    this.timelineItems = timeline.items;
    featureFlagService.observe(FeatureFlags.MessageMultiSelect, (isEnabled: boolean) => {
      this.isMultiSelectEnabled = isEnabled;
      // When the feature flag is turned off, clear any active selection.
      if (!isEnabled) {
        this.exitSelectionMode();
      }
    });
    timeline.addListener((items: TimelineItem[]) => {
      this.timelineItems = items;
      // Drop the selected events which the action cannot be applied to anymore, for instance because the message has been deleted.
      const eventIdsToDeselect = this.selectionState.eventIdsToDeselect(items);
      if (eventIdsToDeselect.length > 0) {
        this.selectionState = this.selectionState.deselect(eventIdsToDeselect);
      }
    });
  }

  get state(): TimelineState {
    return new TimelineState(this.timelineItems, this.isLive, this.selectionState);
  }

  /** Exit the selection mode. Can be called from outside the screen, see [TimelineSelectionOwner]. */
  exitSelectionMode(): void {
    this.selectionState = SelectionState.disabled();
  }

  exitTimelineSelection(): void {
    this.exitSelectionMode();
  }

  handleEvent(event: TimelineEvent): void {
    if (event instanceof JumpToLive) {
      this.isLive = true;
    } else if (event instanceof EnterSelectionMode) {
      if (!this.isMultiSelectEnabled) {
        return;
      }
      this.selectionState = SelectionState.activeFor(event.action, [event.eventId]);
    } else if (event instanceof ToggleSelection) {
      const current = this.selectionState;
      if (!current.active) {
        return;
      }
      const selected = current.selectedEventIds;
      if (selected.includes(event.eventId)) {
        // Deselecting the last event does not exit selection mode: it is only left explicitly, as on iOS.
        this.selectionState = current.deselect([event.eventId]);
      } else if (selected.length >= MAX_SELECTION_COUNT) {
        this.snackbarDispatcher.post(new SnackbarMessage('screen_room_maximum_messages_selected'));
      } else {
        this.selectionState = SelectionState.activeFor(current.action, selected.concat([event.eventId]));
      }
    } else if (event instanceof ExitSelectionMode) {
      this.exitSelectionMode();
    }
  }
}
