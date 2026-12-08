/*
 * ArkTS port of appnav/LoggedInEventProcessor.kt, the lifecycle part of appnav/LoggedInFlowNode.kt,
 * features/home/impl/{HomePresenter,HomeState}.kt and libraries/designsystem SnackbarDispatcher
 * (Element X Android v26.10.0).
 */
import {
  MatrixClient, MembershipChange, RoomMembershipObserver, RoomMembershipUpdate, SessionId, Subscription, SyncService
} from '../matrix/MatrixApi';
import { NotificationCleaner } from '../push/Notifications';

/** A transient message shown at the bottom of the screen. [messageKey] is the CommonStrings key. */
export class SnackbarMessage {
  messageKey: string;

  constructor(messageKey: string) {
    this.messageKey = messageKey;
  }
}

export interface SnackbarDispatcher {
  post(message: SnackbarMessage): void;
}

export class LoggedInEventProcessor {
  private snackbarDispatcher: SnackbarDispatcher;
  private roomMembershipObserver: RoomMembershipObserver;
  private sessionId: SessionId;
  private syncService: SyncService;
  private notificationCleaner: NotificationCleaner;
  /** The subscriptions of the current observation, the equivalent of the child coroutine scope. */
  private currentChildScope: Subscription[] | null = null;

  constructor(snackbarDispatcher: SnackbarDispatcher, roomMembershipObserver: RoomMembershipObserver, sessionId: SessionId,
    syncService: SyncService, notificationCleaner: NotificationCleaner) {
    this.snackbarDispatcher = snackbarDispatcher;
    this.roomMembershipObserver = roomMembershipObserver;
    this.sessionId = sessionId;
    this.syncService = syncService;
    this.notificationCleaner = notificationCleaner;
  }

  observeEvents(): void {
    if (this.currentChildScope !== null) {
      return;
    }
    const childScope: Subscription[] = [];
    this.currentChildScope = childScope;
    let lastUpdate: RoomMembershipUpdate | null = null;
    childScope.push(this.roomMembershipObserver.addListener((update: RoomMembershipUpdate) => {
      // .filter { !it.isUserInRoom }.distinctUntilChanged()
      if (update.isUserInRoom || update.equals(lastUpdate)) {
        return;
      }
      lastUpdate = update;
      switch (update.change) {
        case MembershipChange.LEFT:
          this.displayMessage(update.isSpace ? 'common_current_user_left_space' : 'common_current_user_left_room');
          break;
        case MembershipChange.INVITATION_REJECTED:
          this.displayMessage('common_current_user_rejected_invite');
          break;
        case MembershipChange.KNOCK_RETRACTED:
          this.displayMessage('common_current_user_canceled_knock');
          break;
        default:
          break;
      }
    }));
    // Use the sync service heartbeat as a 'heartbeat' update to check existing notifications
    childScope.push(this.syncService.addHeartBeatListener(() => {
      this.notificationCleaner.clearReadRoomsNotifications(this.sessionId);
    }));
  }

  stopObserving(): void {
    if (this.currentChildScope !== null) {
      for (const subscription of this.currentChildScope) {
        subscription.cancel();
      }
    }
    this.currentChildScope = null;
  }

  private displayMessage(messageKey: string): void {
    this.snackbarDispatcher.post(new SnackbarMessage(messageKey));
  }
}

export class HomeState {
  hasNetworkConnection: boolean;
  totalUnreadCount: number;

  constructor(hasNetworkConnection: boolean, totalUnreadCount: number) {
    this.hasNetworkConnection = hasNetworkConnection;
    this.totalUnreadCount = totalUnreadCount;
  }

  /** The counter displayed on the Chats item of the home navigation bar, if any. */
  get chatsCounter(): number | null {
    return this.totalUnreadCount > 0 ? this.totalUnreadCount : null;
  }
}

export class HomePresenter {
  private client: MatrixClient;
  private totalUnreadCount: number;

  constructor(client: MatrixClient) {
    this.client = client;
    this.totalUnreadCount = client.totalUnreadCount() ?? 0;
    client.syncService.addHeartBeatListener(() => {
      // Read the unread count again once the SDK processed the sync response.
      this.totalUnreadCount = this.client.totalUnreadCount() ?? 0;
    });
  }

  get state(): HomeState {
    return new HomeState(true, this.totalUnreadCount);
  }
}

/** The logged in flow of a session: its lifecycle drives the event processor. */
export class LoggedInFlow {
  client: MatrixClient;
  homePresenter: HomePresenter;
  private loggedInEventProcessor: LoggedInEventProcessor;

  constructor(client: MatrixClient, loggedInEventProcessor: LoggedInEventProcessor) {
    this.client = client;
    this.loggedInEventProcessor = loggedInEventProcessor;
    this.homePresenter = new HomePresenter(client);
  }

  onCreate(): void {
    this.loggedInEventProcessor.observeEvents();
  }

  onDestroy(): void {
    this.loggedInEventProcessor.stopObserving();
  }
}
