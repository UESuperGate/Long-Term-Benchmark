import { common } from '@kit.AbilityKit';
import { AppRootOwner } from '../benchmark/AppRootOwner';

class AvatarPageItem {
  page: number = 0;
  userId: string = '';
  label: string = '';
}

class OtherSessionItem {
  userId: string = '';
  label: string = '';
}

/** Screen entry for Element X final (v26.10.1): renders interactive UI controls bound to AppRootOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State topTarget: string = 'SplashScreen';
  @State latestSessionLabel: string = 'none';
  @State homeSummary: string = '';
  @State showMultiAccountAnnouncement: boolean = false;
  @State avatarPages: AvatarPageItem[] = [];
  @State activeBanner: string = '';
  @State isMultiAccountEnabled: boolean = false;
  @State isOtherAccountsExpanded: boolean = false;
  @State otherSessions: OtherSessionItem[] = [];
  @State logoutUserLabel: string = '';
  @State logoutIsLastDevice: boolean = false;
  @State idConfirmSummary: string = '';

  private owner: AppRootOwner | null = null;

  aboutToAppear(): void {
    const owner = new AppRootOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'appStarted' };
      owner.dispatch(initialEvent).then(() => {
        this.syncFromOwner('preview');
      });
    } else {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  private syncFromOwner(step: string): void {
    if (this.owner === null) {
      return;
    }
    const text = JSON.stringify(this.owner.snapshot());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
    this.parseSummary(text);
  }

  private shortHandle(userId: string): string {
    const withoutAt = userId.startsWith('@') ? userId.substring(1) : userId;
    const colon = withoutAt.indexOf(':');
    return colon >= 0 ? withoutAt.substring(0, colon) : withoutAt;
  }

  private formatStatus(raw: Object | null | undefined): string {
    if (raw === null || raw === undefined) {
      return '';
    }
    const obj = raw as Record<string, Object | null>;
    const emoji = typeof obj['emoji'] === 'string' ? (obj['emoji'] as string) : '';
    const txt = typeof obj['text'] === 'string' ? (obj['text'] as string) : '';
    return [emoji, txt].filter((s: string) => s.length > 0).join(' ');
  }

  private bannerTitle(banner: string): string {
    if (banner === 'SetUpRecovery') {
      return 'Set up recovery';
    }
    if (banner === 'RecoveryKeyConfirmation') {
      return 'Confirm recovery key';
    }
    if (banner === 'FullScreenIntentPermission') {
      return 'Full-screen intent permission';
    }
    if (banner === 'BatteryOptimization') {
      return 'Battery optimization';
    }
    if (banner === 'NewNotificationSound') {
      return 'New notification sound';
    }
    if (banner === 'SwipeAvatar') {
      return 'Swipe avatar to switch account';
    }
    return banner;
  }

  private bannerControlId(banner: string): string {
    if (banner === 'SetUpRecovery' || banner === 'RecoveryKeyConfirmation') {
      return 'room_list_dismiss_banner';
    }
    if (banner === 'FullScreenIntentPermission') {
      return 'room_list_dismiss_full_screen_intent_banner';
    }
    if (banner === 'BatteryOptimization') {
      return 'room_list_dismiss_battery_optimization_banner';
    }
    if (banner === 'NewNotificationSound') {
      return 'room_list_dismiss_new_notification_sound_banner';
    }
    if (banner === 'SwipeAvatar') {
      return 'home_dismiss_swipe_avatar_banner';
    }
    return '';
  }

  private bannerEventName(banner: string): string {
    if (banner === 'SetUpRecovery' || banner === 'RecoveryKeyConfirmation') {
      return 'roomListDismissBanner';
    }
    if (banner === 'FullScreenIntentPermission') {
      return 'roomListDismissFullScreenIntentBanner';
    }
    if (banner === 'BatteryOptimization') {
      return 'roomListDismissBatteryOptimizationBanner';
    }
    if (banner === 'NewNotificationSound') {
      return 'roomListDismissNewNotificationSoundBanner';
    }
    if (banner === 'SwipeAvatar') {
      return 'homeDismissSwipeAvatarBanner';
    }
    return '';
  }

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      const backstack = Array.isArray(snap['backstack']) ? (snap['backstack'] as Record<string, Object | null>[]) : [];
      this.topTarget = backstack.length > 0
        ? String(backstack[backstack.length - 1]['target'] ?? 'SplashScreen')
        : 'SplashScreen';
      const latest = snap['latestSessionId'];
      this.latestSessionLabel = typeof latest === 'string' && latest.length > 0 ? latest : 'none';

      const home = snap['home'] as Record<string, Object | null> | null;
      const roomList = snap['roomList'] as Record<string, Object | null> | null;
      if (home !== null && home !== undefined) {
        this.showMultiAccountAnnouncement = home['showMultiAccountAnnouncement'] === true;
        const neighbors = Array.isArray(home['currentUserAndNeighbors'])
          ? (home['currentUserAndNeighbors'] as string[])
          : [];
        const pages: AvatarPageItem[] = [];
        for (let i = 0; i < neighbors.length; i++) {
          const item = new AvatarPageItem();
          item.page = i;
          item.userId = neighbors[i];
          const short = this.shortHandle(neighbors[i]);
          if (neighbors.length === 1) {
            item.label = short;
          } else if (i === 0) {
            item.label = `‹ ${short}`;
          } else if (i === neighbors.length - 1) {
            item.label = `${short} ›`;
          } else {
            item.label = short;
          }
          pages.push(item);
        }
        this.avatarPages = pages;
        const unread = typeof home['totalUnreadCount'] === 'number' ? (home['totalUnreadCount'] as number) : 0;
        const contentType = roomList !== null && roomList !== undefined && typeof roomList['contentType'] === 'string'
          ? (roomList['contentType'] as string)
          : 'Rooms';
        this.homeSummary = `Home (${this.latestSessionLabel}) · ${contentType} · unread=${unread}`;
      } else {
        this.showMultiAccountAnnouncement = false;
        this.avatarPages = [];
        this.homeSummary = '';
      }

      if (roomList !== null && roomList !== undefined && typeof roomList['banner'] === 'string') {
        this.activeBanner = roomList['banner'] as string;
      } else {
        this.activeBanner = '';
      }

      const prefs = snap['preferences'] as Record<string, Object | null> | null;
      if (prefs !== null && prefs !== undefined) {
        this.isMultiAccountEnabled = prefs['isMultiAccountEnabled'] === true;
        this.isOtherAccountsExpanded = prefs['isOtherAccountsSectionExpanded'] === true;
        const rawOthers = Array.isArray(prefs['otherSessions'])
          ? (prefs['otherSessions'] as Record<string, Object | null>[])
          : [];
        const rows: OtherSessionItem[] = [];
        for (let i = 0; i < rawOthers.length; i++) {
          const u = rawOthers[i];
          const uid = String(u['userId'] ?? '');
          const dname = typeof u['displayName'] === 'string' ? (u['displayName'] as string) : uid;
          const st = this.formatStatus(u['displayedStatus']);
          const unread = typeof u['unreadCount'] === 'number' ? (u['unreadCount'] as number) : 0;
          const hasThumb = typeof u['avatarThumbnail'] === 'string' && (u['avatarThumbnail'] as string).length > 0;
          const item = new OtherSessionItem();
          item.userId = uid;
          item.label = `${dname} (${uid})${st.length > 0 ? ` [${st}]` : ''}${unread > 0 ? ` (${unread})` : ''}${hasThumb ? ' [avatar]' : ''}`;
          rows.push(item);
        }
        this.otherSessions = rows;
      } else {
        this.isMultiAccountEnabled = false;
        this.isOtherAccountsExpanded = false;
        this.otherSessions = [];
      }

      const logout = snap['logout'] as Record<string, Object | null> | null;
      if (logout !== null && logout !== undefined) {
        this.logoutIsLastDevice = logout['isLastDevice'] === true;
        const cur = logout['currentUser'] as Record<string, Object | null> | null;
        if (cur !== null && cur !== undefined) {
          const uid = String(cur['userId'] ?? '');
          const dname = typeof cur['displayName'] === 'string' ? (cur['displayName'] as string) : uid;
          this.logoutUserLabel = `Account: ${dname} (${uid})`;
        } else {
          this.logoutUserLabel = '';
        }
      } else {
        this.logoutIsLastDevice = false;
        this.logoutUserLabel = '';
      }

      const idConfirm = snap['identityConfirmation'] as Record<string, Object | null> | null;
      if (idConfirm !== null && idConfirm !== undefined) {
        const cur = idConfirm['currentUser'] as Record<string, Object | null> | null;
        const uid = cur !== null && cur !== undefined ? String(cur['userId'] ?? '') : '';
        const dname = cur !== null && cur !== undefined && typeof cur['displayName'] === 'string'
          ? (cur['displayName'] as string)
          : uid;
        const avatar = cur !== null && cur !== undefined && typeof cur['avatarUrl'] === 'string'
          ? (cur['avatarUrl'] as string)
          : '';
        this.idConfirmSummary = `Identity Confirmation · ${dname} (${uid})${avatar.length > 0 ? ` [${avatar}]` : ''}`;
      } else {
        this.idConfirmSummary = '';
      }
    } catch (_e) {
    }
  }

  private dispatchUi(event: Record<string, Object>, label: string): void {
    if (this.owner === null) {
      return;
    }
    this.owner.dispatch(event).then(() => {
      this.syncFromOwner(label);
    });
  }

  build() {
    Column({ space: 8 }) {
      Text('Element X announcements (v26.10.1)').fontSize(17).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(12).fontColor('#3366CC')
      Text(`Screen: ${this.topTarget} · Active: ${this.latestSessionLabel}`)
        .fontSize(12)
        .width('100%')
        .padding(8)
        .backgroundColor('#EEF2F7')

      Scroll() {
        Column({ space: 8 }) {
          if (this.topTarget === 'LoggedInFlow') {
            Row({ space: 6 }) {
              Button('+ Add')
                .id('home_open_add_account')
                .layoutWeight(1)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'openAddAccount' };
                  this.dispatchUi(ev, 'ui: openAddAccount');
                })
              Button('Settings')
                .id('home_open_settings')
                .layoutWeight(1)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'openSettings' };
                  this.dispatchUi(ev, 'ui: openSettings');
                })
              Button('Verify')
                .id('home_open_identity_confirmation')
                .layoutWeight(1)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'openIdentityConfirmation' };
                  this.dispatchUi(ev, 'ui: openIdentityConfirmation');
                })
            }.width('100%')

            if (this.avatarPages.length > 0) {
              Row({ space: 6 }) {
                ForEach(this.avatarPages, (item: AvatarPageItem) => {
                  Button(item.label)
                    .id(`home_avatar_page_${item.page}`)
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = {
                        'name': 'homeSwipeAvatar',
                        'page': item.page,
                      };
                      this.dispatchUi(ev, `ui: homeSwipeAvatar ${item.page}`);
                    })
                }, (item: AvatarPageItem) => `${item.page}:${item.userId}:${item.label}`)
              }.width('100%')
            }

            if (this.homeSummary.length > 0) {
              Text(this.homeSummary).fontSize(13).width('100%')
            }

            if (this.showMultiAccountAnnouncement) {
              Column({ space: 8 }) {
                Text('Introducing Multi-Account').fontSize(15).fontWeight(FontWeight.Medium).width('100%')
                Row({ space: 8 }) {
                  Button('Add account')
                    .id('home_announcement_add_account')
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'homeClickAddAccountFromAnnouncement' };
                      this.dispatchUi(ev, 'ui: homeClickAddAccountFromAnnouncement');
                    })
                  Button('Dismiss')
                    .id('home_announcement_dismiss')
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'homeDismissMultiAccountAnnouncement' };
                      this.dispatchUi(ev, 'ui: homeDismissMultiAccountAnnouncement');
                    })
                }.width('100%')
              }.width('100%').padding(12).backgroundColor('#E8F0FE')
            }

            if (this.activeBanner.length > 0) {
              Column({ space: 6 }) {
                Text(`Banner: ${this.bannerTitle(this.activeBanner)}`).fontSize(13).width('100%')
                if (this.bannerControlId(this.activeBanner).length > 0) {
                  Button('Dismiss')
                    .id(this.bannerControlId(this.activeBanner))
                    .width('100%')
                    .onClick(() => {
                      const evName = this.bannerEventName(this.activeBanner);
                      const ev: Record<string, Object> = { 'name': evName };
                      this.dispatchUi(ev, `ui: ${evName}`);
                    })
                }
              }.width('100%').padding(12).backgroundColor('#FFF8EC')
            }
          } else if (this.topTarget === 'NotLoggedInFlow') {
            Column({ space: 8 }) {
              Text('Confirm Account Provider').fontSize(15).fontWeight(FontWeight.Medium).width('100%')
              Button('Back / Cancel')
                .id('login_cancel_btn')
                .width('100%')
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'loginCancel' };
                  this.dispatchUi(ev, 'ui: loginCancel');
                })
            }.width('100%').padding(12).backgroundColor('#F5F8FF')
          } else if (this.topTarget === 'Settings') {
            Column({ space: 8 }) {
              Text(`Settings · ${this.latestSessionLabel}`).fontSize(15).fontWeight(FontWeight.Medium).width('100%')
              if (this.isMultiAccountEnabled) {
                Button(this.isOtherAccountsExpanded ? 'Other accounts ▲' : 'Other accounts ▼')
                  .id('settings_toggle_other_accounts')
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'settingsToggleOtherAccountsExpanded' };
                    this.dispatchUi(ev, 'ui: settingsToggleOtherAccountsExpanded');
                  })
                if (this.isOtherAccountsExpanded) {
                  ForEach(this.otherSessions, (item: OtherSessionItem) => {
                    Button(item.label)
                      .id(`settings_account_row_${item.userId}`)
                      .width('100%')
                      .onClick(() => {
                        const ev: Record<string, Object> = {
                          'name': 'settingsSwitchToSession',
                          'sessionId': item.userId,
                        };
                        this.dispatchUi(ev, `ui: settingsSwitchToSession ${item.userId}`);
                      })
                  }, (item: OtherSessionItem) => `${item.userId}:${item.label}`)
                }
              }
              Button('Sign out')
                .id('settings_sign_out_btn')
                .width('100%')
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'settingsSignOutClick' };
                  this.dispatchUi(ev, 'ui: settingsSignOutClick');
                })
            }.width('100%').padding(12).backgroundColor('#F5F8FF')
          } else if (this.topTarget === 'Logout') {
            Column({ space: 8 }) {
              Text(`Sign out · isLastDevice=${this.logoutIsLastDevice}`).fontSize(15).width('100%')
              if (this.logoutUserLabel.length > 0) {
                Text(this.logoutUserLabel).fontSize(13).width('100%')
              }
              Row({ space: 8 }) {
                Button('Cancel')
                  .id('logout_cancel_btn')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'logoutCancel' };
                    this.dispatchUi(ev, 'ui: logoutCancel');
                  })
                Button('Sign out')
                  .id('logout_confirm_btn')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'logoutConfirm' };
                    this.dispatchUi(ev, 'ui: logoutConfirm');
                  })
              }.width('100%')
            }.width('100%').padding(12).backgroundColor('#FFF2F2')
          } else if (this.topTarget === 'IdentityConfirmation') {
            Column({ space: 8 }) {
              Text(this.idConfirmSummary).fontSize(14).width('100%')
            }.width('100%').padding(12).backgroundColor('#F0F7F4')
          } else {
            Text(`State: ${this.topTarget}`).fontSize(14).width('100%')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(14)
  }
}
