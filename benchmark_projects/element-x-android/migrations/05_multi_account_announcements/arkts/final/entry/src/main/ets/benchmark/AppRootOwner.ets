/*
 * Owner of the application root for ArkTS final (v26.10.1).
 */
import { common } from '@kit.AbilityKit';
import { DefaultAnnouncementService, DefaultAnnouncementStore, statusName } from '../announcement/Announcement';
import { LoggedInTargetKind, RootFlow, RootTargetKind } from '../appnav/RootFlow';
import { RoomListContentType } from '../home/Home';
import { DisplayedStatus, MatrixUser, SessionData } from '../matrix/MatrixApi';
import { MatrixSessionCache, RustMatrixClientFactory } from '../matrix/impl/RustMatrixClientFactory';
import { OtherAccount } from '../preferences/PreferencesRoot';
import {
  EffectLog, FixtureAnnouncementPreferences, FixtureAppPreferencesStore, FixtureFeatureFlagService, FixtureSdk,
  FixtureSessionStore
} from './sdk/FixtureSdk';

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function optText(event: Record<string, Object>, key: string): string | null {
  const value = event[key];
  return typeof value === 'string' && value.length > 0 ? value : null;
}

function targetRow(kind: string, sessionId: string | null): Record<string, Object> {
  const row: Record<string, Object> = {};
  row['target'] = kind;
  if (sessionId !== null) {
    row['sessionId'] = sessionId;
  }
  return row;
}

function statusJson(status: DisplayedStatus | null): Record<string, Object | null> | null {
  if (status === null) {
    return null;
  }
  const row: Record<string, Object | null> = {};
  row['type'] = status.type;
  row['emoji'] = status.emoji;
  row['text'] = status.text;
  return row;
}

function userJson(user: MatrixUser): Record<string, Object | null> {
  const row: Record<string, Object | null> = {};
  row['userId'] = user.userId;
  row['displayName'] = user.displayName;
  row['avatarUrl'] = user.avatarUrl;
  return row;
}

function otherAccountJson(account: OtherAccount): Record<string, Object | null> {
  const row: Record<string, Object | null> = {};
  row['userId'] = account.user.userId;
  row['displayName'] = account.user.displayName;
  row['avatarThumbnail'] = account.user.avatarThumbnail;
  row['displayedStatus'] = statusJson(account.user.displayedStatus);
  row['unreadCount'] = account.unreadCount;
  return row;
}

export class AppRootOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private sdk: FixtureSdk | null = null;
  private sessionStore: FixtureSessionStore | null = null;
  private sessionCache: MatrixSessionCache | null = null;
  private announcementService: DefaultAnnouncementService | null = null;
  private rootFlow: RootFlow | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('AppRootOwner.mount');
    const sdk = new FixtureSdk(given, this.log);
    const sessionStore = new FixtureSessionStore(given);
    const sessionCache = new MatrixSessionCache(sessionStore, new RustMatrixClientFactory(sdk, sessionStore));
    const featureFlagService = new FixtureFeatureFlagService(given);
    const appPreferencesStore = new FixtureAppPreferencesStore(given);
    const announcementService = new DefaultAnnouncementService(
      new DefaultAnnouncementStore(new FixtureAnnouncementPreferences(given))
    );
    this.sdk = sdk;
    this.sessionStore = sessionStore;
    this.sessionCache = sessionCache;
    this.announcementService = announcementService;
    this.rootFlow = new RootFlow(
      sessionStore,
      sessionCache,
      announcementService,
      featureFlagService,
      appPreferencesStore
    );
  }

  private root(): RootFlow {
    if (this.rootFlow === null) {
      throw new Error('the application root is not mounted');
    }
    return this.rootFlow;
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`AppRootOwner.${name}`);
    const root = this.root();
    const sdk = this.sdk as FixtureSdk;
    const store = this.sessionStore as FixtureSessionStore;
    switch (name) {
      case 'rootSequence': {
        const steps = event['steps'] as Object[];
        for (let i = 0; i < steps.length; i++) {
          await this.dispatch(steps[i] as Record<string, Object>);
        }
        break;
      }
      case 'appStarted':
        root.onAppStarted();
        break;
      case 'homeDismissMultiAccountAnnouncement':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.dismissMultiAccountAnnouncement();
        }
        break;
      case 'homeClickAddAccountFromAnnouncement':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.onClickAddAccountFromAnnouncement();
        }
        break;
      case 'homeDismissSwipeAvatarBanner':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.roomListPresenter.dismissSwipeAvatarBanner();
        }
        break;
      case 'homeSwipeAvatar':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.onAvatarPagerSettled(event['page'] as number);
        }
        break;
      case 'roomListDismissBanner':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.roomListPresenter.dismissBanner();
        }
        break;
      case 'roomListDismissFullScreenIntentBanner':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.roomListPresenter.dismissFullScreenIntentBanner();
        }
        break;
      case 'roomListDismissBatteryOptimizationBanner':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.roomListPresenter.dismissBatteryOptimizationBanner();
        }
        break;
      case 'roomListDismissNewNotificationSoundBanner':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.homePresenter.roomListPresenter.dismissNewNotificationSoundBanner();
        }
        break;
      case 'openAddAccount':
        root.navigateToAddAccount();
        break;
      case 'loginCancel':
        if (root.notLoggedInFlow !== null) {
          root.notLoggedInFlow.onConfirmAccountProviderBackClick();
        }
        break;
      case 'loginCompleted': {
        sdk.registerSession(event);
        const userId = text(event, 'userId');
        const displayName = optText(event, 'displayName');
        const avatarUrl = optText(event, 'avatarUrl');
        const avatarThumbnail = optText(event, 'avatarThumbnail');
        if (root.notLoggedInFlow !== null) {
          root.notLoggedInFlow.completeLogin(new SessionData(userId, displayName, avatarUrl, avatarThumbnail, 0, 0, true));
        }
        break;
      }
      case 'openSettings':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.openSettings(store);
        }
        break;
      case 'settingsToggleOtherAccountsExpanded':
        if (root.loggedInFlow !== null && root.loggedInFlow.preferencesPresenter !== null) {
          root.loggedInFlow.preferencesPresenter.toggleOtherAccountsExpanded();
        }
        break;
      case 'settingsSwitchToSession':
        if (root.loggedInFlow !== null && root.loggedInFlow.preferencesPresenter !== null) {
          root.loggedInFlow.preferencesPresenter.onOtherAccountClick(text(event, 'sessionId'));
        }
        break;
      case 'settingsSignOutClick':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.startSignOutFlow();
        }
        break;
      case 'logoutCancel':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.cancelLogout();
        }
        break;
      case 'logoutConfirm':
        if (root.loggedInFlow !== null && root.loggedInFlow.logoutPresenter !== null) {
          root.loggedInFlow.logoutPresenter.logout(false);
          root.loggedInFlow.logoutPresenter.logout(false);
        }
        break;
      case 'openIdentityConfirmation':
        if (root.loggedInFlow !== null) {
          root.loggedInFlow.openIdentityConfirmation();
        }
        break;
      case 'sessionRemoved':
        store.removeSession(text(event, 'sessionId'));
        break;
      case 'sdkProfileChanged': {
        const sid = text(event, 'sessionId');
        const displayName = optText(event, 'displayName');
        const rawStatus = event['displayedStatus'];
        let status: DisplayedStatus | null = null;
        if (rawStatus !== undefined && rawStatus !== null) {
          const obj = rawStatus as Record<string, Object>;
          status = new DisplayedStatus(
            typeof obj['type'] === 'string' ? obj['type'] as string : 'UserSet',
            optText(obj, 'emoji'),
            optText(obj, 'text')
          );
        }
        const rawUnread = event['unreadCount'];
        const unread = typeof rawUnread === 'number' ? rawUnread as number : null;
        sdk.updateProfile(sid, displayName, status, unread);
        break;
      }
      default:
        throw new Error(`Unsupported root event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const root = this.root();
    const backstack: Record<string, Object>[] = [];
    for (const rootTarget of root.backstack) {
      if (rootTarget.kind === RootTargetKind.LoggedInFlow) {
        backstack.push(targetRow('LoggedInFlow', rootTarget.sessionId));
        const loggedIn = root.loggedInFlow;
        const children = loggedIn !== null ? loggedIn.backstack : [];
        for (const child of children) {
          if (child.kind === LoggedInTargetKind.Settings) {
            backstack.push(targetRow('Settings', rootTarget.sessionId));
          } else if (child.kind === LoggedInTargetKind.Logout) {
            backstack.push(targetRow('Logout', rootTarget.sessionId));
          } else if (child.kind === LoggedInTargetKind.IdentityConfirmation) {
            backstack.push(targetRow('IdentityConfirmation', rootTarget.sessionId));
          }
        }
      } else if (rootTarget.kind === RootTargetKind.SignedOutFlow) {
        backstack.push(targetRow('SignedOutFlow', rootTarget.sessionId));
      } else {
        backstack.push(targetRow(rootTarget.kind as string, null));
      }
    }

    const svc = this.announcementService as DefaultAnnouncementService;
    const statuses: Record<string, Object> = {};
    svc.allStatuses().forEach((v, k) => {
      statuses[k] = statusName(v);
    });
    const toShow: string[] = svc.announcementsToShow().map((a) => a as string);

    const loggedIn = root.loggedInFlow;
    let homeJson: Record<string, Object | null> | null = null;
    let roomListJson: Record<string, Object | null> | null = null;
    let prefsJson: Record<string, Object | null> | null = null;
    let logoutJson: Record<string, Object | null> | null = null;
    let idConfirmJson: Record<string, Object | null> | null = null;

    if (loggedIn !== null) {
      const hs = loggedIn.homePresenter.state;
      homeJson = {};
      homeJson['showMultiAccountAnnouncement'] = hs.showMultiAccountAnnouncement;
      homeJson['currentUserAndNeighbors'] = hs.currentUserAndNeighbors.map((u: MatrixUser) => u.userId);
      homeJson['totalUnreadCount'] = hs.totalUnreadCount;

      const rs = loggedIn.homePresenter.roomListPresenter.state;
      roomListJson = {};
      roomListJson['contentType'] = rs.contentType === RoomListContentType.Empty ? 'Empty' : 'Rooms';
      roomListJson['showSwipeAvatarBanner'] = rs.showSwipeAvatarBanner;
      roomListJson['banner'] = rs.activeBanner !== null ? rs.activeBanner as string : null;

      const hasSettings = loggedIn.backstack.some((t) => t.kind === LoggedInTargetKind.Settings);
      if (hasSettings && loggedIn.preferencesPresenter !== null) {
        const ps = loggedIn.preferencesPresenter.state;
        prefsJson = {};
        prefsJson['isMultiAccountEnabled'] = ps.isMultiAccountEnabled;
        prefsJson['isOtherAccountsSectionExpanded'] = ps.isOtherAccountsSectionExpanded;
        prefsJson['otherSessions'] = ps.otherSessions.map((a: OtherAccount) => otherAccountJson(a));
      }

      const hasLogout = loggedIn.backstack.some((t) => t.kind === LoggedInTargetKind.Logout);
      if (hasLogout && loggedIn.logoutPresenter !== null) {
        logoutJson = {};
        logoutJson['currentUser'] = userJson(loggedIn.logoutPresenter.state.currentUser);
        logoutJson['isLastDevice'] = loggedIn.logoutPresenter.state.isLastDevice;
      }

      const hasIdConfirm = loggedIn.backstack.some((t) => t.kind === LoggedInTargetKind.IdentityConfirmation);
      if (hasIdConfirm && loggedIn.identityConfirmationPresenter !== null) {
        idConfirmJson = {};
        idConfirmJson['currentUser'] = userJson(loggedIn.identityConfirmationPresenter.state.currentUser);
      }
    }

    const store = this.sessionStore as FixtureSessionStore;
    const sessionRows: Record<string, Object>[] = store.getAllSessions().map((s: SessionData) => {
      const row: Record<string, Object> = {};
      row['sessionId'] = s.userId;
      row['isTokenValid'] = s.isTokenValid;
      return row;
    });

    const result: Record<string, Object | null> = {};
    result['backstack'] = backstack;
    result['latestSessionId'] = store.latestSessionId;
    result['sessions'] = sessionRows;
    result['cachedSessionIds'] = (this.sessionCache as MatrixSessionCache).cachedSessionIds();
    result['announcementsToShow'] = toShow;
    result['announcementStatuses'] = statuses;
    result['home'] = homeJson;
    result['roomList'] = roomListJson;
    result['preferences'] = prefsJson;
    result['logout'] = logoutJson;
    result['identityConfirmation'] = idConfirmJson;
    return result;
  }

  effects(): Record<string, Object | null>[] {
    return JSON.parse(JSON.stringify(this.log.rows)) as Record<string, Object | null>[];
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }
}
