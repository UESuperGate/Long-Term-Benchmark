/*
 * ArkTS port of appnav/{RootFlowNode,LoggedInFlowNode}.kt (Element X Android v26.09.4).
 */
import { AnnouncementService } from '../announcement/Announcement';
import { ChooseSelfVerificationModePresenter } from '../ftue/ChooseSelfVerificationMode';
import { HomePresenter } from '../home/Home';
import { NotLoggedInFlow } from '../login/NotLoggedInFlow';
import { LogoutPresenter } from '../logout/Logout';
import {
  AppPreferencesStore, FeatureFlagService, LoggedInState, MatrixClient, SessionData, SessionId, SessionStore
} from '../matrix/MatrixApi';
import { MatrixSessionCache } from '../matrix/impl/RustMatrixClientFactory';
import { PreferencesRootPresenter } from '../preferences/PreferencesRoot';

export enum LoggedInTargetKind {
  Home = 'Home',
  Settings = 'Settings',
  Logout = 'Logout',
  IdentityConfirmation = 'IdentityConfirmation'
}

export class LoggedInTarget {
  kind: LoggedInTargetKind;

  constructor(kind: LoggedInTargetKind) {
    this.kind = kind;
  }
}

export class LoggedInFlow {
  sessionId: SessionId;
  client: MatrixClient;
  backstack: LoggedInTarget[] = [new LoggedInTarget(LoggedInTargetKind.Home)];
  homePresenter: HomePresenter;
  preferencesPresenter: PreferencesRootPresenter | null = null;
  logoutPresenter: LogoutPresenter | null = null;
  identityConfirmationPresenter: ChooseSelfVerificationModePresenter | null = null;
  private featureFlagService: FeatureFlagService;
  private appPreferencesStore: AppPreferencesStore;

  constructor(
    sessionId: SessionId,
    client: MatrixClient,
    sessionStore: SessionStore,
    announcementService: AnnouncementService,
    featureFlagService: FeatureFlagService,
    appPreferencesStore: AppPreferencesStore
  ) {
    this.sessionId = sessionId;
    this.client = client;
    this.featureFlagService = featureFlagService;
    this.appPreferencesStore = appPreferencesStore;
    this.homePresenter = new HomePresenter(client, sessionStore, announcementService);
  }

  openSettings(sessionStore: SessionStore): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === LoggedInTargetKind.Settings) {
      return;
    }
    this.preferencesPresenter = new PreferencesRootPresenter(
      this.client,
      this.featureFlagService,
      sessionStore,
      this.appPreferencesStore
    );
    this.backstack.push(new LoggedInTarget(LoggedInTargetKind.Settings));
  }

  startSignOutFlow(): void {
    const prefs = this.preferencesPresenter;
    if (prefs !== null && this.backstack.length > 0 &&
      this.backstack[this.backstack.length - 1].kind === LoggedInTargetKind.Settings) {
      prefs.onSignOutClick(() => this.openLogoutScreen());
    } else {
      this.openLogoutScreen();
    }
  }

  private openLogoutScreen(): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === LoggedInTargetKind.Logout) {
      return;
    }
    this.logoutPresenter = new LogoutPresenter(this.client);
    this.backstack.push(new LoggedInTarget(LoggedInTargetKind.Logout));
  }

  cancelLogout(): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === LoggedInTargetKind.Logout) {
      this.backstack.pop();
      this.logoutPresenter = null;
    }
  }

  openIdentityConfirmation(): void {
    if (this.backstack.length > 0 &&
      this.backstack[this.backstack.length - 1].kind === LoggedInTargetKind.IdentityConfirmation) {
      return;
    }
    this.identityConfirmationPresenter = new ChooseSelfVerificationModePresenter(this.client);
    this.backstack.push(new LoggedInTarget(LoggedInTargetKind.IdentityConfirmation));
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
  notLoggedInFlow: NotLoggedInFlow | null = null;
  private sessionStore: SessionStore;
  private matrixSessionCache: MatrixSessionCache;
  private announcementService: AnnouncementService;
  private featureFlagService: FeatureFlagService;
  private appPreferencesStore: AppPreferencesStore;
  private started: boolean = false;
  private previousSessionIds: SessionId[] | null = null;

  constructor(
    sessionStore: SessionStore,
    matrixSessionCache: MatrixSessionCache,
    announcementService: AnnouncementService,
    featureFlagService: FeatureFlagService,
    appPreferencesStore: AppPreferencesStore
  ) {
    this.sessionStore = sessionStore;
    this.matrixSessionCache = matrixSessionCache;
    this.announcementService = announcementService;
    this.featureFlagService = featureFlagService;
    this.appPreferencesStore = appPreferencesStore;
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
  }

  navigateToAddAccount(): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === RootTargetKind.NotLoggedInFlow) {
      return;
    }
    this.notLoggedInFlow = new NotLoggedInFlow(this.sessionStore, () => this.popNotLoggedInFlow());
    this.backstack.push(new RootTarget(RootTargetKind.NotLoggedInFlow));
  }

  private popNotLoggedInFlow(): void {
    if (this.backstack.length > 0 && this.backstack[this.backstack.length - 1].kind === RootTargetKind.NotLoggedInFlow) {
      this.backstack.pop();
    }
    this.notLoggedInFlow = null;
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
    this.notLoggedInFlow = new NotLoggedInFlow(this.sessionStore, () => this.popNotLoggedInFlow());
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
    this.loggedInFlow = new LoggedInFlow(
      sessionId,
      result.client,
      this.sessionStore,
      this.announcementService,
      this.featureFlagService,
      this.appPreferencesStore
    );
  }

  private switchToSignedOutFlow(sessionId: SessionId): void {
    this.backstack = [new RootTarget(RootTargetKind.SignedOutFlow, sessionId)];
    this.loggedInFlow = null;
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
