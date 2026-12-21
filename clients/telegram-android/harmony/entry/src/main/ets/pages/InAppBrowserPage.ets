import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { TelegramClientFacade } from '../core/TelegramClientFacade';
import { TelegramPreferencesStore } from '../platform/TelegramPreferencesStore';

@Entry
@Component
struct InAppBrowserPage {
  private facade: TelegramClientFacade = new TelegramClientFacade();
  @State bookmarksCount: number = 0;
  @State historyCount: number = 0;
  @State tabsCount: number = 0;
  @State storyLinkOn: boolean = false;
  @State botLocGranted: boolean = false;

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    this.facade = new TelegramClientFacade(new TelegramPreferencesStore(ctx.filesDir));
    this.syncState();
  }

  private syncState(): void {
    this.bookmarksCount = this.facade.browserTabs.bookmarks.length;
    this.historyCount = this.facade.browserTabs.historyUrls.length;
    this.tabsCount = this.facade.browserTabs.collapsedTabs.length;
    this.storyLinkOn = this.facade.storyWidgets.storyLinkUrl.length > 0;
    this.botLocGranted = this.facade.botPermissions.locationGranted.get('bot1') === true;
  }

  build() {
    Column() {
      // Browser Chrome ActionBar
      Row({ space: 10 }) {
        Text('←')
          .id('tg-browser-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.facade.messages.popRoute();
            router.back();
          })

        Text('telegram.org')
          .fontSize(14)
          .fontColor('#1A1A1A')
          .backgroundColor('#EBF2F7')
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(16)
          .layoutWeight(1)

        Text('Minimize')
          .id('tg-browser-minimize-btn')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor('#3F6789')
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(14)
          .onClick(() => {
            this.facade.browserTabs.collapseTab({ id: 'tab1', url: 'https://telegram.org', title: 'TG' });
            this.syncState();
          })
      }
      .width('100%')
      .height(56)
      .padding({ left: 8, right: 12 })
      .backgroundColor('#517DA2')

      Column({ space: 10 }) {
        // Page Preview Card
        Column({ space: 8 }) {
          Text('Telegram Messenger')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1A1A1A')
          Text('Fast. Secure. Powerful. Browse articles and mini apps without leaving your chats.')
            .fontSize(13)
            .fontColor('#555555')

          Row({ space: 12 }) {
            Button(this.bookmarksCount > 0 ? `${this.bookmarksCount} bookmarked` : 'Bookmark Page')
              .id('tg-browser-bookmark-btn')
              .height(34)
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#3390EC')
              .onClick(() => {
                this.facade.browserTabs.visitUrl('https://telegram.org');
                this.facade.browserTabs.addBookmark('https://telegram.org');
                this.syncState();
              })

            Text(`History: ${this.historyCount}`)
              .fontSize(12)
              .fontColor('#6D757E')
          }
        }
        .width('100%')
        .padding(16)
        .backgroundColor('#FFFFFF')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text('Story Link & Weather').fontSize(15).fontColor('#1A1A1A')
            Text('Attach t.me/durov & 22°C widget to story').fontSize(12).fontColor('#7A828A')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          Text(this.storyLinkOn ? 't.me/durov · 22°C' : 'Off').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
        }
        .id('tg-browser-story-widget')
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor('#FFFFFF')
        .onClick(() => {
          this.facade.storyWidgets.attachStoryLink('https://t.me/durov', true);
          this.facade.storyWidgets.attachWeatherWidget(22, false);
          this.syncState();
        })

        Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text('Mini App Permissions').fontSize(15).fontColor('#1A1A1A')
            Text('Location & device sensors for bot1').fontSize(12).fontColor('#7A828A')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          Text(this.botLocGranted ? 'Granted' : 'Ask').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
        }
        .id('tg-browser-bot-perms')
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor('#FFFFFF')
        .onClick(() => {
          this.facade.botPermissions.grantPermissions('bot1', true, true);
          this.syncState();
        })
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor('#F0F2F5')

      // Bottom Minimized Tab Bar
      if (this.tabsCount > 0) {
        Row({ space: 8 }) {
          Text('🌐')
            .fontSize(14)
          Text(`${this.tabsCount} Minimized Tab · TG`)
            .id('tg-browser-tab-pill')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1C3D5A')
            .layoutWeight(1)
          Text('telegram.org')
            .fontSize(12)
            .fontColor('#517DA2')
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 10 })
        .backgroundColor('#E7F2FA')
      }
    }
    .width('100%')
    .height('100%')
  }
}
