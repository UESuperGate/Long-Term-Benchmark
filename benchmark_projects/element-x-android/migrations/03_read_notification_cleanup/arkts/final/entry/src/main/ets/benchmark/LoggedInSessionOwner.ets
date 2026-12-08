/*
 * Page owner of a logged in session: the production entry point that wires the logged in flow, the event
 * processor, the home presenter and the notification drawer manager to the session leaves, renders their
 * state for pages/Index, and is the public observation surface described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { LoggedInEventProcessor, LoggedInFlow, SnackbarDispatcher, SnackbarMessage } from '../appnav/LoggedIn';
import { RoomListState } from '../matrix/MatrixApi';
import {
  DefaultActiveNotificationsProvider, DefaultNotificationDrawerManager, NavigationState, NavigationStateKind
} from '../push/Notifications';
import { EffectLog, FixtureMatrixClient, FixtureNotificationManager } from './sdk/FixtureSdk';

class LoggingSnackbarDispatcher implements SnackbarDispatcher {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  post(message: SnackbarMessage): void {
    const row: Record<string, Object | null> = { 'name': 'snackbar', 'message': message.messageKey };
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

export class LoggedInSessionOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private snackbarDispatcher: SnackbarDispatcher;
  private client: FixtureMatrixClient | null = null;
  private notificationManager: FixtureNotificationManager | null = null;
  private drawerManager: DefaultNotificationDrawerManager | null = null;
  private flow: LoggedInFlow | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
    this.snackbarDispatcher = new LoggingSnackbarDispatcher(this.log);
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('LoggedInSessionOwner.mount');
    const client = new FixtureMatrixClient(given);
    const notificationManager = new FixtureNotificationManager(given, client.sessionId, this.log);
    this.client = client;
    this.notificationManager = notificationManager;
    this.drawerManager = new DefaultNotificationDrawerManager(notificationManager, client,
      new DefaultActiveNotificationsProvider(notificationManager));
    this.flow = new LoggedInFlow(client, new LoggedInEventProcessor(this.snackbarDispatcher, client.roomMembershipObserver,
      client.sessionId, client.syncService, this.drawerManager));
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`LoggedInSessionOwner.${name}`);
    const client = this.requireClient();
    const flow = this.requireFlow();
    const drawerManager = this.drawerManager as DefaultNotificationDrawerManager;
    switch (name) {
      case 'flowCreated':
        flow.onCreate();
        break;
      case 'flowDestroyed':
        flow.onDestroy();
        break;
      case 'syncResponse':
        client.receiveSyncResponse(event);
        break;
      case 'roomListStateChanged':
        client.setRoomListState(text(event, 'state') as RoomListState);
        break;
      case 'membershipChanged':
        client.receiveMembershipUpdate(event);
        break;
      case 'openRoom':
        drawerManager.onAppNavigationStateChange(new NavigationState(NavigationStateKind.Room, client.sessionId, text(event, 'roomId')));
        break;
      case 'openThread':
        drawerManager.onAppNavigationStateChange(new NavigationState(NavigationStateKind.Thread, client.sessionId,
          text(event, 'roomId'), text(event, 'threadId')));
        break;
      default:
        throw new Error(`Unsupported session event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const home = this.requireFlow().homePresenter.state;
    const homeJson: Record<string, Object | null> = {
      'hasNetworkConnection': home.hasNetworkConnection,
      'totalUnreadCount': home.totalUnreadCount,
      'chatsCounter': home.chatsCounter
    };
    const result: Record<string, Object | null> = {
      'activeNotifications': (this.notificationManager as FixtureNotificationManager).snapshot(),
      'home': homeJson
    };
    return result;
  }

  effects(): Record<string, Object | null>[] {
    return JSON.parse(JSON.stringify(this.log.rows)) as Record<string, Object | null>[];
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }

  private requireClient(): FixtureMatrixClient {
    if (this.client === null) {
      throw new Error('the session is not mounted');
    }
    return this.client;
  }

  private requireFlow(): LoggedInFlow {
    if (this.flow === null) {
      throw new Error('the session is not mounted');
    }
    return this.flow;
  }
}
