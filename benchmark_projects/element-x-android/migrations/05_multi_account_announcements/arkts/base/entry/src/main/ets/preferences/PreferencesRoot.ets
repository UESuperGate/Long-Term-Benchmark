/*
 * ArkTS port of PreferencesRootPresenter (Element X Android v26.09.4).
 */
import { DirectLogoutPresenter, DirectLogoutState } from '../logout/Logout';
import {
  AppPreferencesStore, FeatureFlagService, FeatureFlags, MatrixClient, MatrixUser, SessionData, SessionId, SessionStore
} from '../matrix/MatrixApi';

export type SignOutFlowCallback = () => void;

export class PreferencesRootState {
  myUser: MatrixUser;
  directLogoutState: DirectLogoutState;
  isMultiAccountEnabled: boolean;
  isOtherAccountsSectionExpanded: boolean;
  otherSessions: MatrixUser[];

  constructor(
    myUser: MatrixUser,
    directLogoutState: DirectLogoutState,
    isMultiAccountEnabled: boolean,
    isOtherAccountsSectionExpanded: boolean,
    otherSessions: MatrixUser[]
  ) {
    this.myUser = myUser;
    this.directLogoutState = directLogoutState;
    this.isMultiAccountEnabled = isMultiAccountEnabled;
    this.isOtherAccountsSectionExpanded = isOtherAccountsSectionExpanded;
    this.otherSessions = otherSessions;
  }
}

export class PreferencesRootPresenter {
  private matrixClient: MatrixClient;
  private featureFlagService: FeatureFlagService;
  private sessionStore: SessionStore;
  private appPreferencesStore: AppPreferencesStore;
  private directLogoutPresenter: DirectLogoutPresenter;
  state: PreferencesRootState;

  constructor(
    matrixClient: MatrixClient,
    featureFlagService: FeatureFlagService,
    sessionStore: SessionStore,
    appPreferencesStore: AppPreferencesStore
  ) {
    this.matrixClient = matrixClient;
    this.featureFlagService = featureFlagService;
    this.sessionStore = sessionStore;
    this.appPreferencesStore = appPreferencesStore;
    this.directLogoutPresenter = new DirectLogoutPresenter(matrixClient);
    this.state = this.computeState();
    this.sessionStore.addSessionsListener(() => this.refresh());
    this.matrixClient.addProfileListener(() => this.refresh());
    this.appPreferencesStore.addOtherAccountsExpandedListener(() => this.refresh());
  }

  refresh(): void {
    this.directLogoutPresenter.refresh();
    this.state = this.computeState();
  }

  switchToSession(sessionId: SessionId): void {
    this.sessionStore.setLatestSession(sessionId);
  }

  toggleOtherAccountsExpanded(): void {
    this.appPreferencesStore.setOtherAccountsExpanded(!this.appPreferencesStore.isOtherAccountsExpanded());
    this.refresh();
  }

  onSignOutClick(startSignOutFlow: SignOutFlowCallback): void {
    if (this.state.directLogoutState.canDoDirectSignOut) {
      this.directLogoutPresenter.logout(false);
    } else {
      startSignOutFlow();
    }
  }

  private computeState(): PreferencesRootState {
    const currentId = this.matrixClient.sessionId;
    const others: MatrixUser[] = this.sessionStore.getAllSessions()
      .filter((s: SessionData) => s.userId !== currentId)
      .map((s: SessionData) => s.toMatrixUserBase());
    return new PreferencesRootState(
      this.matrixClient.userProfile(),
      this.directLogoutPresenter.state,
      this.featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount),
      this.appPreferencesStore.isOtherAccountsExpanded(),
      others
    );
  }
}
