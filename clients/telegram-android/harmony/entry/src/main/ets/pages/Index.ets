import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { TelegramClientFacade } from '../core/TelegramClientFacade';
import { TelegramPreferencesStore } from '../platform/TelegramPreferencesStore';
import { TelegramRdbDatabase } from '../platform/TelegramRdbDatabase';
import { TelegramNativeBridge } from '../platform/TelegramNativeBridge';

@Entry
@Component
struct Index {
  private facade: TelegramClientFacade = new TelegramClientFacade();
  private rdb: TelegramRdbDatabase = new TelegramRdbDatabase();

  @State showDrawer: boolean = false;
  @State activeTab: string = 'All Chats';
  @State foldersCount: number = 0;
  @State authStatus: string = 'pending';
  @State autoArchive: boolean = false;
  @State topicsCount: number = 0;
  @State savedWorkCount: number = 0;
  @State boostLevel: number = 0;
  @State postStars: number = 0;
  @State starsBalance: number = 0;
  @State collapsedTabsCount: number = 0;
  @State birthdayText: string = '';
  @State nativeStatus: string = 'Checking NAPI...';

  aboutToAppear(): void {
    this.reloadFacade();
  }

  onPageShow(): void {
    this.reloadFacade();
  }

  onBackPress(): boolean {
    if (this.showDrawer) {
      this.showDrawer = false;
      return true;
    }
    return false;
  }

  private reloadFacade(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    const store = new TelegramPreferencesStore(ctx.filesDir);
    this.facade = new TelegramClientFacade(store);
    this.rdb.init(ctx);
    const nativeCheck = TelegramNativeBridge.runSelfCheck();
    this.nativeStatus = nativeCheck.summary;
    this.foldersCount = this.facade.foldersAndArchive.folders.length;
    this.autoArchive = this.facade.foldersAndArchive.autoArchiveNonContacts;
    this.topicsCount = this.facade.topics.topics.length;
    this.savedWorkCount = this.facade.savedMessages.filterByTag('work').length;
    this.boostLevel = this.facade.boosts.boostLevel('ch_main');
    this.postStars = this.facade.stars.postStarCount;
    this.starsBalance = this.facade.stars.starsBalance;
    this.collapsedTabsCount = this.facade.browserTabs.collapsedTabs.length;
    this.birthdayText = this.facade.hashtagAndFactCheck.birthdayText;
    const savedAuth = this.facade.account.storage.getString('ui', 'auth_status');
    this.authStatus = savedAuth !== null ? savedAuth : 'pending';
  }

  private navigateTo(pageName: string): void {
    this.showDrawer = false;
    this.facade.messages.pushRoute(pageName);
    router.pushUrl({ url: `pages/${pageName}` });
  }

  @Builder
  private StoryCircle(label: string, initials: string, ringColor: string, bgColor: string) {
    Column({ space: 4 }) {
      Stack() {
        Column()
          .width(50)
          .height(50)
          .borderRadius(25)
          .border({ width: 2, color: ringColor })
        Text(initials)
          .width(42)
          .height(42)
          .borderRadius(21)
          .backgroundColor(bgColor)
          .fontColor('#FFFFFF')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .textAlign(TextAlign.Center)
      }
      .width(50)
      .height(50)

      Text(label)
        .fontSize(11)
        .fontColor('#333333')
        .maxLines(1)
    }
    .width(64)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private DialogRow(
    idKey: string,
    initials: string,
    avatarColor: string,
    title: string,
    preview: string,
    timeText: string,
    badgeText: string,
    onTap: () => void
  ) {
    Row({ space: 12 }) {
      Text(initials)
        .width(48)
        .height(48)
        .borderRadius(24)
        .backgroundColor(avatarColor)
        .fontColor('#FFFFFF')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .textAlign(TextAlign.Center)

      Column({ space: 4 }) {
        Row() {
          Text(title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1A1A1A')
            .layoutWeight(1)
            .maxLines(1)
          Text(timeText)
            .fontSize(12)
            .fontColor('#8E959E')
        }
        .width('100%')

        Row() {
          Text(preview)
            .fontSize(14)
            .fontColor('#6D757E')
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (badgeText.length > 0) {
            Text(badgeText)
              .fontSize(11)
              .fontColor('#FFFFFF')
              .backgroundColor('#517DA2')
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(10)
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .id(idKey)
    .width('100%')
    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .backgroundColor('#FFFFFF')
    .onClick(onTap)
  }

  @Builder
  private DrawerItem(idKey: string, iconText: string, label: string, trailing: string, onTap: () => void) {
    Row({ space: 16 }) {
      Text(iconText)
        .width(24)
        .fontSize(16)
        .fontColor('#6D757E')
        .textAlign(TextAlign.Center)
      Text(label)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#222222')
        .layoutWeight(1)
      if (trailing.length > 0) {
        Text(trailing)
          .fontSize(12)
          .fontColor('#517DA2')
          .fontWeight(FontWeight.Medium)
      }
    }
    .id(idKey)
    .width('100%')
    .height(48)
    .padding({ left: 18, right: 16 })
    .onClick(onTap)
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        // Android Telegram DialogsActivity ActionBar
        Row({ space: 14 }) {
          Text('☰')
            .id('tg-drawer-btn')
            .fontSize(22)
            .fontColor('#FFFFFF')
            .width(36)
            .height(36)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.showDrawer = true;
            })

          Text('Telegram')
            .id('tg-home-title')
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .layoutWeight(1)

          if (this.foldersCount === 0) {
            Text('Join Work')
              .id('tg-join-work-btn')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor('#3F6789')
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(14)
              .onClick(() => {
                this.facade.foldersAndArchive.joinSharedFolder('work', 'Work', ['c1', 'c2'], true);
                this.foldersCount = this.facade.foldersAndArchive.folders.length;
                this.activeTab = 'Work';
              })
          }

          Text('🔍')
            .fontSize(18)
            .fontColor('#FFFFFF')
            .padding({ right: 4 })
        }
        .width('100%')
        .height(56)
        .padding({ left: 10, right: 12 })
        .backgroundColor('#517DA2')

        // Folder Tabs Strip
        Row({ space: 18 }) {
          Column({ space: 6 }) {
            Text('All Chats')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.activeTab === 'All Chats' ? '#FFFFFF' : '#CBE0F2')
            Divider()
              .width(56)
              .strokeWidth(3)
              .color(this.activeTab === 'All Chats' ? '#FFFFFF' : '#517DA2')
          }
          .onClick(() => {
            this.activeTab = 'All Chats';
          })

          if (this.foldersCount > 0) {
            Column({ space: 6 }) {
              Text('Work')
                .id('tg-tab-work')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.activeTab === 'Work' ? '#FFFFFF' : '#CBE0F2')
              Divider()
                .width(40)
                .strokeWidth(3)
                .color(this.activeTab === 'Work' ? '#FFFFFF' : '#517DA2')
            }
            .onClick(() => {
              this.activeTab = 'Work';
            })
          }
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 6 })
        .backgroundColor('#517DA2')

        // Conditional Unconfirmed Login Alert Banner
        if (this.authStatus !== 'confirmed') {
          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('New login · Pixel 8, Berlin')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1C3D5A')
              Text('Confirm if this was your device')
                .fontSize(12)
                .fontColor('#4D6B84')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button("Yes, it's me")
              .id('tg-confirm-auth-btn')
              .height(30)
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#3390EC')
              .onClick(() => {
                this.facade.account.connections.queueUnconfirmedAuth({
                  hash: 'h1',
                  device: 'Pixel 8',
                  location: 'Berlin',
                  expiresAtMs: 9999999
                });
                if (this.facade.account.connections.resolveUnconfirmedAuth('h1', true)) {
                  this.authStatus = 'confirmed';
                  this.facade.account.storage.putString('ui', 'auth_status', 'confirmed');
                }
              })
          }
          .id('tg-auth-banner')
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor('#E7F2FA')
        }

        // Stories Strip
        Row({ space: 12 }) {
          this.StoryCircle('My Story', '+', '#3390EC', '#5CA8E6')
          this.StoryCircle('Telegram', 'TG', '#2EAE5D', '#3390EC')
          this.StoryCircle('Design', 'DS', '#9B59B6', '#7B68EE')
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor('#FFFFFF')

        Divider().color('#E8ECEF').strokeWidth(1)

        // Dialogs List
        List() {
          ListItem() {
            this.DialogRow(
              'tg-row-archived',
              'AR',
              '#8E99A4',
              'Archived Chats',
              this.autoArchive ? 'Auto-archive non-contacts enabled' : 'Tap Settings to manage archive rules',
              '',
              this.autoArchive ? 'Auto' : '',
              () => {
                this.navigateTo('SettingsAndStoragePage');
              }
            )
          }

          ListItem() {
            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 74 })
          }

          ListItem() {
            this.DialogRow(
              'tg-row-dev-forum',
              'TD',
              '#4D96FF',
              'Telegram Dev Forum',
              this.topicsCount > 0 ? `Release Notes · ${this.topicsCount} topic(s)` : 'General · Hola equipo',
              '10:04',
              this.topicsCount > 0 ? `${this.topicsCount}` : '2',
              () => {
                this.navigateTo('ChatTimelinePage');
              }
            )
          }

          ListItem() {
            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 74 })
          }

          ListItem() {
            this.DialogRow(
              'tg-row-saved',
              'SM',
              '#3390EC',
              'Saved Messages',
              this.savedWorkCount > 0 ? `#work (${this.savedWorkCount}) · Cloud notes` : 'Forward messages here to save',
              '09:42',
              this.savedWorkCount > 0 ? '#work' : '',
              () => {
                this.navigateTo('ChatTimelinePage');
              }
            )
          }

          ListItem() {
            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 74 })
          }

          ListItem() {
            this.DialogRow(
              'tg-row-news',
              'TN',
              '#E67E22',
              'Telegram News',
              `Boost Level ${this.boostLevel} · ${this.postStars} ★ reactions`,
              '09:15',
              this.boostLevel > 0 ? `Lv.${this.boostLevel}` : '',
              () => {
                this.navigateTo('StarsAndGiftsPage');
              }
            )
          }

          ListItem() {
            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 74 })
          }

          ListItem() {
            this.DialogRow(
              'tg-row-browser',
              'TB',
              '#27AE60',
              'Telegram Browser & Bots',
              this.collapsedTabsCount > 0 ? `${this.collapsedTabsCount} minimized tab(s)` : 'Open in-app links & mini apps',
              'Yesterday',
              this.collapsedTabsCount > 0 ? `${this.collapsedTabsCount}` : '',
              () => {
                this.navigateTo('InAppBrowserPage');
              }
            )
          }
        }
        .width('100%')
        .layoutWeight(1)
        .backgroundColor('#FFFFFF')
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F0F2F5')

      // Floating Action Button
      if (!this.showDrawer) {
        Button('✎')
          .width(54)
          .height(54)
          .borderRadius(27)
          .fontSize(22)
          .fontColor('#FFFFFF')
          .backgroundColor('#3390EC')
          .margin({ right: 16, bottom: 20 })
          .onClick(() => {
            this.navigateTo('ChatTimelinePage');
          })
      }

      // Slide-over Navigation Drawer
      if (this.showDrawer) {
        Row() {
          Column() {
            // Drawer Blue Header
            Column({ space: 6 }) {
              Text('AL')
                .width(56)
                .height(56)
                .borderRadius(28)
                .backgroundColor('#3B6D96')
                .fontColor('#FFFFFF')
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .textAlign(TextAlign.Center)
                .margin({ bottom: 6 })

              Text('Alexey')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')

              Text(this.birthdayText.length > 0 ? `+1 555-014-8920 · ${this.birthdayText}` : '+1 555-014-8920')
                .fontSize(12)
                .fontColor('#D4E7F7')
            }
            .width('100%')
            .padding({ left: 18, right: 18, top: 28, bottom: 18 })
            .backgroundColor('#5A8FBB')
            .alignItems(HorizontalAlign.Start)

            Column() {
              this.DrawerItem('tg-drawer-saved', '🔖', 'Saved Messages', this.savedWorkCount > 0 ? `${this.savedWorkCount}` : '', () => {
                this.navigateTo('ChatTimelinePage');
              })
              this.DrawerItem('tg-drawer-stars', '★', 'My Stars', `${this.starsBalance}`, () => {
                this.navigateTo('StarsAndGiftsPage');
              })
              this.DrawerItem('tg-drawer-business', '💼', 'Telegram Business', '', () => {
                this.navigateTo('BusinessSuitePage');
              })
              this.DrawerItem('tg-drawer-browser', '🌐', 'In-App Browser', this.collapsedTabsCount > 0 ? `${this.collapsedTabsCount}` : '', () => {
                this.navigateTo('InAppBrowserPage');
              })
              Divider().color('#EFEFEF').strokeWidth(1).margin({ top: 4, bottom: 4 })
              this.DrawerItem('tg-drawer-settings', '⚙', 'Settings', '', () => {
                this.navigateTo('SettingsAndStoragePage');
              })
            }
            .width('100%')
            .layoutWeight(1)
            .padding({ top: 8 })
            .backgroundColor('#FFFFFF')

            // Drawer Footer with NAPI native check
            Text(`Telegram for Harmony v11.4.2 · ${this.nativeStatus}`)
              .id('tg-native-status')
              .fontSize(11)
              .fontColor('#7A828A')
              .width('100%')
              .padding({ left: 18, right: 14, top: 10, bottom: 14 })
              .backgroundColor('#FFFFFF')
          }
          .width('78%')
          .height('100%')
          .backgroundColor('#FFFFFF')

          // Dimmed scrim to close drawer
          Column()
            .id('tg-drawer-scrim')
            .width('22%')
            .height('100%')
            .backgroundColor('#66000000')
            .onClick(() => {
              this.showDrawer = false;
            })
        }
        .width('100%')
        .height('100%')
      }
    }
    .width('100%')
    .height('100%')
  }
}
