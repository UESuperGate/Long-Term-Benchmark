import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { TelegramClientFacade } from '../core/TelegramClientFacade';
import { TelegramPreferencesStore } from '../platform/TelegramPreferencesStore';

@Entry
@Component
struct BusinessSuitePage {
  private facade: TelegramClientFacade = new TelegramClientFacade();
  @State open24x7: boolean = false;
  @State linksCount: number = 0;
  @State repliesCount: number = 0;
  @State botName: string = '';
  @State tagsCount: number = 0;
  @State bday: string = '';

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    this.facade = new TelegramClientFacade(new TelegramPreferencesStore(ctx.filesDir));
    this.syncState();
  }

  private syncState(): void {
    this.open24x7 = this.facade.business.open24x7;
    this.linksCount = this.facade.business.businessLinks.length;
    this.repliesCount = this.facade.business.quickReplies.length;
    this.botName = this.facade.business.connectedBotUsername;
    this.tagsCount = this.facade.hashtagAndFactCheck.hashtagResults.length;
    this.bday = this.facade.hashtagAndFactCheck.birthdayText;
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        Text('←')
          .id('tg-business-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.facade.messages.popRoute();
            router.back();
          })
        Text('Telegram Business')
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
          // Business Hero Card
          Column({ space: 4 }) {
            Text('Manage your business presence')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
            Text('Set opening hours, quick replies, chatbots, and global hashtag discovery.')
              .fontSize(13)
              .fontColor('#6D757E')
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .alignItems(HorizontalAlign.Start)
          .margin({ bottom: 10 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Opening Hours').fontSize(15).fontColor('#1A1A1A')
              Text('America/New_York schedule').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.open24x7 ? 'Open 24/7' : 'Not set').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-biz-hours')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.business.saveOpeningHours('America/New_York', true, true);
            this.syncState();
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Chat Links').fontSize(15).fontColor('#1A1A1A')
              Text('Shareable direct links to start a chat').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.linksCount > 0 ? 't.me/m/support' : 'None').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-biz-links')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.business.createBusinessLink('support', 'Hello!');
            this.syncState();
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Quick Replies').fontSize(15).fontColor('#1A1A1A')
              Text('Shortcuts for common answers').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.repliesCount > 0 ? '/hello' : 'None').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-biz-replies')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.business.saveQuickReply('hello', 'Welcome!');
            this.syncState();
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Chatbots').fontSize(15).fontColor('#1A1A1A')
              Text('Automate replies with a connected bot').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.botName.length > 0 ? this.botName : 'None').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-biz-bot')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.business.connectChatbot('@biz_bot', true, true);
            this.syncState();
          })

          Text('Profile & Discovery')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#517DA2')
            .width('100%')
            .padding({ left: 16, right: 16, top: 14, bottom: 6 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Birthday').fontSize(15).fontColor('#1A1A1A')
              Text('Shown on your Telegram profile').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.bday.length > 0 ? this.bday : 'Not set').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-biz-birthday')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.hashtagAndFactCheck.setBirthday('1998-05-12');
            this.syncState();
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Search #news').fontSize(15).fontColor('#1A1A1A')
              Text('Browse public posts across channels').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.tagsCount > 0 ? `${this.tagsCount} posts` : 'Tap to search').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-biz-hashtags')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.hashtagAndFactCheck.searchHashtag('#news', ['m1', 'm2']);
            this.syncState();
          })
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
