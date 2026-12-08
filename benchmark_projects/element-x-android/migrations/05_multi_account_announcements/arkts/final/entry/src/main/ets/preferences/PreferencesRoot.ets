/*
 * ArkTS port of OtherAccount, PreferencesRootPresenter, PreferencesRootNode
 * from Element X Android v26.10.1 (PR #7788, #7917, #7922, #7961).
 */
import {
  AppPreferencesStore, FeatureFlagService, FeatureFlags, MatrixClient, MatrixClientProvider, MatrixUser,
  SessionData, SessionId, SessionStore
} from '../matrix/MatrixApi';

export class OtherAccount {
  user: MatrixUser;
  unreadCount: number;

  constructor(user: MatrixUser, unreadCount: number) {
    this.user = user;
    this.unreadCount = unreadCount;
  }
}

export type SwitchToSessionCallback = (sessionId: SessionId) => void;
export type SignOutFlowCallback = () => void;

export class PreferencesRootState {
  myUser: MatrixUser;
  isMultiAccountEnabled: boolean;
  isOtherAccountsSectionExpanded: boolean;
  otherSessions: OtherAccount[];

  constructor(
    myUser: MatrixUser,
    isMultiAccountEnabled: boolean,
    isOtherAccountsSectionExpanded: boolean,
    otherSessions: OtherAccount[]
  ) {
    this.myUser = myUser;
    this.isMultiAccountEnabled = isMultiAccountEnabled;
    this.isOtherAccountsSectionExpanded = isOtherAccountsSectionExpanded;
    this.otherSessions = otherSessions;
  }
}

export class PreferencesRootPresenter {
  private matrixClient: MatrixClient;
  private featureFlagService: FeatureFlagService;
  private sessionStore: SessionStore;
  private matrixClientProvider: MatrixClientProvider;
  private appPreferencesStore: AppPreferencesStore;
  private onSwitchToSession: SwitchToSessionCallback;
  private observedOtherClients: Set<SessionId> = new Set<SessionId>();
  state: PreferencesRootState;

  constructor(
    matrixClient: MatrixClient,
    featureFlagService: FeatureFlagService,
    sessionStore: SessionStore,
    matrixClientProvider: MatrixClientProvider,
    appPreferencesStore: AppPreferencesStore,
    onSwitchToSession: SwitchToSessionCallback
  ) {
    this.matrixClient = matrixClient;
    this.featureFlagService = featureFlagService;
    this.sessionStore = sessionStore;
    this.matrixClientProvider = matrixClientProvider;
    this.appPreferencesStore = appPreferencesStore;
    this.onSwitchToSession = onSwitchToSession;
    this.state = this.computeState();
    this.sessionStore.addSessionsListener(() => this.refresh());
    this.matrixClient.addProfileListener(() => this.refresh());
    this.appPreferencesStore.addOtherAccountsExpandedListener(() => this.refresh());
  }

  refresh(): void {
    this.state = this.computeState();
  }

  onOtherAccountClick(sessionId: SessionId): void {
    this.onSwitchToSession(sessionId);
  }

  toggleOtherAccountsExpanded(): void {
    this.appPreferencesStore.setOtherAccountsExpanded(!this.appPreferencesStore.isOtherAccountsExpanded());
    this.refresh();
  }

  onSignOutClick(startSignOutFlow: SignOutFlowCallback): void {
    startSignOutFlow();
  }

  private computeState(): PreferencesRootState {
    const currentId = this.matrixClient.sessionId;
    const others: OtherAccount[] = this.sessionStore.getAllSessions()
      .filter((s: SessionData) => s.userId !== currentId)
      .map((s: SessionData) => this.otherAccountFor(s));
    return new PreferencesRootState(
      this.matrixClient.userProfile(),
      this.featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount),
      this.appPreferencesStore.isOtherAccountsExpanded(),
      others
    );
  }

  private otherAccountFor(sessionData: SessionData): OtherAccount {
    const user = sessionData.toMatrixUserFinal();
    const client = this.matrixClientProvider.getOrNull(sessionData.userId);
    if (client === null) {
      return new OtherAccount(user, 0);
    }
    if (!this.observedOtherClients.has(sessionData.userId)) {
      this.observedOtherClients.add(sessionData.userId);
      client.addProfileListener(() => this.refresh());
      client.addUnreadCountListener(() => this.refresh());
    }
    const profile = client.userProfile();
    return new OtherAccount(
      user.withStatus(profile.displayedStatus, profile.rawStatus),
      client.totalUnreadCount()
    );
  }
}
