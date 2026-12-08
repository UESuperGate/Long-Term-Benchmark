/*
 * ArkTS port of features/home/impl (HomePresenter, RoomListPresenter, RoomListBanner,
 * CurrentUserWithNeighborsBuilder, HomeTopBar) from Element X Android v26.10.1
 * (PR #7865, #7904, #7917, #7922).
 */
import { Announcement, AnnouncementService } from '../announcement/Announcement';
import {
  FeatureFlagService, FeatureFlags, MatrixClient, MatrixUser, RecoveryState, SessionData, SessionId, SessionStore
} from '../matrix/MatrixApi';

export class CurrentUserWithNeighborsBuilder {
  build(matrixUser: MatrixUser, sessions: SessionData[]): MatrixUser[] {
    const sorted = sessions.slice().sort((a: SessionData, b: SessionData) => a.position - b.position);
    const sessionList: MatrixUser[] = sorted.map((s: SessionData) =>
      s.userId === matrixUser.userId ? matrixUser : s.toMatrixUserFinal()
    );
    if (sessionList.length === 0) {
      return [matrixUser];
    }
    if (sessionList.length === 1) {
      return sessionList;
    }
    const idx = sessionList.findIndex((u: MatrixUser) => u.userId === matrixUser.userId);
    if (idx === -1) {
      return [matrixUser];
    }
    if (idx === 0) {
      return [sessionList[sessionList.length - 1], sessionList[0], sessionList[1]];
    }
    if (idx === sessionList.length - 1) {
      return [sessionList[sessionList.length - 2], sessionList[sessionList.length - 1], sessionList[0]];
    }
    return [sessionList[idx - 1], sessionList[idx], sessionList[idx + 1]];
  }
}

export enum SecurityBannerState {
  None = 'None',
  SetUpRecovery = 'SetUpRecovery',
  RecoveryKeyConfirmation = 'RecoveryKeyConfirmation'
}

export enum RoomListBanner {
  SetUpRecovery = 'SetUpRecovery',
  RecoveryKeyConfirmation = 'RecoveryKeyConfirmation',
  FullScreenIntentPermission = 'FullScreenIntentPermission',
  BatteryOptimization = 'BatteryOptimization',
  NewNotificationSound = 'NewNotificationSound',
  SwipeAvatar = 'SwipeAvatar'
}

export enum RoomListContentType {
  Empty = 'Empty',
  Rooms = 'Rooms'
}

export class RoomListState {
  contentType: RoomListContentType;
  securityBannerState: SecurityBannerState;
  activeBanner: RoomListBanner | null;
  showNewNotificationSoundBanner: boolean;
  showSwipeAvatarBanner: boolean;

  constructor(
    contentType: RoomListContentType,
    securityBannerState: SecurityBannerState,
    activeBanner: RoomListBanner | null,
    showNewNotificationSoundBanner: boolean,
    showSwipeAvatarBanner: boolean
  ) {
    this.contentType = contentType;
    this.securityBannerState = securityBannerState;
    this.activeBanner = activeBanner;
    this.showNewNotificationSoundBanner = showNewNotificationSoundBanner;
    this.showSwipeAvatarBanner = showSwipeAvatarBanner;
  }
}

export class RoomListPresenter {
  private client: MatrixClient;
  private announcementService: AnnouncementService;
  private sessionStore: SessionStore;
  private securityBannerDismissed: boolean = false;
  state: RoomListState;

  constructor(client: MatrixClient, announcementService: AnnouncementService, sessionStore: SessionStore) {
    this.client = client;
    this.announcementService = announcementService;
    this.sessionStore = sessionStore;
    this.state = this.computeState();
    this.announcementService.addListener(() => this.refresh());
    this.sessionStore.addSessionsListener(() => this.refresh());
  }

  refresh(): void {
    this.state = this.computeState();
  }

  dismissBanner(): void {
    this.securityBannerDismissed = true;
    this.refresh();
  }

  dismissFullScreenIntentBanner(): void {
    this.client.dismissFullScreenIntentBanner();
    this.refresh();
  }

  dismissBatteryOptimizationBanner(): void {
    this.client.dismissBatteryOptimizationBanner();
    this.refresh();
  }

  dismissNewNotificationSoundBanner(): void {
    this.announcementService.onAnnouncementDismissed(Announcement.NewNotificationSound);
    this.refresh();
  }

  dismissSwipeAvatarBanner(): void {
    this.announcementService.onAnnouncementDismissed(Announcement.SwipeAvatarToSwitchAccount);
    this.refresh();
  }

  private computeState(): RoomListState {
    const securityBanner = this.computeSecurityBanner();
    const announcements = this.announcementService.announcementsToShow();
    const showNewSound = announcements.includes(Announcement.NewNotificationSound);
    const showSwipeAvatar = this.sessionStore.getAllSessions().length >= 2 &&
      announcements.includes(Announcement.SwipeAvatarToSwitchAccount);
    const rooms = this.client.rooms();
    if (rooms.length === 0) {
      let emptyBanner: RoomListBanner | null = null;
      if (securityBanner === SecurityBannerState.SetUpRecovery) {
        emptyBanner = RoomListBanner.SetUpRecovery;
      } else if (securityBanner === SecurityBannerState.RecoveryKeyConfirmation) {
        emptyBanner = RoomListBanner.RecoveryKeyConfirmation;
      }
      return new RoomListState(RoomListContentType.Empty, securityBanner, emptyBanner, showNewSound, false);
    }
    let activeBanner: RoomListBanner | null = null;
    if (securityBanner === SecurityBannerState.SetUpRecovery) {
      activeBanner = RoomListBanner.SetUpRecovery;
    } else if (securityBanner === SecurityBannerState.RecoveryKeyConfirmation) {
      activeBanner = RoomListBanner.RecoveryKeyConfirmation;
    } else if (this.client.showFullScreenIntentBanner()) {
      activeBanner = RoomListBanner.FullScreenIntentPermission;
    } else if (this.client.showBatteryOptimizationBanner()) {
      activeBanner = RoomListBanner.BatteryOptimization;
    } else if (showNewSound) {
      activeBanner = RoomListBanner.NewNotificationSound;
    } else if (showSwipeAvatar) {
      activeBanner = RoomListBanner.SwipeAvatar;
    }
    return new RoomListState(RoomListContentType.Rooms, securityBanner, activeBanner, showNewSound, showSwipeAvatar);
  }

  private computeSecurityBanner(): SecurityBannerState {
    if (this.securityBannerDismissed) {
      return SecurityBannerState.None;
    }
    const recovery = this.client.recoveryState();
    if (recovery === RecoveryState.DISABLED) {
      return SecurityBannerState.SetUpRecovery;
    }
    if (recovery === RecoveryState.INCOMPLETE) {
      return SecurityBannerState.RecoveryKeyConfirmation;
    }
    return SecurityBannerState.None;
  }
}

export class HomeState {
  currentUserAndNeighbors: MatrixUser[];
  totalUnreadCount: number;
  showMultiAccountAnnouncement: boolean;
  roomListState: RoomListState;

  constructor(
    currentUserAndNeighbors: MatrixUser[],
    totalUnreadCount: number,
    showMultiAccountAnnouncement: boolean,
    roomListState: RoomListState
  ) {
    this.currentUserAndNeighbors = currentUserAndNeighbors;
    this.totalUnreadCount = totalUnreadCount;
    this.showMultiAccountAnnouncement = showMultiAccountAnnouncement;
    this.roomListState = roomListState;
  }
}

export type AddAccountCallback = () => void;
export type NavigateToSessionCallback = (sessionId: SessionId) => void;

export class HomePresenter {
  private client: MatrixClient;
  private sessionStore: SessionStore;
  private announcementService: AnnouncementService;
  private featureFlagService: FeatureFlagService;
  private onNavigateToAddAccount: AddAccountCallback;
  private onNavigateToSession: NavigateToSessionCallback;
  private builder: CurrentUserWithNeighborsBuilder = new CurrentUserWithNeighborsBuilder();
  private autoDismissing: boolean = false;
  roomListPresenter: RoomListPresenter;
  state: HomeState;

  constructor(
    client: MatrixClient,
    sessionStore: SessionStore,
    announcementService: AnnouncementService,
    featureFlagService: FeatureFlagService,
    onNavigateToAddAccount: AddAccountCallback,
    onNavigateToSession: NavigateToSessionCallback
  ) {
    this.client = client;
    this.sessionStore = sessionStore;
    this.announcementService = announcementService;
    this.featureFlagService = featureFlagService;
    this.onNavigateToAddAccount = onNavigateToAddAccount;
    this.onNavigateToSession = onNavigateToSession;
    this.roomListPresenter = new RoomListPresenter(client, announcementService, sessionStore);
    this.autoDismissMultiAccountIfNeeded();
    this.state = this.computeState();
    this.sessionStore.addSessionsListener(() => {
      this.autoDismissMultiAccountIfNeeded();
      this.refresh();
    });
    this.client.addProfileListener(() => this.refresh());
    this.client.addUnreadCountListener(() => this.refresh());
    this.announcementService.addListener(() => {
      this.autoDismissMultiAccountIfNeeded();
      this.refresh();
    });
  }

  refresh(): void {
    this.roomListPresenter.refresh();
    this.state = this.computeState();
  }

  dismissMultiAccountAnnouncement(): void {
    this.announcementService.onAnnouncementDismissed(Announcement.MultiAccount);
    this.refresh();
  }

  dismissSwipeAvatarAnnouncement(): void {
    this.announcementService.onAnnouncementDismissed(Announcement.SwipeAvatarToSwitchAccount);
    this.refresh();
  }

  onClickAddAccountFromAnnouncement(): void {
    this.dismissMultiAccountAnnouncement();
    this.onNavigateToAddAccount();
  }

  onAvatarPagerSettled(page: number): void {
    if (page === 1) {
      return;
    }
    const neighbors = this.state.currentUserAndNeighbors;
    if (page >= 0 && page < neighbors.length) {
      this.dismissSwipeAvatarAnnouncement();
      this.onNavigateToSession(neighbors[page].userId);
    }
  }

  private autoDismissMultiAccountIfNeeded(): void {
    if (this.autoDismissing) {
      return;
    }
    const sessions = this.sessionStore.getAllSessions();
    const announcements = this.announcementService.announcementsToShow();
    if (announcements.includes(Announcement.MultiAccount) && sessions.length > 1) {
      this.autoDismissing = true;
      try {
        this.announcementService.onAnnouncementDismissed(Announcement.MultiAccount);
      } finally {
        this.autoDismissing = false;
      }
    }
  }

  private computeState(): HomeState {
    const sessions = this.sessionStore.getAllSessions();
    const announcements = this.announcementService.announcementsToShow();
    const isMultiAccountEnabled = this.featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount);
    const showMultiAccount = isMultiAccountEnabled && sessions.length === 1 &&
      announcements.includes(Announcement.MultiAccount);
    const neighbors = this.builder.build(this.client.userProfile(), sessions);
    return new HomeState(neighbors, this.client.totalUnreadCount(), showMultiAccount, this.roomListPresenter.state);
  }
}
