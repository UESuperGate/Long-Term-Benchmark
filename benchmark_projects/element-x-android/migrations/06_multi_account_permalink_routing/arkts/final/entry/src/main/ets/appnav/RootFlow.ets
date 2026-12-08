/*
 * ArkTS port of appnav/{RootFlowNode,LoggedInFlowNode}.kt (Element X Android v26.11.0, PR #7967).
 */
import { AccountSelectPresenter } from '../accountselect/AccountSelect';
import { NotLoggedInFlow } from '../login/NotLoggedInFlow';
import {
  EventId, LoggedInState, MatrixClient, PermalinkData, PermalinkKind, RoomIdOrAlias,
  SessionData, SessionId, SessionStore, ThreadId, UserId
} from '../matrix/MatrixApi';
import { MatrixSessionCache } from '../matrix/impl/RustMatrixClientFactory';
import { IntentResolver } from './intent/IntentResolver';
import { DefaultPermalinkSessionResolver, PermalinkSessionResolver } from './intent/PermalinkSessionResolver';

export enum LoggedInTargetKind {
  Home = 'Home',
  Room = 'Room',
  Thread = 'Thread',
  UserProfile = 'UserProfile'
}

export class LoggedInTarget {
  kind: LoggedInTargetKind;
  roomIdOrAlias: RoomIdOrAlias | null;
  viaParameters: string[];
  eventId: EventId | null;
  threadId: ThreadId | null;
  userId: UserId | null;

  constructor(
    kind: LoggedInTargetKind,
    roomIdOrAlias: RoomIdOrAlias | null = null,
    viaParameters: string[] = [],
    eventId: EventId | null = null,
    threadId: ThreadId | null = null,
    userId: UserId | null = null
  ) {
    this.kind = kind;
    this.roomIdOrAlias = roomIdOrAlias;
    this.viaParameters = viaParameters;
    this.eventId = eventId;
    this.threadId = threadId;
    this.userId = userId;
  }
}

export class LoggedInFlow {
  sessionId: SessionId;
  client: MatrixClient;
  backstack: LoggedInTarget[] = [new LoggedInTarget(LoggedInTargetKind.Home)];

  constructor(sessionId: SessionId, client: MatrixClient) {
    this.sessionId = sessionId;
    this.client = client;
  }

  attachPermalinkData(permalinkData: PermalinkData): void {
    if (permalinkData.kind === PermalinkKind.RoomLink && permalinkData.roomIdOrAlias !== null) {
      const focusedEventId = permalinkData.threadId !== null ? permalinkData.threadId : permalinkData.eventId;
      while (this.backstack.length > 1) {
        this.backstack.pop();
      }
      this.backstack.push(new LoggedInTarget(
        LoggedInTargetKind.Room,
        permalinkData.roomIdOrAlias,
        permalinkData.viaParameters.slice(),
        focusedEventId
      ));
      if (permalinkData.threadId !== null) {
        this.backstack.push(new LoggedInTarget(
          LoggedInTargetKind.Thread,
          permalinkData.roomIdOrAlias,
          [],
          permalinkData.eventId,
          permalinkData.threadId
        ));
      }
    } else if (permalinkData.kind === PermalinkKind.UserLink && permalinkData.userId !== null) {
      while (this.backstack.length > 1) {
        this.backstack.pop();
      }
      this.backstack.push(new LoggedInTarget(
        LoggedInTargetKind.UserProfile,
        null,
        [],
        null,
        null,
        permalinkData.userId
      ));
    }
  }
}

export enum RootTargetKind {
  SplashScreen = 'SplashScreen',
  NotLoggedInFlow = 'NotLoggedInFlow',
  LoggedInFlow = 'LoggedInFlow',
  SignedOutFlow = 'SignedOutFlow',
  AccountSelect = 'AccountSelect'
}

export class RootTarget {
  kind: RootTargetKind;
  sessionId: SessionId;
  permalinkData: PermalinkData | null;

  constructor(kind: RootTargetKind, sessionId: SessionId = '', permalinkData: PermalinkData | null = null) {
    this.kind = kind;
    this.sessionId = sessionId;
    this.permalinkData = permalinkData;
  }
}

export class RootFlow {
  backstack: RootTarget[] = [new RootTarget(RootTargetKind.SplashScreen)];
  loggedInFlow: LoggedInFlow | null = null;
  notLoggedInFlow: NotLoggedInFlow | null = null;
  accountSelectPresenter: AccountSelectPresenter | null = null;
  private sessionStore: SessionStore;
  private matrixSessionCache: MatrixSessionCache;
  private intentResolver: IntentResolver;
  private permalinkSessionResolver: PermalinkSessionResolver;
  private started: boolean = false;
  private previousSessionIds: SessionId[] | null = null;

  constructor(
    sessionStore: SessionStore,
    matrixSessionCache: MatrixSessionCache,
    intentResolver: IntentResolver,
    permalinkSessionResolver: PermalinkSessionResolver = new DefaultPermalinkSessionResolver(matrixSessionCache)
  ) {
    this.sessionStore = sessionStore;
    this.matrixSessionCache = matrixSessionCache;
    this.intentResolver = intentResolver;
    this.permalinkSessionResolver = permalinkSessionResolver;
    this.sessionStore.addSessionsListener((sessions: SessionData[]) => this.onSessionsChanged(sessions));
    this.sessionStore.addLoggedInStateListener((state: LoggedInState) => this.onLoggedInStateChanged(state));
  }

  onAppStarted(): void {
    this.started = true;
    const latest = this.sessionStore.getLatestSession();
    if (latest === null) {
      this.switchToNotLoggedInFlow();
    } else if (latest.isTokenValid) {
      this.switchToLoggedInFlow(latest.userId);
    } else {
      this.switchToSignedOutFlow(latest.userId);
    }
    this.restoreAllSessions();
  }

  private restoreAllSessions(): void {
    for (const s of this.sessionStore.getAllSessions()) {
      if (s.isTokenValid) {
        this.matrixSessionCache.getOrRestore(s.userId);
      }
    }
  }

  handleIntent(actionViewData: string | null): void {
    const resolved = this.intentResolver.resolve(actionViewData);
    if (resolved !== null) {
      this.navigateTo(resolved.permalinkData);
    }
  }

  private navigateTo(permalinkData: PermalinkData): void {
    const sessionIds = this.sessionStore.getAllSessions().map((s: SessionData) => s.userId);
    const latestSessionId = sessionIds.length > 0 ? sessionIds[0] : null;
    if (latestSessionId === null) {
      this.switchToNotLoggedInFlow();
      return;
    }
    if (permalinkData.kind === PermalinkKind.FallbackLink || permalinkData.kind === PermalinkKind.RoomEmailInviteLink) {
      if (this.loggedInFlow === null) {
        this.attachSession(latestSessionId);
      }
      return;
    }
    if (permalinkData.kind === PermalinkKind.RoomLink && permalinkData.roomIdOrAlias !== null) {
      const targetRef = permalinkData.roomIdOrAlias;
      this.openPermalink(permalinkData, sessionIds, () => this.permalinkSessionResolver.resolveForRoom(targetRef, sessionIds));
    } else if (permalinkData.kind === PermalinkKind.UserLink && permalinkData.userId !== null) {
      const targetUser = permalinkData.userId;
      this.openPermalink(permalinkData, sessionIds, () => this.permalinkSessionResolver.resolveForUser(targetUser, sessionIds));
    }
  }

  private openPermalink(
    permalinkData: PermalinkData,
    sessionIds: SessionId[],
    resolveSessionId: () => SessionId | null
  ): void {
    const latestSessionId = sessionIds[0];
    const sessionId = sessionIds.length === 1 ? latestSessionId : resolveSessionId();
    if (sessionId !== null) {
      this.popAccountSelectIfPresent();
      const flow = this.attachSession(sessionId);
      if (flow !== null) {
        flow.attachPermalinkData(permalinkData);
      }
    } else {
      if (this.loggedInFlow === null || this.loggedInFlow.sessionId !== latestSessionId) {
        this.attachSession(latestSessionId);
      }
      this.popAccountSelectIfPresent();
      this.accountSelectPresenter = new AccountSelectPresenter(
        permalinkData,
        this.sessionStore,
        this.matrixSessionCache
      );
      this.backstack.push(new RootTarget(RootTargetKind.AccountSelect, latestSessionId, permalinkData));
    }
  }

  onAccountSelectConfirm(): void {
    if (this.backstack.length === 0) {
      return;
    }
    const navTarget = this.backstack[this.backstack.length - 1];
    if (navTarget.kind !== RootTargetKind.AccountSelect || navTarget.permalinkData === null) {
      return;
    }
    const presenter = this.accountSelectPresenter;
    const selected = presenter !== null && presenter.state.currentAccount !== null
      ? presenter.state.currentAccount.userId
      : null;
    if (selected === null) {
      return;
    }
    if (this.matrixSessionCache.getOrRestore(selected).client === null) {
      presenter!.setSwitchError('SessionRestoreFailed');
      return;
    }
    presenter!.setSwitchError(null);
    if (selected === navTarget.sessionId) {
      this.popAccountSelectIfPresent();
    }
    const flow = this.attachSession(selected);
    if (flow !== null) {
      flow.attachPermalinkData(navTarget.permalinkData);
    }
  }

  onAccountSelectDismiss(): void {
    this.popAccountSelectIfPresent();
  }

  navigateToAddAccount(): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === RootTargetKind.NotLoggedInFlow) {
      return;
    }
    const flow = new NotLoggedInFlow(this.sessionStore, () => this.popNotLoggedInFlow());
    this.notLoggedInFlow = flow;
    this.backstack.push(new RootTarget(RootTargetKind.NotLoggedInFlow));
  }

  private popAccountSelectIfPresent(): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === RootTargetKind.AccountSelect) {
      this.backstack.pop();
    }
    this.accountSelectPresenter = null;
  }

  private popNotLoggedInFlow(): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === RootTargetKind.NotLoggedInFlow) {
      this.backstack.pop();
    }
    this.notLoggedInFlow = null;
  }

  private attachSession(sessionId: SessionId): LoggedInFlow | null {
    this.sessionStore.setLatestSession(sessionId);
    if (this.loggedInFlow !== null && this.loggedInFlow.sessionId === sessionId) {
      return this.loggedInFlow;
    }
    const first = this.backstack[0];
    const currentRoot = first !== undefined && first.kind === RootTargetKind.LoggedInFlow ? first.sessionId : null;
    if (currentRoot !== sessionId) {
      this.switchToLoggedInFlow(sessionId);
    }
    return this.loggedInFlow;
  }

  private onLoggedInStateChanged(loggedInState: LoggedInState): void {
    if (!this.started) {
      return;
    }
    if (!loggedInState.isLoggedIn) {
      this.switchToNotLoggedInFlow();
      return;
    }
    if (!loggedInState.isTokenValid) {
      this.switchToSignedOutFlow(loggedInState.sessionId);
      return;
    }
    const first = this.backstack[0];
    const current = first !== undefined && first.kind === RootTargetKind.LoggedInFlow ? first.sessionId : null;
    if (current !== loggedInState.sessionId) {
      this.switchToLoggedInFlow(loggedInState.sessionId);
    }
  }

  private switchToNotLoggedInFlow(): void {
    this.matrixSessionCache.removeAll();
    this.loggedInFlow = null;
    this.accountSelectPresenter = null;
    const flow = new NotLoggedInFlow(this.sessionStore, () => this.popNotLoggedInFlow());
    this.notLoggedInFlow = flow;
    this.backstack = [new RootTarget(RootTargetKind.NotLoggedInFlow)];
  }

  private switchToLoggedInFlow(sessionId: SessionId): void {
    const result = this.matrixSessionCache.getOrRestore(sessionId);
    if (result.client === null) {
      this.switchToSignedOutFlow(sessionId);
      return;
    }
    this.backstack = [new RootTarget(RootTargetKind.LoggedInFlow, sessionId)];
    this.notLoggedInFlow = null;
    this.accountSelectPresenter = null;
    this.loggedInFlow = new LoggedInFlow(sessionId, result.client);
    this.restoreAllSessions();
  }

  private switchToSignedOutFlow(sessionId: SessionId): void {
    this.backstack = [new RootTarget(RootTargetKind.SignedOutFlow, sessionId)];
    this.loggedInFlow = null;
    this.accountSelectPresenter = null;
  }

  private onSessionsChanged(sessions: SessionData[]): void {
    const current = sessions.map((s: SessionData) => s.userId);
    const prev = this.previousSessionIds ?? [];
    for (const id of prev) {
      if (!current.includes(id)) {
        this.matrixSessionCache.remove(id);
      }
    }
    this.previousSessionIds = current;
  }
}
