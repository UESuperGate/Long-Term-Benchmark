import { Badge } from '../../model/SelectFeaturedBadgePage/Badge';
import { BOOST_BADGE_ID, GIFT_BADGE_ID } from '../../model/BadgesOverviewPage/BadgeModel';

@ComponentV2
export struct ViewBadgeSheetContent {
  @Param badges: Badge[] = [];
  @Param startBadge: Badge | null = null;
  @Param shortName: string = '';
  @Param showAction: boolean = false;
  @Param canDonateInApp: boolean = true;
  @Param onAction: () => void = () => {};

  private startIndex(): number {
    if (this.startBadge === null) {
      return 0;
    }
    const idx = this.badges.findIndex((b: Badge) => b.id === this.startBadge!.id);
    return idx >= 0 ? idx : 0;
  }

  private descriptionFor(badge: Badge): ResourceStr {
    const isSubscription = badge.id !== BOOST_BADGE_ID && badge.id !== GIFT_BADGE_ID;
    if (isSubscription) {
      return $r('app.string.ViewBadgeBottomSheetDialogFragment__s_supports_signal_with_a_monthly', this.shortName);
    }
    return $r('app.string.ViewBadgeBottomSheetDialogFragment__s_supports_signal_with_a_donation', this.shortName);
  }

  build() {
    Scroll() {
      Column() {
        Swiper() {
          ForEach(this.badges, (badge: Badge) => {
            Column() {
              Circle()
                .width(112)
                .height(112)
                .fill($r('app.color.signal_colorSurface5'))
                .margin({ top: 36 })
              Text($r('app.string.ViewBadgeBottomSheetDialogFragment__s_supports_signal', this.shortName))
                .fontSize(22)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.signal_colorOnSurface'))
                .textAlign(TextAlign.Center)
                .width('100%')
                .padding({ left: 16, right: 16, top: 16 })
              Text(this.descriptionFor(badge))
                .fontSize(16)
                .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
                .textAlign(TextAlign.Center)
                .width('100%')
                .padding({ left: 32, top: 8, right: 32 })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
          }, (badge: Badge) => badge.id)
        }
        .index(this.startIndex())
        .indicator(this.badges.length > 1)
        .width('100%')
        .padding({ top: 12 })

        if (!this.canDonateInApp) {
          Text($r('app.string.ViewBadgeBottomSheetDialogFragment__your_device_doesn_t_support'))
            .fontSize(14)
            .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
            .textAlign(TextAlign.Center)
            .width('100%')
            .padding({ left: 16, right: 16, top: 12 })
        }

        if (this.showAction) {
          Button({ type: ButtonType.Normal }) {
            Text($r('app.string.ViewBadgeBottomSheetDialogFragment__donate_now'))
          }
          .padding({ left: 24, right: 24, top: 12, bottom: 12 })
          .margin({ left: 48, top: 16, right: 48, bottom: 32 })
          .constraintSize({ minWidth: 220 })
          .onClick(() => this.onAction())
        }

        if (this.badges.length > 1) {
          Blank().height(16)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .align(Alignment.TopStart)
  }
}