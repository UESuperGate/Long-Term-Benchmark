/*
 * ArkTS port of appnav/LoggedInEventProcessor.kt, the lifecycle part of appnav/LoggedInFlowNode.kt,
 * features/home/impl/{HomePresenter,HomeState}.kt and libraries/designsystem SnackbarDispatcher
 * (Element X Android v26.09.4).
 */
import { MatrixClient, MembershipChange, RoomMembershipObserver, RoomMembershipUpdate, Subscription } from '../matrix/MatrixApi';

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
  private observingJob: Subscription | null = null;

  constructor(snackbarDispatcher: SnackbarDispatcher, roomMembershipObserver: RoomMembershipObserver) {
    this.snackbarDispatcher = snackbarDispatcher;
    this.roomMembershipObserver = roomMembershipObserver;
  }

  observeEvents(): void {
    // Each call collects the updates again, with its own distinctUntilChanged state.
    let lastUpdate: RoomMembershipUpdate | null = null;
    this.observingJob = this.roomMembershipObserver.addListener((update: RoomMembershipUpdate) => {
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
    });
  }

  stopObserving(): void {
    if (this.observingJob !== null) {
      this.observingJob.cancel();
    }
    this.observingJob = null;
  }

  private displayMessage(messageKey: string): void {
    this.snackbarDispatcher.post(new SnackbarMessage(messageKey));
  }
}

export class HomeState {
  hasNetworkConnection: boolean;

  constructor(hasNetworkConnection: boolean) {
    this.hasNetworkConnection = hasNetworkConnection;
  }
}

export class HomePresenter {
  private client: MatrixClient;

  constructor(client: MatrixClient) {
    this.client = client;
  }

  get state(): HomeState {
    return new HomeState(true);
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
