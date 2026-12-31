import { SubscriberPlanData, SubscriberPlanParams, SubscribersPlanPageViewModel } from './viewmodel/SubscribersPlanPageViewModel';

interface PlanRow { label: Resource; value: string; icon: Resource; }

@Builder
export function SubscribersPlanPageBuilder() {
  SubscribersPlanPage()
}

// The hosting subscriber screen owns the selected plan and toolbar.
@ComponentV2
export struct SubscribersPlanContent {
  @Param plan: SubscriberPlanData = new SubscriberPlanData();

  @Builder
  detailRow(row: PlanRow) {
    Row({ space: 16 }) {
      Image(row.icon).width(20).height(20)
      Column({ space: 2 }) {
        Text(row.label).fontSize(14).fontWeight(FontWeight.Medium)
        Text(row.value).fontSize(14).fontColor($r('sys.color.font_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Center)
  }

  build() {
    Scroll() {
      Column() {
        Column() {
          if (this.plan.isGift) {
            Image($r('app.media.ic_gift')).width(48).height(48).margin({ bottom: 8 })
          }
          Text(this.plan.title).fontSize(28).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
          Text(this.plan.status.toUpperCase()).fontSize(12).margin({ top: 8 }).padding({ left: 12, right: 12, top: 4, bottom: 4 })
            .backgroundColor(this.plan.status === 'active' ? $r('app.color.primary') : $r('app.color.cardview_light_background'))
            .fontColor(this.plan.status === 'active' ? $r('app.color.white') : $r('sys.color.font_secondary'))
            .borderRadius(16)
        }.width('100%').alignItems(HorizontalAlign.Center)

        Column({ space: 12 }) {
          Text($r('app.string.subscribers_plan_details_label')).fontSize(12).fontColor($r('sys.color.font_secondary')).margin({ bottom: 4 })
          this.detailRow({ icon: $r('app.media.ic_date_range_filled'), label: $r('app.string.subscribers_start_date'), value: this.plan.startDate })
          this.detailRow({ icon: $r('app.media.ic_date_range_filled'), label: $r('app.string.subscribers_end_date'), value: this.plan.endDate })
        }.width('100%').padding(20).alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.cardview_light_background')).borderRadius(12).margin({ top: 24 })

        Column({ space: 12 }) {
          Text($r('app.string.subscribers_billing_info')).fontSize(12).fontColor($r('sys.color.font_secondary')).margin({ bottom: 4 })
          this.detailRow({ icon: $r('app.media.ic_info_outline_white_24dp'), label: $r('app.string.subscribers_price'), value: this.plan.formattedPrice.length > 0 ? this.plan.formattedPrice : `${this.plan.currency} ${this.plan.renewalPrice}` })
          this.detailRow({ icon: $r('app.media.ic_refresh_white_24dp'), label: $r('app.string.subscribers_billing_interval'), value: this.plan.renewInterval })
          if (this.plan.inactiveRenewInterval.length > 0) {
            this.detailRow({ icon: $r('app.media.ic_refresh_white_24dp'), label: $r('app.string.subscribers_inactive_interval'), value: this.plan.inactiveRenewInterval })
          }
        }.width('100%').padding(20).alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.cardview_light_background')).borderRadius(12).margin({ top: 16 })

        Column({ space: 16 }) {
          Text($r('app.string.subscribers_renewal_info')).fontSize(12).fontColor($r('sys.color.font_secondary'))
          this.detailRow({ icon: $r('app.media.ic_check_circle_filled'), label: $r('app.string.subscribers_renewal_interval'), value: this.plan.renewInterval })
        }.width('100%').padding(20).alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.cardview_light_background')).borderRadius(12).margin({ top: 16 })

        if (this.plan.isGift) {
          Column({ space: 8 }) {
            Image($r('app.media.ic_gift')).width(32).height(32).accessibilityText($r('app.string.subscribers_gift_content_description')).accessibilityDescription($r('app.string.subscribers_gift_content_description'))
            Text($r('app.string.subscribers_gift_plan_label')).fontSize(16).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
          }.width('100%').padding(20).alignItems(HorizontalAlign.Center).backgroundColor($r('app.color.cardview_light_background')).borderRadius(12).margin({ top: 16 })
        }
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart)
  }
}

@ComponentV2
export struct SubscribersPlanPage {
  @Local private vm: SubscribersPlanPageViewModel = new SubscribersPlanPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      if (this.vm.plan !== undefined) {
        SubscribersPlanContent({ plan: this.vm.plan })
      }
    }.title($r('app.string.subscribers_plan_details_label'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        this.vm.initialize(ctx.pathInfo.param as SubscriberPlanParams | undefined);
      })
  }
}
