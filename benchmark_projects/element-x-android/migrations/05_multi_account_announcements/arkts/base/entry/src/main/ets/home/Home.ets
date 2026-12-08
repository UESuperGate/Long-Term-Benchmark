/*
 * ArkTS port of features/home/impl (HomePresenter, RoomListPresenter, CurrentUserWithNeighborsBuilder)
 * from Element X Android v26.09.4.
 */
import { Announcement, AnnouncementService } from '../announcement/Announcement';
import { DirectLogoutPresenter, DirectLogoutState } from '../logout/Logout';
import {
  MatrixClient, MatrixUser, RecoveryState, SessionData, SessionId, SessionStore
} from '../matrix/MatrixApi';

export class CurrentUserWithNeighborsBuilder {
  build(matrixUser: MatrixUser, sessions: SessionData[]): MatrixUser[] {
    const sorted = sessions.slice().sort((a: SessionData, b: SessionData) => a.position - b.position);
    const sessionList: MatrixUser[] = sorted.map((s: SessionData) =>
      s.userId === matrixUser.userId ? matrixUser : s.toMatrixUserBase()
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
  NewNotificationSound = 'NewNotificationSound'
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

  constructor(
    contentType: RoomListContentType,
    securityBannerState: SecurityBannerState,
    activeBanner: RoomListBanner | null,
    showNewNotificationSoundBanner: boolean
  ) {
    this.contentType = contentType;
    this.securityBannerState = securityBannerState;
    this.activeBanner = activeBanner;
    this.showNewNotificationSoundBanner = showNewNotificationSoundBanner;
  }
}

export class RoomListPresenter {
  private client: MatrixClient;
  private announcementService: AnnouncementService;
  private securityBannerDismissed: boolean = false;
  state: RoomListState;

  constructor(client: MatrixClient, announcementService: AnnouncementService) {
    this.client = client;
    this.announcementService = announcementService;
    this.state = this.computeState();
    this.announcementService.addListener(() => this.refresh());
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

  private computeState(): RoomListState {
    const securityBanner = this.computeSecurityBanner();
    const announcements = this.announcementService.announcementsToShow();
    const showNewSound = announcements.includes(Announcement.NewNotificationSound);
    const rooms = this.client.rooms();
    if (rooms.length === 0) {
      let emptyBanner: RoomListBanner | null = null;
      if (securityBanner === SecurityBannerState.SetUpRecovery) {
        emptyBanner = RoomListBanner.SetUpRecovery;
      } else if (securityBanner === SecurityBannerState.RecoveryKeyConfirmation) {
        emptyBanner = RoomListBanner.RecoveryKeyConfirmation;
      }
      return new RoomListState(RoomListContentType.Empty, securityBanner, emptyBanner, showNewSound);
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
    }
    return new RoomListState(RoomListContentType.Rooms, securityBanner, activeBanner, showNewSound);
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
  roomListState: RoomListState;
  directLogoutState: DirectLogoutState;

  constructor(
    currentUserAndNeighbors: MatrixUser[],
    totalUnreadCount: number,
    roomListState: RoomListState,
    directLogoutState: DirectLogoutState
  ) {
    this.currentUserAndNeighbors = currentUserAndNeighbors;
    this.totalUnreadCount = totalUnreadCount;
    this.roomListState = roomListState;
    this.directLogoutState = directLogoutState;
  }
}

export class HomePresenter {
  private client: MatrixClient;
  private sessionStore: SessionStore;
  private announcementService: AnnouncementService;
  private builder: CurrentUserWithNeighborsBuilder = new CurrentUserWithNeighborsBuilder();
  roomListPresenter: RoomListPresenter;
  directLogoutPresenter: DirectLogoutPresenter;
  state: HomeState;

  constructor(
    client: MatrixClient,
    sessionStore: SessionStore,
    announcementService: AnnouncementService
  ) {
    this.client = client;
    this.sessionStore = sessionStore;
    this.announcementService = announcementService;
    this.roomListPresenter = new RoomListPresenter(client, announcementService);
    this.directLogoutPresenter = new DirectLogoutPresenter(client);
    this.state = this.computeState();
    this.sessionStore.addSessionsListener(() => this.refresh());
    this.client.addProfileListener(() => this.refresh());
    this.client.addUnreadCountListener(() => this.refresh());
    this.announcementService.addListener(() => this.refresh());
  }

  refresh(): void {
    this.roomListPresenter.refresh();
    this.directLogoutPresenter.refresh();
    this.state = this.computeState();
  }

  switchToAccount(sessionId: SessionId): void {
    this.sessionStore.setLatestSession(sessionId);
  }

  onAvatarPagerSettled(page: number): void {
    const neighbors = this.state.currentUserAndNeighbors;
    if (page >= 0 && page < neighbors.length) {
      this.switchToAccount(neighbors[page].userId);
    }
  }

  private computeState(): HomeState {
    const neighbors = this.builder.build(this.client.userProfile(), this.sessionStore.getAllSessions());
    return new HomeState(neighbors, this.client.totalUnreadCount(), this.roomListPresenter.state,
      this.directLogoutPresenter.state);
  }
}
