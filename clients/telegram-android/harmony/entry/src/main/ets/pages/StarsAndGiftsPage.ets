import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { TelegramClientFacade } from '../core/TelegramClientFacade';
import { TelegramPreferencesStore } from '../platform/TelegramPreferencesStore';

@Entry
@Component
struct StarsAndGiftsPage {
  private facade: TelegramClientFacade = new TelegramClientFacade();
  @State starsBalance: number = 0;
  @State postStars: number = 0;
  @State boostLevel: number = 0;
  @State chColor: number = 0;
  @State giveawaysCount: number = 0;
  @State giftsCount: number = 0;

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    this.facade = new TelegramClientFacade(new TelegramPreferencesStore(ctx.filesDir));
    this.facade.giftsAndVideo.giftCatalog = [
      { id: 'g_star', priceStars: 50, limitedRemaining: 10, visibleOnProfile: true }
    ];
    this.syncState();
  }

  private syncState(): void {
    this.starsBalance = this.facade.stars.starsBalance;
    this.postStars = this.facade.stars.postStarCount;
    this.boostLevel = this.facade.boosts.boostLevel('ch_main');
    const c = this.facade.channelAppearance.channelColors.get('ch_main');
    this.chColor = c !== undefined ? c : 0;
    this.giveawaysCount = this.facade.boosts.activeGiveaways;
    this.giftsCount = this.facade.giftsAndVideo.profileGifts.length;
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        Text('←')
          .id('tg-stars-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.facade.messages.popRoute();
            router.back();
          })
        Text('My Stars & Boosts')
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
          // Warm Gold Balance Card
          Column({ space: 6 }) {
            Text('Your Balance')
              .fontSize(13)
              .fontColor('#8A6116')
            Text(`★ ${this.starsBalance}`)
              .id('tg-stars-balance')
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor('#B87B00')
            Button('Top Up 200 Stars')
              .id('tg-stars-topup-btn')
              .height(34)
              .fontSize(13)
              .fontColor('#FFFFFF')
              .backgroundColor('#E59E1A')
              .margin({ top: 4 })
              .onClick(() => {
                this.facade.stars.loadLedger(200, [{ id: 't1', amount: 200, incoming: true }]);
                this.syncState();
              })
          }
          .width('100%')
          .padding(18)
          .backgroundColor('#FFF7E0')
          .alignItems(HorizontalAlign.Center)
          .margin({ bottom: 10 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Send Star Reaction').fontSize(15).fontColor('#1A1A1A')
              Text('Support Telegram News post with 50 Stars').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(`${this.postStars} ★`).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-stars-react-cell')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.stars.sendStarReaction(50, false, true);
            this.syncState();
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Boost Channel').fontSize(15).fontColor('#1A1A1A')
              Text('Unlock custom appearance for Telegram News').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(`Level ${this.boostLevel}`).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-stars-boost-cell')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.boosts.boostChannel('ch_main');
            this.syncState();
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Channel Accent Color').fontSize(15).fontColor('#1A1A1A')
              Text('Customize channel header & reply tint').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.chColor > 0 ? `Accent #${this.chColor}` : 'Default').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-stars-color-cell')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.channelAppearance.setChannelAppearance('ch_main', 3, 1, true);
            this.syncState();
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 16 })

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('Launch Giveaway').fontSize(15).fontColor('#1A1A1A')
              Text('Distribute Premium gifts for channel boosts').fontSize(12).fontColor('#7A828A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text(this.giveawaysCount > 0 ? `${this.giveawaysCount} active giveaway` : 'Create').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3390EC')
          }
          .id('tg-stars-giveaway-cell')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.facade.boosts.launchGiveaway('ch_main', 2, true);
            this.syncState();
          })

          // Gift Catalog Card
          Row({ space: 12 }) {
            Text('🎁')
              .fontSize(28)
            Column({ space: 2 }) {
              Text('Golden Star Gift')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1A1A1A')
              Text(this.giftsCount > 0 ? `${this.giftsCount} sent · 50 ★` : 'Limited edition · 50 ★')
                .fontSize(12)
                .fontColor('#6D757E')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button('Send Gift')
              .id('tg-stars-gift-btn')
              .height(32)
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#3390EC')
              .onClick(() => {
                this.facade.giftsAndVideo.sendGift('g_star', 150, true);
                this.syncState();
              })
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .margin({ top: 10 })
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
