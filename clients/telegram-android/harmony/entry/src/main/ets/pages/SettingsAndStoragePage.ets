import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { TelegramClientFacade } from '../core/TelegramClientFacade';
import { TelegramPreferencesStore } from '../platform/TelegramPreferencesStore';

@Entry
@Component
struct SettingsAndStoragePage {
  private facade: TelegramClientFacade = new TelegramClientFacade();
  @State cacheExcDays: number = -1;
  @State autoDeleteDays: number = 0;
  @State liteEnabled: boolean = false;
  @State galExc: boolean = false;
  @State autoArch: boolean = false;
  @State wpId: string = 'default';
  @State ringtoneStatus: string = 'Default';
  @State proxyStatus: string = 'Default';
  @State downloadsStatus: string = 'Idle';

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    this.facade = new TelegramClientFacade(new TelegramPreferencesStore(ctx.filesDir));
    this.syncState();
  }

  private syncState(): void {
    const ce = this.facade.cacheByChats.exceptions.get('c1');
    this.cacheExcDays = ce !== undefined ? ce : -1;
    this.autoDeleteDays = this.facade.notifications.globalAutoDeleteDays;
    this.liteEnabled = this.facade.liteMode.masterEnabled;
    this.galExc = this.facade.files.galleryExceptions.get('g1') === true;
    this.autoArch = this.facade.foldersAndArchive.autoArchiveNonContacts;
    const wp = this.facade.foldersAndArchive.chatWallpapers.get('c1');
    this.wpId = wp !== undefined ? wp : 'default';
    if (this.facade.notifications.assignedRingtoneId === 'r2') {
      this.ringtoneStatus = 'Ringtone: Ping · $4.99';
    }
    const dl = this.facade.files.downloads;
    if (dl.length > 0 && dl[0].status === 'completed') {
      this.downloadsStatus = `${dl.length} completed · @durov`;
    }
  }

  @Builder
  private SectionTitle(title: string) {
    Text(title)
      .fontSize(13)
      .fontWeight(FontWeight.Medium)
      .fontColor('#517DA2')
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 6 })
  }

  build() {
    Column() {
      // Settings ActionBar
      Row({ space: 12 }) {
        Text('←')
          .id('tg-settings-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.facade.messages.popRoute();
            router.back();
          })
        Text('Settings')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .layoutWeight(1)
      }
      .width('100%')
      .height(56)
      .padding({ left: 10, right: 14 })
      .backgroundColor('#517DA2')

      Scroll() {
        Column() {
          this.SectionTitle('Data and Storage')
          Column() {
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Cache Exception').fontSize(15).fontColor('#1A1A1A')
                Text('Keep media for chat c1 before cleanup').fontSize(12).fontColor('#7A828A')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.cacheExcDays > 0 ? `${this.cacheExcDays} days` : 'Default')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3390EC')
            }
            .id('tg-set-cache-exc')
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .onClick(() => {
              this.facade.cacheByChats.setException('c1', 30);
              this.syncState();
            })

            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Save to Gallery').fontSize(15).fontColor('#1A1A1A')
                Text(this.galExc ? 'Exceptions: On (group g1)' : 'Exceptions: Off').fontSize(12).fontColor('#7A828A')
              }
              .id('tg-set-gallery-exc')
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.facade.files.setGalleryException('g1', !this.galExc);
                this.syncState();
              })

              Toggle({ type: ToggleType.Switch, isOn: this.galExc })
                .selectedColor('#3390EC')
                .onChange((isOn: boolean) => {
                  this.facade.files.setGalleryException('g1', isOn);
                  this.syncState();
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .backgroundColor('#FFFFFF')
          }

          this.SectionTitle('Privacy and Security')
          Column() {
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Auto-Delete Messages').fontSize(15).fontColor('#1A1A1A')
                Text('Automatically delete new messages globally').fontSize(12).fontColor('#7A828A')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.autoDeleteDays > 0 ? `${this.autoDeleteDays} days` : 'Off')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3390EC')
            }
            .id('tg-set-autodel')
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .onClick(() => {
              this.facade.notifications.setGlobalAutoDelete(7, true);
              this.syncState();
            })

            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Archive Non-Contacts').fontSize(15).fontColor('#1A1A1A')
                Text(this.autoArch ? 'Auto-archive: On' : 'Auto-archive: Off').fontSize(12).fontColor('#7A828A')
              }
              .id('tg-set-auto-archive')
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.facade.foldersAndArchive.setArchiveSettings(!this.autoArch, true);
                this.syncState();
              })

              Toggle({ type: ToggleType.Switch, isOn: this.autoArch })
                .selectedColor('#3390EC')
                .onChange((isOn: boolean) => {
                  this.facade.foldersAndArchive.setArchiveSettings(isOn, true);
                  this.syncState();
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .backgroundColor('#FFFFFF')
          }

          this.SectionTitle('Power Saving & Appearance')
          Column() {
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Lite Mode').fontSize(15).fontColor('#1A1A1A')
                Text(this.liteEnabled ? 'Power saving: On' : 'Power saving: Off').fontSize(12).fontColor('#7A828A')
              }
              .id('tg-set-lite-mode')
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.facade.liteMode.toggleMaster(!this.liteEnabled);
                this.syncState();
              })

              Toggle({ type: ToggleType.Switch, isOn: this.liteEnabled })
                .selectedColor('#3390EC')
                .onChange((isOn: boolean) => {
                  this.facade.liteMode.toggleMaster(isOn);
                  this.syncState();
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .backgroundColor('#FFFFFF')

            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Chat Wallpaper').fontSize(15).fontColor('#1A1A1A')
                Text('Custom background theme for chats').fontSize(12).fontColor('#7A828A')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.wpId === 'wp_sunset' ? 'Sunset' : 'Classic')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3390EC')
            }
            .id('tg-set-wallpaper')
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .onClick(() => {
              this.facade.foldersAndArchive.setChatWallpaper('c1', 'wp_sunset', true);
              this.syncState();
            })

            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Premium & Ringtones').fontSize(15).fontColor('#1A1A1A')
                Text('Upload custom alert sound & load catalog').fontSize(12).fontColor('#7A828A')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.ringtoneStatus)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3390EC')
            }
            .id('tg-set-billing-ringtone')
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .onClick(() => {
              const catOk = this.facade.notifications.loadBillingProducts([{ id: 'prem_1m', title: '1 Month', priceLabel: '$4.99' }]);
              const rtOk = this.facade.notifications.uploadRingtone({ id: 'r2', title: 'Ping', durationSec: 2, sizeBytes: 512 });
              if (catOk && rtOk) {
                this.ringtoneStatus = 'Ringtone: Ping · $4.99';
              }
              this.syncState();
            })

            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Proxy Rotation & Auth').fontSize(15).fontColor('#1A1A1A')
                Text('Failover proxy & auth token storage').fontSize(12).fontColor('#7A828A')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.proxyStatus)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3390EC')
            }
            .id('tg-set-proxy-rotation')
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .onClick(() => {
              this.facade.account.connections.proxies = [
                { host: 'p1', port: 443, healthy: false, pingMs: 999 },
                { host: 'p2', port: 443, healthy: true, pingMs: 40 },
              ];
              this.facade.account.connections.activeProxyIndex = 0;
              this.facade.account.connections.setProxyRotationEnabled(true);
              const active = this.facade.account.connections.rotateProxyIfNeeded();
              this.facade.account.storeAuthToken('acc1', 'tok_abc');
              const tok = this.facade.account.readAuthToken('acc1');
              if (active === 'p2' && tok === 'tok_abc') {
                this.proxyStatus = 'Failover: p2 · Token saved';
              }
              this.syncState();
            })

            Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Downloads & Resolver').fontSize(15).fontColor('#1A1A1A')
                Text('Media downloads, @username & VoIP focus').fontSize(12).fontColor('#7A828A')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.downloadsStatus)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3390EC')
            }
            .id('tg-set-downloads-resolver')
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .onClick(() => {
              this.facade.files.updateDownload('d1', 'video.mp4', 'completed');
              const uid = this.facade.messages.resolveUsername('@durov', 'user_1');
              this.facade.foldersAndArchive.setVoipAudioFocus(false);
              if (this.facade.files.downloads.length > 0 && uid === 'user_1') {
                this.downloadsStatus = `${this.facade.files.downloads.length} completed · @durov`;
              }
              this.syncState();
            })
          }
        }
        .width('100%')
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor('#F0F2F5')
    }
    .width('100%')
    .height('100%')
  }
}
