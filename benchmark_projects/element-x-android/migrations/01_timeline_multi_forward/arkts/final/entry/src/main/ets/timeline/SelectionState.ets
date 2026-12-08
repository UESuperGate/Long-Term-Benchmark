/*
 * ArkTS port of features/messages/impl/.../timeline/SelectionState.kt and TimelineSelectionOwner.kt (Element X Android v26.10.1).
 */
import { EventId } from '../matrix/MatrixApi';
import { canBeForwarded, TimelineEventItem, TimelineGroupedEvents, TimelineItem } from './Timeline';

/** Maximum number of messages that can be selected at once. */
export const MAX_SELECTION_COUNT: number = 10;

/** An action which can be performed on several timeline events at once, and which selection mode can be entered for. */
export enum SelectionAction {
  Forward = 'Forward'
}

/** Whether [event] can be part of a selection made for this action. Each action mirrors the single event action. */
export function canApplyTo(action: SelectionAction, event: TimelineEventItem): boolean {
  switch (action) {
    case SelectionAction.Forward:
      return event.isRemote && canBeForwarded(event.content);
    default:
      return false;
  }
}

/**
 * Selection mode is either disabled, or active for [action] with the given selection, kept in the order the events were
 * selected. [selectedEventIds] can be empty: selection mode is never exited automatically, only when the user leaves it.
 */
export class SelectionState {
  active: boolean;
  action: SelectionAction;
  selectedEventIds: EventId[];

  private constructor(active: boolean, action: SelectionAction, selectedEventIds: EventId[]) {
    this.active = active;
    this.action = action;
    this.selectedEventIds = selectedEventIds;
  }

  static disabled(): SelectionState {
    return new SelectionState(false, SelectionAction.Forward, []);
  }

  static activeFor(action: SelectionAction, selectedEventIds: EventId[]): SelectionState {
    return new SelectionState(true, action, selectedEventIds);
  }

  /** This selection without [eventIds]. Selection mode stays active even when nothing remains selected. */
  deselect(eventIds: EventId[]): SelectionState {
    if (!this.active) {
      return this;
    }
    return SelectionState.activeFor(this.action, this.selectedEventIds.filter((id: EventId) => !eventIds.includes(id)));
  }

  /**
   * The ids of the selected events which the action cannot be applied to anymore, for instance because the message has
   * been deleted. They are meant to be given to [deselect].
   */
  eventIdsToDeselect(timelineItems: TimelineItem[]): EventId[] {
    if (!this.active || this.selectedEventIds.length === 0) {
      return [];
    }
    const result: EventId[] = [];
    const process = (event: TimelineEventItem): void => {
      const eventId = event.eventId;
      if (eventId !== null && this.selectedEventIds.includes(eventId) && !canApplyTo(this.action, event) &&
        !result.includes(eventId)) {
        result.push(eventId);
      }
    };
    for (const item of timelineItems) {
      if (item instanceof TimelineEventItem) {
        process(item);
      } else if (item instanceof TimelineGroupedEvents) {
        // A deleted message can be folded into a group of deleted messages, so look inside the groups too.
        item.events.forEach(process);
      }
    }
    return result;
  }
}

/**
 * Implemented by the screens rendering a timeline which supports selection mode, so that their parent
 * can exit the selection mode once a flow started on their behalf, i.e. forwarding, is done.
 */
export interface TimelineSelectionOwner {
  exitTimelineSelection(): void;
}
