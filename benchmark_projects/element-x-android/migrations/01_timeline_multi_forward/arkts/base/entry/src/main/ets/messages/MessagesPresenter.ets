/*
 * ArkTS port of features/messages/impl/{MessagesEvent,MessagesNavigator,MessagesPresenter}.kt
 * (Element X Android v26.09.4): the message action list handling relevant to forwarding.
 */
import { EventId } from '../matrix/MatrixApi';
import { FeatureFlagService } from '../featureflag/FeatureFlags';
import { TimelinePresenter } from '../timeline/TimelinePresenter';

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

export type MessagesEvent = HandleAction;

export interface MessagesNavigator {
  forwardEvent(eventId: EventId): void;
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
    }
  }

  private handleTimelineAction(action: TimelineItemAction, eventId: EventId | null): void {
    if (action === TimelineItemAction.Forward) {
      this.handleForwardAction(eventId);
    }
  }

  private handleForwardAction(eventId: EventId | null): void {
    if (eventId === null) {
      return;
    }
    this.navigator.forwardEvent(eventId);
  }
}
