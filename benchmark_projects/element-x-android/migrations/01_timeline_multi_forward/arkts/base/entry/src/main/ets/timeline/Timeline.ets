/*
 * ArkTS port of the timeline item model and active timeline of features/messages/impl (Element X Android v26.09.4).
 */
import { EventContent, EventContentKind, EventId } from '../matrix/MatrixApi';

export class TimelineEventItem {
  eventId: EventId | null;
  /** False for a local echo which has not been sent yet. */
  isRemote: boolean;
  content: EventContent;

  constructor(eventId: EventId | null, isRemote: boolean, content: EventContent) {
    this.eventId = eventId;
    this.isRemote = isRemote;
    this.content = content;
  }
}

/** Consecutive state or deleted events folded into a single row. */
export class TimelineGroupedEvents {
  id: string;
  events: TimelineEventItem[];

  constructor(id: string, events: TimelineEventItem[]) {
    this.id = id;
    this.events = events;
  }
}

/** Day separators, read markers, ... */
export class TimelineVirtualItem {
  id: string;

  constructor(id: string) {
    this.id = id;
  }
}

export type TimelineItem = TimelineEventItem | TimelineGroupedEvents | TimelineVirtualItem;

/** Mirrors TimelineItemEventContent.canBeForwarded(). */
export function canBeForwarded(content: EventContent): boolean {
  switch (content.kind) {
    case EventContentKind.TEXT:
    case EventContentKind.IMAGE:
    case EventContentKind.FILE:
      return true;
    case EventContentKind.LOCATION:
      // Live location shares can't be forwarded, the SDK rejects them.
      return !content.isLive;
    default:
      return false;
  }
}

export type TimelineListener = (items: TimelineItem[]) => void;

/**
 * The live timeline of the current room. Items are ordered from the most recent one to the oldest one,
 * as the timeline renders them.
 */
export class Timeline {
  private currentItems: TimelineItem[];
  private listeners: TimelineListener[] = [];

  constructor(items: TimelineItem[]) {
    this.currentItems = items;
  }

  get items(): TimelineItem[] {
    return this.currentItems;
  }

  addListener(listener: TimelineListener): void {
    this.listeners.push(listener);
  }

  /** Called by the SDK when the timeline changes, for instance when a message is redacted. */
  update(newItems: TimelineItem[]): void {
    this.currentItems = newItems;
    for (const listener of this.listeners.slice()) {
      listener(newItems);
    }
  }

  getEventContentByEventId(eventId: EventId): EventContent | null {
    for (const item of this.currentItems) {
      if (item instanceof TimelineEventItem) {
        if (item.eventId === eventId) {
          return item.content;
        }
      } else if (item instanceof TimelineGroupedEvents) {
        for (const event of item.events) {
          if (event.eventId === eventId) {
            return event.content;
          }
        }
      }
    }
    return null;
  }
}
