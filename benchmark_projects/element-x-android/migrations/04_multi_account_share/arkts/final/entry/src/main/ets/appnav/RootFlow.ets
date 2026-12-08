/*
 * ArkTS port of appnav/{RootFlowNode,LoggedInFlowNode}.kt and appnav/verification/OtherSessionVerificationNode.kt
 * (Element X Android v26.10.1): the root back stack driven by the stored sessions, which hosts the incoming share screen
 * and the verification of other accounts, and the logged in flow of the current session.
 */
import { MatrixClient, RoomId, SessionData, SessionId, SessionStore } from '../matrix/MatrixApi';
import { MatrixSessionCache } from '../matrix/impl/RustMatrixClientFactory';
import {
  DEFAULT_MAX_NUMBER_OF_ROOMS, RoomSelectCallback, RoomSelectMode, RoomSelectNavigator, RoomSelectPresenter
} from '../roomselect/RoomSelect';
import { AsyncActionStatus, ShareCallback, ShareDataSender, ShareIntentData, SharePresenter } from '../share/Share';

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
  Room = 'Room'
}

export class LoggedInTarget {
  kind: LoggedInTargetKind;
  roomId: RoomId;

  constructor(kind: LoggedInTargetKind, roomId: RoomId = '') {
    this.kind = kind;
    this.roomId = roomId;
  }
}

export class LoggedInFlow {
  sessionId: SessionId;
  backstack: LoggedInTarget[] = [new LoggedInTarget(LoggedInTargetKind.Home)];
  private client: MatrixClient;

  constructor(sessionId: SessionId, client: MatrixClient) {
    this.sessionId = sessionId;
    this.client = client;
  }

  attachRoom(roomId: RoomId): void {
    this.backstack.push(new LoggedInTarget(LoggedInTargetKind.Room, roomId));
  }
}

export enum RootTargetKind {
  SplashScreen = 'SplashScreen',
  NotLoggedInFlow = 'NotLoggedInFlow',
  LoggedInFlow = 'LoggedInFlow',
  SignedOutFlow = 'SignedOutFlow',
  IncomingShare = 'IncomingShare',
  OtherAccountSessionVerification = 'OtherAccountSessionVerification'
}

export class RootTarget {
  kind: RootTargetKind;
  sessionId: SessionId;

  constructor(kind: RootTargetKind, sessionId: SessionId = '') {
    this.kind = kind;
    this.sessionId = sessionId;
  }

  equals(other: RootTarget | undefined): boolean {
    return other !== undefined && other.kind === this.kind && other.sessionId === this.sessionId;
  }
}

class RootShareCallback implements ShareCallback {
  private root: RootFlow;

  constructor(root: RootFlow) {
    this.root = root;
  }

  onDone(sessionId: SessionId, roomIds: RoomId[]): void {
    // Remove the incoming share screen
    this.root.popShare();
    // Switch to the session which has been used to share the data, if necessary,
    // and navigate to the room if the data was shared to a single one.
    const loggedIn = this.root.attachSession(sessionId);
    if (loggedIn !== null && roomIds.length === 1) {
      loggedIn.attachRoom(roomIds[0]);
    }
  }

  onCancel(): void {
    this.root.popShare();
  }

  onSessionVerificationRequired(sessionId: SessionId): void {
    const target = new RootTarget(RootTargetKind.OtherAccountSessionVerification, sessionId);
    if (!target.equals(this.root.backstack[this.root.backstack.length - 1])) {
      this.root.pushVerification(target);
    }
  }
}

class ShareRoomSelectNavigator implements RoomSelectNavigator {
  private callback: ShareCallback;

  constructor(callback: ShareCallback) {
    this.callback = callback;
  }

  navigateToSessionVerification(sessionId: SessionId): void {
    this.callback.onSessionVerificationRequired(sessionId);
  }
}

class ShareRoomSelectCallback implements RoomSelectCallback {
  private sharePresenter: SharePresenter;
  private shareCallback: ShareCallback;

  constructor(sharePresenter: SharePresenter, shareCallback: ShareCallback) {
    this.sharePresenter = sharePresenter;
    this.shareCallback = shareCallback;
  }

  onRoomSelected(sessionId: SessionId, roomIds: RoomId[]): void {
    this.sharePresenter.onRoomSelected(sessionId, roomIds);
    // ShareView calls onShareSuccess once the action succeeds.
    const action = this.sharePresenter.state.shareAction;
    if (action.status === AsyncActionStatus.Success && action.data !== null) {
      this.shareCallback.onDone(action.data.sessionId, action.data.roomIds);
    }
  }

  onCancel(): void {
    this.shareCallback.onCancel();
  }
}

export class RootFlow {
  backstack: RootTarget[] = [new RootTarget(RootTargetKind.SplashScreen)];
  loggedInFlow: LoggedInFlow | null = null;
  shareScreen: ShareScreen | null = null;
  private sessionStore: SessionStore;
  private matrixSessionCache: MatrixSessionCache;
  private previousSessionIds: SessionId[] | null = null;

  constructor(sessionStore: SessionStore, matrixSessionCache: MatrixSessionCache) {
    this.sessionStore = sessionStore;
    this.matrixSessionCache = matrixSessionCache;
    sessionStore.addSessionsListener((sessions: SessionData[]) => this.onSessionsChanged(sessions));
  }

  onAppStarted(): void {
    const latestSession = this.sessionStore.getLatestSession();
    if (latestSession === null) {
      this.setRoot(new RootTarget(RootTargetKind.NotLoggedInFlow));
    } else if (latestSession.isTokenValid) {
      this.switchToLoggedInFlow(latestSession.userId);
    } else {
      this.switchToSignedOutFlow(latestSession.userId);
    }
    this.restoreAllSessions();
  }

  /** Restore all the sessions with a valid token, so that they sync and can receive incoming verification requests. */
  private restoreAllSessions(): void {
    for (const sessionData of this.sessionStore.getAllSessions()) {
      if (sessionData.isTokenValid) {
        this.matrixSessionCache.getOrRestore(sessionData.userId);
      }
    }
  }

  private get currentSessionId(): SessionId | null {
    const root = this.backstack[0];
    return root !== undefined && root.kind === RootTargetKind.LoggedInFlow ? root.sessionId : null;
  }

  onIncomingShare(shareIntentData: ShareIntentData): void {
    const sessionId = this.currentSessionId;
    if (sessionId === null) {
      return;
    }
    this.backstack.push(new RootTarget(RootTargetKind.IncomingShare, sessionId));
    const sharePresenter = new SharePresenter(shareIntentData, this.matrixSessionCache, new ShareDataSender());
    const callback = new RootShareCallback(this);
    const roomSelectPresenter = new RoomSelectPresenter(sessionId, RoomSelectMode.share(), DEFAULT_MAX_NUMBER_OF_ROOMS,
      new ShareRoomSelectNavigator(callback), this.matrixSessionCache, this.sessionStore);
    this.shareScreen = new ShareScreen(sessionId, sharePresenter, roomSelectPresenter,
      new ShareRoomSelectCallback(sharePresenter, callback));
  }

  /** OtherSessionVerificationNode: it cannot be displayed for a session without a client. */
  pushVerification(target: RootTarget): void {
    if (this.matrixSessionCache.getOrNull(target.sessionId) === null) {
      return;
    }
    this.backstack.push(target);
  }

  /** OtherSessionVerificationNode.Callback.onDone */
  onSessionVerificationDone(sessionId: SessionId): void {
    const target = new RootTarget(RootTargetKind.OtherAccountSessionVerification, sessionId);
    if (target.equals(this.backstack[this.backstack.length - 1])) {
      this.backstack.pop();
    }
  }

  /** Displays the logged in flow of [sessionId], switching to it if another session is displayed. */
  attachSession(sessionId: SessionId): LoggedInFlow | null {
    if (this.currentSessionId !== sessionId) {
      this.sessionStore.setLatestSession(sessionId);
      this.switchToLoggedInFlow(sessionId);
    }
    return this.loggedInFlow !== null && this.loggedInFlow.sessionId === sessionId ? this.loggedInFlow : null;
  }

  popShare(): void {
    this.backstack = this.backstack.filter((target: RootTarget) => target.kind !== RootTargetKind.IncomingShare);
    this.shareScreen = null;
  }

  private switchToLoggedInFlow(sessionId: SessionId): void {
    const result = this.matrixSessionCache.getOrRestore(sessionId);
    if (result.client === null) {
      this.switchToSignedOutFlow(sessionId);
      return;
    }
    this.setRoot(new RootTarget(RootTargetKind.LoggedInFlow, sessionId));
    this.loggedInFlow = new LoggedInFlow(sessionId, result.client);
  }

  private switchToSignedOutFlow(sessionId: SessionId): void {
    this.setRoot(new RootTarget(RootTargetKind.SignedOutFlow, sessionId));
    this.loggedInFlow = null;
  }

  /**
   * Set the root of the backstack. If an incoming share is displayed, keep it on top of the new root, so that the user can
   * finish sharing, for instance with another account if the current one has been signed out.
   */
  private setRoot(target: RootTarget): void {
    const hasIncomingShare = this.backstack.some((item: RootTarget) => item.kind === RootTargetKind.IncomingShare);
    if (hasIncomingShare) {
      this.backstack[0] = target;
    } else {
      this.backstack = [target];
    }
  }

  private onSessionsChanged(sessions: SessionData[]): void {
    // Remove from the cache the sessions which have been removed from the session store, for instance after a logout
    const current = sessions.map((session: SessionData) => session.userId);
    for (const sessionId of (this.previousSessionIds ?? [])) {
      if (current.includes(sessionId)) {
        continue;
      }
      // The verification of a removed session cannot continue, for instance if the user has signed out from it
      const target = new RootTarget(RootTargetKind.OtherAccountSessionVerification, sessionId);
      for (let i = this.backstack.length - 1; i >= 0; i--) {
        if (target.equals(this.backstack[i])) {
          this.backstack.splice(i, 1);
          break;
        }
      }
      this.matrixSessionCache.remove(sessionId);
    }
    this.previousSessionIds = current;
    // When the token of the displayed session becomes invalid, show the signed out screen
    const displayed = this.currentSessionId;
    if (displayed === null) {
      return;
    }
    const displayedData = sessions.find((session: SessionData) => session.userId === displayed);
    if (displayedData !== undefined && !displayedData.isTokenValid) {
      this.switchToSignedOutFlow(displayed);
    }
  }
}
