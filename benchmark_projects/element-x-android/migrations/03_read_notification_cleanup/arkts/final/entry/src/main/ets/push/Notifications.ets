/*
 * ArkTS port of libraries/push/{api,impl} notification bookkeeping (Element X Android v26.10.0):
 * NotificationIdProvider, NotificationCreator tags, ActiveNotificationsProvider, NotificationCleaner and the
 * clearing part of DefaultNotificationDrawerManager. Rendering of new notifications is out of scope.
 */
import { EventId, MatrixClientProvider, MatrixPatterns, RoomId, SessionId, ThreadId } from '../matrix/MatrixApi';

/** A notification displayed in the status bar, as reported by the system. */
export class StatusBarNotification {
  tag: string | null;
  id: number;
  group: string;

  constructor(tag: string | null, id: number, group: string) {
    this.tag = tag;
    this.id = id;
    this.group = group;
  }
}

/** The system notification manager. */
export interface NotificationManager {
  activeNotifications(): StatusBarNotification[];
}

export interface NotificationDisplayer {
  cancelNotification(tag: string | null, id: number): void;
}

/** Java's String.hashCode, so that ids match the Android client for the same session. */
export function javaStringHashCode(value: string): number {
  let hash = 0;
  for (let i = 0; i < value.length; i++) {
    hash = (Math.imul(31, hash) + value.charCodeAt(i)) | 0;
  }
  return hash;
}

const FALLBACK_NOTIFICATION_ID: number = -1;
const SUMMARY_NOTIFICATION_ID: number = 0;
const ROOM_MESSAGES_NOTIFICATION_ID: number = 1;
const ROOM_EVENT_NOTIFICATION_ID: number = 2;
const ROOM_INVITATION_NOTIFICATION_ID: number = 3;

export class NotificationIdProvider {
  static getSummaryNotificationId(sessionId: SessionId): number {
    return NotificationIdProvider.getOffset(sessionId) + SUMMARY_NOTIFICATION_ID;
  }

  static getRoomMessagesNotificationId(sessionId: SessionId): number {
    return NotificationIdProvider.getOffset(sessionId) + ROOM_MESSAGES_NOTIFICATION_ID;
  }

  static getRoomEventNotificationId(sessionId: SessionId): number {
    return NotificationIdProvider.getOffset(sessionId) + ROOM_EVENT_NOTIFICATION_ID;
  }

  static getRoomInvitationNotificationId(sessionId: SessionId): number {
    return NotificationIdProvider.getOffset(sessionId) + ROOM_INVITATION_NOTIFICATION_ID;
  }

  static getFallbackNotificationId(sessionId: SessionId): number {
    return NotificationIdProvider.getOffset(sessionId) + FALLBACK_NOTIFICATION_ID;
  }

  private static getOffset(sessionId: SessionId): number {
    // Compute a int from a string with a low risk of collision.
    return Math.abs(javaStringHashCode(sessionId) % 100000) * 10;
  }
}

export class NotificationCreator {
  static readonly FALLBACK_NOTIFICATION_TAG: string = 'FALLBACK';

  private static readonly SEPARATOR: string = '|';

  static messageTag(roomId: RoomId, threadId: ThreadId | null): string {
    return threadId !== null ? `${roomId}${NotificationCreator.SEPARATOR}${threadId}` : roomId;
  }

  /**
   * Extracts the [RoomId] from a message notification [tag] created by [messageTag].
   * Returns null if the tag does not start with a valid room id.
   */
  static getMessageNotificationRoomId(tag: string): RoomId | null {
    const index = tag.indexOf(NotificationCreator.SEPARATOR);
    const candidate = index >= 0 ? tag.substring(0, index) : tag;
    return MatrixPatterns.isRoomId(candidate) ? candidate : null;
  }
}

export interface ActiveNotificationsProvider {
  getNotificationsForSession(sessionId: SessionId): StatusBarNotification[];

  getMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId): StatusBarNotification[];

  getSummaryNotification(sessionId: SessionId): StatusBarNotification | null;

  count(sessionId: SessionId): number;
}

export class DefaultActiveNotificationsProvider implements ActiveNotificationsProvider {
  private notificationManager: NotificationManager;

  constructor(notificationManager: NotificationManager) {
    this.notificationManager = notificationManager;
  }

  getNotificationsForSession(sessionId: SessionId): StatusBarNotification[] {
    let active: StatusBarNotification[] = [];
    try {
      active = this.notificationManager.activeNotifications();
    } catch (error) {
      active = [];
    }
    return active.filter((notification: StatusBarNotification) => notification.group === sessionId);
  }

  getMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId): StatusBarNotification[] {
    const notificationId = NotificationIdProvider.getRoomInvitationNotificationId(sessionId);
    return this.getNotificationsForSession(sessionId)
      .filter((notification: StatusBarNotification) => notification.id === notificationId && notification.tag === roomId);
  }

  getSummaryNotification(sessionId: SessionId): StatusBarNotification | null {
    const summaryId = NotificationIdProvider.getSummaryNotificationId(sessionId);
    const found = this.getNotificationsForSession(sessionId)
      .find((notification: StatusBarNotification) => notification.id === summaryId);
    return found !== undefined ? found : null;
  }

  count(sessionId: SessionId): number {
    return this.getNotificationsForSession(sessionId).length;
  }
}

export interface NotificationCleaner {
  clearAllMessagesEvents(sessionId: SessionId): void;

  clearMessagesForRoom(sessionId: SessionId, roomId: RoomId): void;

  clearMessagesForThread(sessionId: SessionId, roomId: RoomId, threadId: ThreadId): void;

  clearEvent(sessionId: SessionId, eventId: EventId): void;

  clearMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId): void;

  /** Dismisses the notifications of every read room of [sessionId]. */
  clearReadRoomsNotifications(sessionId: SessionId): void;
}

export enum NavigationStateKind {
  Root = 'Root',
  Session = 'Session',
  Room = 'Room',
  Thread = 'Thread'
}

/** Where the user currently is in the app. */
export class NavigationState {
  kind: NavigationStateKind;
  sessionId: SessionId;
  roomId: RoomId;
  threadId: ThreadId;

  constructor(kind: NavigationStateKind, sessionId: SessionId = '', roomId: RoomId = '', threadId: ThreadId = '') {
    this.kind = kind;
    this.sessionId = sessionId;
    this.roomId = roomId;
    this.threadId = threadId;
  }
}

export class DefaultNotificationDrawerManager implements NotificationCleaner {
  private notificationDisplayer: NotificationDisplayer;
  private matrixClientProvider: MatrixClientProvider;
  private activeNotificationsProvider: ActiveNotificationsProvider;

  constructor(notificationDisplayer: NotificationDisplayer, matrixClientProvider: MatrixClientProvider,
    activeNotificationsProvider: ActiveNotificationsProvider) {
    this.notificationDisplayer = notificationDisplayer;
    this.matrixClientProvider = matrixClientProvider;
    this.activeNotificationsProvider = activeNotificationsProvider;
  }

  onAppNavigationStateChange(navigationState: NavigationState): void {
    switch (navigationState.kind) {
      case NavigationStateKind.Session:
        this.clearFallbackForSession(navigationState.sessionId);
        break;
      case NavigationStateKind.Room:
        // Cleanup notification for current room
        this.clearMessagesForRoom(navigationState.sessionId, navigationState.roomId);
        break;
      case NavigationStateKind.Thread:
        this.clearMessagesForThread(navigationState.sessionId, navigationState.roomId, navigationState.threadId);
        break;
      default:
        break;
    }
  }

  clearAllMessagesEvents(sessionId: SessionId): void {
    this.notificationDisplayer.cancelNotification(null, NotificationIdProvider.getRoomMessagesNotificationId(sessionId));
    this.clearSummaryNotificationIfNeeded(sessionId);
  }

  /** Clear all notifications related to the session. */
  clearAllEvents(sessionId: SessionId): void {
    for (const notification of this.activeNotificationsProvider.getNotificationsForSession(sessionId)) {
      this.notificationDisplayer.cancelNotification(notification.tag, notification.id);
    }
  }

  clearFallbackForSession(sessionId: SessionId): void {
    this.notificationDisplayer.cancelNotification(NotificationCreator.FALLBACK_NOTIFICATION_TAG,
      NotificationIdProvider.getFallbackNotificationId(sessionId));
    this.clearSummaryNotificationIfNeeded(sessionId);
  }

  clearMessagesForRoom(sessionId: SessionId, roomId: RoomId): void {
    this.notificationDisplayer.cancelNotification(roomId, NotificationIdProvider.getRoomMessagesNotificationId(sessionId));
    this.clearSummaryNotificationIfNeeded(sessionId);
  }

  clearMessagesForThread(sessionId: SessionId, roomId: RoomId, threadId: ThreadId): void {
    const tag = NotificationCreator.messageTag(roomId, threadId);
    this.notificationDisplayer.cancelNotification(tag, NotificationIdProvider.getRoomMessagesNotificationId(sessionId));
    this.clearSummaryNotificationIfNeeded(sessionId);
  }

  clearMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId): void {
    for (const notification of this.activeNotificationsProvider.getMembershipNotificationForRoom(sessionId, roomId)) {
      this.notificationDisplayer.cancelNotification(notification.tag, notification.id);
    }
    this.clearSummaryNotificationIfNeeded(sessionId);
  }

  clearEvent(sessionId: SessionId, eventId: EventId): void {
    this.notificationDisplayer.cancelNotification(eventId, NotificationIdProvider.getRoomEventNotificationId(sessionId));
    this.clearSummaryNotificationIfNeeded(sessionId);
  }

  clearReadRoomsNotifications(sessionId: SessionId): void {
    const notifications = this.activeNotificationsProvider.getNotificationsForSession(sessionId);
    const notificationsByRoomId: [RoomId, StatusBarNotification][] = [];
    for (const notification of notifications) {
      const roomId = notification.tag !== null ? NotificationCreator.getMessageNotificationRoomId(notification.tag) : null;
      if (roomId !== null) {
        notificationsByRoomId.push([roomId, notification]);
      }
    }
    if (notificationsByRoomId.length === 0) {
      return;
    }
    const client = this.matrixClientProvider.getOrRestore(sessionId);
    if (client === null) {
      return;
    }
    for (const entry of notificationsByRoomId) {
      const roomInfo = client.getRoomInfo(entry[0]);
      if (roomInfo === null) {
        continue;
      }
      if (roomInfo.numUnreadNotifications > 0 || roomInfo.numUnreadMessages > 0 || roomInfo.numUnreadMentions > 0) {
        continue;
      }
      this.notificationDisplayer.cancelNotification(entry[1].tag, entry[1].id);
    }
    this.clearSummaryNotificationIfNeeded(sessionId);
  }

  private clearSummaryNotificationIfNeeded(sessionId: SessionId): void {
    const summaryNotification = this.activeNotificationsProvider.getSummaryNotification(sessionId);
    if (summaryNotification !== null && this.activeNotificationsProvider.count(sessionId) === 1) {
      this.notificationDisplayer.cancelNotification(null, summaryNotification.id);
    }
  }
}
