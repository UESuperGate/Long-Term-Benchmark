/*
 * ArkTS port of features/messages/impl/{MessagesEvent,MessagesNavigator,MessagesPresenter}.kt
 * (Element X Android v26.10.1): the message action list and selection mode confirmation.
 */
import { EventId } from '../matrix/MatrixApi';
import { FeatureFlagService, FeatureFlags } from '../featureflag/FeatureFlags';
import { SelectionAction } from '../timeline/SelectionState';
import { EnterSelectionMode, TimelinePresenter } from '../timeline/TimelinePresenter';

export enum TimelineItemAction {
  Forward = 'Forward',
  Copy = 'Copy',
  Reply = 'Reply'
}

export class HandleAction {
  action: TimelineItemAction;
  eventId: EventId | null;

  constructor(action: TimelineItemAction, eventId: EventId | null) {
    this.action = action;
    this.eventId = eventId;
  }
}

export class ConfirmSelectionAction {
}

export type MessagesEvent = HandleAction | ConfirmSelectionAction;

export interface MessagesNavigator {
  forwardEvents(eventIds: EventId[]): void;
}

export class MessagesPresenter {
  private timelinePresenter: TimelinePresenter;
  private featureFlagService: FeatureFlagService;
  private navigator: MessagesNavigator;

  constructor(timelinePresenter: TimelinePresenter, featureFlagService: FeatureFlagService, navigator: MessagesNavigator) {
    this.timelinePresenter = timelinePresenter;
    this.featureFlagService = featureFlagService;
    this.navigator = navigator;
  }

  handleEvent(event: MessagesEvent): void {
    if (event instanceof HandleAction) {
      this.handleTimelineAction(event.action, event.eventId);
    } else if (event instanceof ConfirmSelectionAction) {
      const timelineState = this.timelinePresenter.state;
      const selection = timelineState.selectionState;
      if (selection.active && selection.action === SelectionAction.Forward) {
        this.navigator.forwardEvents(timelineState.selectedEventIdsInTimelineOrder());
      }
    }
  }

  private handleTimelineAction(action: TimelineItemAction, eventId: EventId | null): void {
    if (action !== TimelineItemAction.Forward || eventId === null) {
      return;
    }
    if (this.featureFlagService.isFeatureEnabled(FeatureFlags.MessageMultiSelect)) {
      this.timelinePresenter.handleEvent(new EnterSelectionMode(SelectionAction.Forward, eventId));
    } else {
      this.navigator.forwardEvents([eventId]);
    }
  }
}
