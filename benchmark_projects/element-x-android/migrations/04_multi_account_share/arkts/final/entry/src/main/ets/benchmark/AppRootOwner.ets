/*
 * Owner of the application root: the production entry point that wires the session store, the session cache, the root
 * flow and its screens to the SDK leaves, renders their state for pages/Index, and is the public observation surface
 * described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { LoggedInTargetKind, RootFlow, RootTargetKind, ShareScreen } from '../appnav/RootFlow';
import { SessionData, SessionVerifiedStatus } from '../matrix/MatrixApi';
import { MatrixSessionCache, RustMatrixClientFactory } from '../matrix/impl/RustMatrixClientFactory';
import {
  SearchBarResultType, SelectAccount, SelectRoomInfo, ToggleAccountListExpanded, ToggleSelectedRoom, UpdateQuery
} from '../roomselect/RoomSelect';
import { AsyncActionStatus, ShareIntentData } from '../share/Share';
import { EffectLog, FixtureSdk, FixtureSessionStore } from './sdk/FixtureSdk';

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function target(kind: string, sessionId: string, roomId: string | null = null): Record<string, Object> {
  const row: Record<string, Object> = { 'target': kind, 'sessionId': sessionId };
  if (roomId !== null) {
    row['roomId'] = roomId;
  }
  return row;
}

export class AppRootOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private sdk: FixtureSdk | null = null;
  private sessionStore: FixtureSessionStore | null = null;
  private sessionCache: MatrixSessionCache | null = null;
  private rootFlow: RootFlow | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('AppRootOwner.mount');
    const sdk = new FixtureSdk(given, this.log);
    const sessionStore = new FixtureSessionStore(given);
    const sessionCache = new MatrixSessionCache(sessionStore, new RustMatrixClientFactory(sdk, sessionStore));
    this.sdk = sdk;
    this.sessionStore = sessionStore;
    this.sessionCache = sessionCache;
    this.rootFlow = new RootFlow(sessionStore, sessionCache);
  }

  private root(): RootFlow {
    if (this.rootFlow === null) {
      throw new Error('the application root is not mounted');
    }
    return this.rootFlow;
  }

  private shareScreen(): ShareScreen | null {
    return this.root().shareScreen;
  }

  private requireShareScreen(): ShareScreen {
    const screen = this.shareScreen();
    if (screen === null) {
      throw new Error('the incoming share screen is not displayed');
    }
    return screen;
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`AppRootOwner.${name}`);
    const sdk = this.sdk as FixtureSdk;
    switch (name) {
      case 'appStarted':
        this.root().onAppStarted();
        break;
      case 'incomingShare':
        this.root().onIncomingShare(new ShareIntentData(text(event, 'text')));
        break;
      case 'roomSelectToggleRoom':
        this.requireShareScreen().roomSelectPresenter.handleEvent(new ToggleSelectedRoom(text(event, 'roomId')));
        break;
      case 'roomSelectSearch':
        this.requireShareScreen().roomSelectPresenter.handleEvent(new UpdateQuery(text(event, 'query')));
        break;
      case 'roomSelectConfirm': {
        const screen = this.requireShareScreen();
        const state = screen.roomSelectPresenter.state;
        screen.roomSelectCallback.onRoomSelected(state.selectedAccount, state.selectedRooms.map((room: SelectRoomInfo) => room.roomId));
        break;
      }
      case 'roomSelectToggleAccountList':
        this.requireShareScreen().roomSelectPresenter.handleEvent(new ToggleAccountListExpanded());
        break;
      case 'roomSelectSelectAccount':
        this.requireShareScreen().roomSelectPresenter.handleEvent(new SelectAccount(text(event, 'sessionId')));
        break;
      case 'verificationDone':
        this.root().onSessionVerificationDone(text(event, 'sessionId'));
        break;
      case 'roomSelectCancel':
        this.requireShareScreen().roomSelectCallback.onCancel();
        break;
      case 'shareClearError':
        this.requireShareScreen().sharePresenter.clearError();
        break;
      case 'sdkAuthError':
        sdk.authError(text(event, 'sessionId'), event['isSoftLogout'] === true);
        break;
      case 'sdkVerificationChanged':
        sdk.setVerification(text(event, 'sessionId'), text(event, 'status') as SessionVerifiedStatus);
        break;
      case 'sessionRemoved':
        (this.sessionStore as FixtureSessionStore).removeSession(text(event, 'sessionId'));
        break;
      default:
        throw new Error(`Unsupported root event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const root = this.root();
    const backstack: Record<string, Object>[] = [];
    for (const rootTarget of root.backstack) {
      if (rootTarget.kind === RootTargetKind.LoggedInFlow) {
        backstack.push(target('LoggedInFlow', rootTarget.sessionId));
        const loggedIn = root.loggedInFlow;
        for (const child of (loggedIn !== null ? loggedIn.backstack : [])) {
          if (child.kind === LoggedInTargetKind.Room) {
            backstack.push(target('Room', rootTarget.sessionId, child.roomId));
          }
        }
      } else if (rootTarget.kind === RootTargetKind.SignedOutFlow || rootTarget.kind === RootTargetKind.IncomingShare ||
        rootTarget.kind === RootTargetKind.OtherAccountSessionVerification) {
        backstack.push(target(rootTarget.kind as string, rootTarget.sessionId));
      } else {
        const row: Record<string, Object> = { 'target': rootTarget.kind as string };
        backstack.push(row);
      }
    }
    const store = this.sessionStore as FixtureSessionStore;
    const screen = this.shareScreen();
    const result: Record<string, Object | null> = {
      'backstack': backstack,
      'latestSessionId': store.latestSessionId,
      'sessions': store.getAllSessions().map((session: SessionData) => {
        const row: Record<string, Object> = { 'sessionId': session.userId, 'isTokenValid': session.isTokenValid };
        return row;
      }),
      'cachedSessionIds': (this.sessionCache as MatrixSessionCache).cachedSessionIds(),
      'share': screen !== null ? this.shareJson(screen) : null,
      'roomSelect': screen !== null ? this.roomSelectJson(screen) : null
    };
    return result;
  }

  private shareJson(screen: ShareScreen): Record<string, Object> {
    const action = screen.sharePresenter.state.shareAction;
    const json: Record<string, Object> = { 'status': action.status as string };
    if (action.status === AsyncActionStatus.Success && action.data !== null) {
      json['sessionId'] = action.data.sessionId;
      json['roomIds'] = action.data.roomIds;
    }
    return json;
  }

  private roomSelectJson(screen: ShareScreen): Record<string, Object> {
    const state = screen.roomSelectPresenter.state;
    const resultJson: Record<string, Object> = { 'type': state.resultState.type as string };
    const roomsArr: Record<string, Object>[] = [];
    if (state.resultState.type === SearchBarResultType.Results) {
      resultJson['roomIds'] = state.resultState.results.map((room: SelectRoomInfo) => room.roomId);
      for (const room of state.resultState.results) {
        const row: Record<string, Object> = { 'roomId': room.roomId, 'name': room.name };
        roomsArr.push(row);
      }
    }
    const json: Record<string, Object> = {
      'selectedRoomIds': state.selectedRooms.map((room: SelectRoomInfo) => room.roomId),
      'query': state.searchQuery,
      'result': resultJson,
      'rooms': roomsArr,
      'selectedAccount': state.selectedAccount,
      'otherAccounts': state.otherAccounts,
      'showAccountSwitch': state.showAccountSwitch,
      'isAccountListExpanded': state.isAccountListExpanded,
      'hasRoomListError': state.hasRoomListError
    };
    return json;
  }

  effects(): Record<string, Object | null>[] {
    return JSON.parse(JSON.stringify(this.log.rows)) as Record<string, Object | null>[];
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }
}
