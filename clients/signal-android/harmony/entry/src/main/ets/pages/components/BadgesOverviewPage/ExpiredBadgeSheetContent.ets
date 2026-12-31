import { Badge } from '../../model/SelectFeaturedBadgePage/Badge';
import { BOOST_BADGE_ID } from '../../model/BadgesOverviewPage/BadgeModel';

@ComponentV2
export struct ExpiredBadgeSheetContent {
  @Param badge: Badge | null = null;
  @Param isLikelyASustainer: boolean = false;
  @Param onDonate: () => void = () => {};
  @Param onNotNow: () => void = () => {};

  private titleResource(): Resource {
    if (this.badge !== null && this.badge.id === BOOST_BADGE_ID) {
      return $r('app.string.ExpiredBadgeBottomSheetDialogFragment__boost_badge_expired');
    }
    return $r('app.string.ExpiredBadgeBottomSheetDialogFragment__monthly_donation_cancelled');
  }

  private bodyResource(): Resource {
    return this.isLikelyASustainer
      ? $r('app.string.ExpiredBadgeBottomSheetDialogFragment__you_can_reactivate')
      : $r('app.string.ExpiredBadgeBottomSheetDialogFragment__you_can_keep');
  }

  private primaryLabel(): Resource {
    return this.isLikelyASustainer
      ? $r('app.string.ExpiredBadgeBottomSheetDialogFragment__add_a_boost')
      : $r('app.string.ExpiredBadgeBottomSheetDialogFragment__become_a_sustainer');
  }

  build() {
    Scroll() {
      Column() {
        Stack({ alignContent: Alignment.TopStart }) {
          Circle()
            .width(110)
            .height(110)
            .fill($r('app.color.signal_colorSurface5'))
            .margin({ left: -6 })
          Column()
            .width(110)
            .height(110)
            .margin({ left: 6 })
            .linearGradient({
              angle: 90,
              colors: [[Color.Transparent, 0.0], [$r('app.color.signal_colorSurface1'), 1.0]]
            })
            .hitTestBehavior(HitTestMode.None)
        }
        .margin({ top: 28, bottom: 24 })

        Text(this.titleResource())
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ left: 16, right: 16, top: 16, bottom: 16 })

        Text($r('app.string.ExpiredBadgeBottomSheetDialogFragment__your_boost_badge_has_expired_and'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ left: 16, right: 16 })

        Text(this.bodyResource())
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ left: 16, right: 16, top: 16 })

        Button({ type: ButtonType.Normal }) {
          Text(this.primaryLabel())
        }
        .width('100%')
        .padding({ left: 24, right: 24, top: 12, bottom: 12 })
        .margin({ top: 92 })
        .onClick(() => this.onDonate())

        Button({ type: ButtonType.Normal }) {
          Text($r('app.string.ExpiredBadgeBottomSheetDialogFragment__not_now'))
        }
        .backgroundColor(Color.Transparent)
        .fontColor($r('app.color.signal_colorPrimary'))
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .margin({ top: 8, bottom: 16 })
        .onClick(() => this.onNotNow())
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .align(Alignment.TopStart)
  }
}