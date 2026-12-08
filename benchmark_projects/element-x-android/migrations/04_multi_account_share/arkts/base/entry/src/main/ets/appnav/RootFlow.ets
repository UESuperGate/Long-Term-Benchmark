/*
 * ArkTS port of appnav/{RootFlowNode,LoggedInFlowNode}.kt (Element X Android v26.09.4): the root back stack driven by
 * the stored sessions, and the logged in flow which hosts the incoming share screen.
 */
import { MatrixClient, RoomId, SessionData, SessionId, SessionStore } from '../matrix/MatrixApi';
import { MatrixSessionCache } from '../matrix/impl/RustMatrixClientFactory';
import { DEFAULT_MAX_NUMBER_OF_ROOMS, RoomSelectCallback, RoomSelectMode, RoomSelectPresenter } from '../roomselect/RoomSelect';
import { AsyncActionStatus, ShareCallback, ShareIntentData, SharePresenter } from '../share/Share';

/** The incoming share screen: the share presenter with a room selector on top of it. */
export class ShareScreen {
  sessionId: SessionId;
  sharePresenter: SharePresenter;
  roomSelectPresenter: RoomSelectPresenter;
  roomSelectCallback: RoomSelectCallback;

  constructor(sessionId: SessionId, sharePresenter: SharePresenter, roomSelectPresenter: RoomSelectPresenter,
    roomSelectCallback: RoomSelectCallback) {
    this.sessionId = sessionId;
    this.sharePresenter = sharePresenter;
    this.roomSelectPresenter = roomSelectPresenter;
    this.roomSelectCallback = roomSelectCallback;
  }
}

export enum LoggedInTargetKind {
  Home = 'Home',
  Room = 'Room',
  IncomingShare = 'IncomingShare'
}

export class LoggedInTarget {
  kind: LoggedInTargetKind;
  roomId: RoomId;

  constructor(kind: LoggedInTargetKind, roomId: RoomId = '') {
    this.kind = kind;
    this.roomId = roomId;
  }
}

class LoggedInShareCallback implements ShareCallback {
  private flow: LoggedInFlow;

  constructor(flow: LoggedInFlow) {
    this.flow = flow;
  }

  onDone(roomIds: RoomId[]): void {
    // Remove the incoming share screen
    this.flow.popShare();
    // Navigate to the room if the text was shared to a single one
    if (roomIds.length === 1) {
      this.flow.attachRoom(roomIds[0]);
    }
  }
}

class LoggedInRoomSelectCallback implements RoomSelectCallback {
  private flow: LoggedInFlow;
  private sharePresenter: SharePresenter;
  private shareCallback: ShareCallback;

  constructor(flow: LoggedInFlow, sharePresenter: SharePresenter, shareCallback: ShareCallback) {
    this.flow = flow;
    this.sharePresenter = sharePresenter;
    this.shareCallback = shareCallback;
  }

  onRoomSelected(roomIds: RoomId[]): void {
    this.sharePresenter.onRoomSelected(roomIds);
    // ShareView calls onShareSuccess once the action succeeds.
    const action = this.sharePresenter.state.shareAction;
    if (action.status === AsyncActionStatus.Success && action.data !== null) {
      this.shareCallback.onDone(action.data);
    }
  }

  onCancel(): void {
    this.flow.popShare();
  }
}

export class LoggedInFlow {
  sessionId: SessionId;
  backstack: LoggedInTarget[] = [new LoggedInTarget(LoggedInTargetKind.Home)];
  shareScreen: ShareScreen | null = null;
  private client: MatrixClient;

  constructor(sessionId: SessionId, client: MatrixClient) {
    this.sessionId = sessionId;
    this.client = client;
  }

  attachRoom(roomId: RoomId): void {
    this.backstack.push(new LoggedInTarget(LoggedInTargetKind.Room, roomId));
  }

  onIncomingShare(shareIntentData: ShareIntentData): void {
    this.backstack.push(new LoggedInTarget(LoggedInTargetKind.IncomingShare));
    const sharePresenter = new SharePresenter(shareIntentData, this.client);
    const shareCallback = new LoggedInShareCallback(this);
    this.shareScreen = new ShareScreen(this.sessionId, sharePresenter,
      new RoomSelectPresenter(RoomSelectMode.Share, DEFAULT_MAX_NUMBER_OF_ROOMS, this.client),
      new LoggedInRoomSelectCallback(this, sharePresenter, shareCallback));
  }

  popShare(): void {
    const last = this.backstack[this.backstack.length - 1];
    if (last.kind === LoggedInTargetKind.IncomingShare) {
      this.backstack.pop();
    }
    this.shareScreen = null;
  }
}

export enum RootTargetKind {
  SplashScreen = 'SplashScreen',
  NotLoggedInFlow = 'NotLoggedInFlow',
  LoggedInFlow = 'LoggedInFlow',
  SignedOutFlow = 'SignedOutFlow'
}

export class RootTarget {
  kind: RootTargetKind;
  sessionId: SessionId;

  constructor(kind: RootTargetKind, sessionId: SessionId = '') {
    this.kind = kind;
    this.sessionId = sessionId;
  }
}

export class RootFlow {
  backstack: RootTarget[] = [new RootTarget(RootTargetKind.SplashScreen)];
  loggedInFlow: LoggedInFlow | null = null;
  private sessionStore: SessionStore;
  private matrixSessionCache: MatrixSessionCache;

  constructor(sessionStore: SessionStore, matrixSessionCache: MatrixSessionCache) {
    this.sessionStore = sessionStore;
    this.matrixSessionCache = matrixSessionCache;
    sessionStore.addSessionsListener((sessions: SessionData[]) => this.onSessionsChanged(sessions));
  }

  onAppStarted(): void {
    const latestSession = this.sessionStore.getLatestSession();
    if (latestSession === null) {
      this.safeRoot(new RootTarget(RootTargetKind.NotLoggedInFlow));
    } else if (latestSession.isTokenValid) {
      this.switchToLoggedInFlow(latestSession.userId);
    } else {
      this.switchToSignedOutFlow(latestSession.userId);
    }
  }

  onIncomingShare(shareIntentData: ShareIntentData): void {
    if (this.loggedInFlow !== null) {
      this.loggedInFlow.onIncomingShare(shareIntentData);
    }
  }

  private switchToLoggedInFlow(sessionId: SessionId): void {
    const result = this.matrixSessionCache.getOrRestore(sessionId);
    if (result.client === null) {
      this.switchToSignedOutFlow(sessionId);
      return;
    }
    this.safeRoot(new RootTarget(RootTargetKind.LoggedInFlow, sessionId));
    this.loggedInFlow = new LoggedInFlow(sessionId, result.client);
  }

  private switchToSignedOutFlow(sessionId: SessionId): void {
    this.safeRoot(new RootTarget(RootTargetKind.SignedOutFlow, sessionId));
    this.loggedInFlow = null;
  }

  private safeRoot(target: RootTarget): void {
    this.backstack = [target];
  }

  private onSessionsChanged(sessions: SessionData[]): void {
    // When the token of the displayed session becomes invalid, show the signed out screen
    const root = this.backstack[0];
    if (root.kind !== RootTargetKind.LoggedInFlow) {
      return;
    }
    const currentData = sessions.find((session: SessionData) => session.userId === root.sessionId);
    if (currentData !== undefined && !currentData.isTokenValid) {
      this.switchToSignedOutFlow(root.sessionId);
    }
  }
}
