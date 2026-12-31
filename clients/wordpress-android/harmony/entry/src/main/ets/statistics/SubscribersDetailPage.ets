import { SubscribersPlanRouteParams } from '../navigation/CommonRouteParams';
import { SubscriberDetailData, SubscriberDetailParams, SubscriberDetailPlan, SubscribersDetailPageViewModel } from './viewmodel/SubscribersDetailPageViewModel';

interface DetailRowArgs { label: Resource; value: string; link: boolean; }
interface DetailStatArgs { label: Resource; value: number; icon: Resource; }

@Builder
export function SubscribersDetailPageBuilder() {
  SubscribersDetailPage()
}

// The host owns the selected subscriber, the deletion confirmation and external intents.
@ComponentV2
export struct SubscribersDetailContent {
  @Param subscriber: SubscriberDetailData = new SubscriberDetailData();
  @Event onPlanClick: (index: number) => void = () => {};
  @Event onEmailClick: (email: string) => void = () => {};
  @Event onUrlClick: (url: string) => void = () => {};
  @Event onDeleteClick: () => void = () => {};

  @Builder
  detailRow(args: DetailRowArgs) {
    Column({ space: 4 }) {
      Text(args.label).fontSize(14).fontWeight(FontWeight.Medium)
      Text(args.value).fontSize(14).fontColor(args.link ? $r('app.color.primary') : $r('sys.color.font_primary'))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  stat(args: DetailStatArgs) {
    Column({ space: 8 }) {
      Image(args.icon).width(24).height(24)
      Text(args.label).fontSize(14)
      Text(args.value.toString()).fontSize(28).fontWeight(FontWeight.Bold)
    }.alignItems(HorizontalAlign.Center)
  }

  build() {
    Scroll() {
      Column() {
        Column() {
          if (this.subscriber.avatar.length > 0) {
            Image(this.subscriber.avatar).width(96).height(96).borderRadius(48)
              .objectFit(ImageFit.Cover).alt($r('app.media.ic_user_placeholder_primary_24'))
          } else {
            Image($r('app.media.ic_user_placeholder_primary_24')).width(96).height(96).borderRadius(48)
          }
          Text(this.subscriber.displayName.length > 0 ? this.subscriber.displayName : this.subscriber.emailAddress)
            .fontSize(24).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).margin({ top: 12 })
          Text(this.subscriber.emailAddress).fontSize(14).textAlign(TextAlign.Center)
        }.width('100%').alignItems(HorizontalAlign.Center)

        if (this.subscriber.hasStats) {
          Row() {
            this.stat({ label: $r('app.string.subscribers_emails_sent_label'), value: this.subscriber.emailsSent, icon: $r('app.media.ic_email_open') })
            this.stat({ label: $r('app.string.subscribers_opened_label'), value: this.subscriber.uniqueOpens, icon: $r('app.media.ic_email_open') })
            this.stat({ label: $r('app.string.subscribers_clicked_label'), value: this.subscriber.uniqueClicks, icon: $r('app.media.ic_touch') })
          }.width('100%').padding(20).justifyContent(FlexAlign.SpaceEvenly).margin({ top: 24 })
            .backgroundColor($r('app.color.cardview_light_background')).borderRadius(12)
        }

        Column({ space: 16 }) {
          Text($r('app.string.subscribers_newsletter_label')).fontSize(12)
          this.detailRow({ label: $r('app.string.subscribers_date_label'), value: this.subscriber.dateSubscribed, link: false })
          if (this.subscriber.subscriptionStatus.length > 0) {
            this.detailRow({ label: $r('app.string.subscribers_status_label'), value: this.subscriber.subscriptionStatus, link: false })
          }
          ForEach(this.subscriber.plans, (plan: SubscriberDetailPlan, index: number) => {
            Column({ space: 4 }) {
              Row({ space: 4 }) {
                Text($r('app.string.subscribers_plan_label')).fontSize(14).fontWeight(FontWeight.Medium)
                if (this.subscriber.plans.length > 1) { Text((index + 1).toString()).fontSize(14) }
              }
              Text(plan.title).fontSize(14).fontColor($r('app.color.primary'))
            }.width('100%').alignItems(HorizontalAlign.Start).onClick(() => this.onPlanClick(index))
          }, (plan: SubscriberDetailPlan, index: number) => `${index}:${plan.title}`)
        }.width('100%').alignItems(HorizontalAlign.Start).padding(20).margin({ top: 16 })
          .backgroundColor($r('app.color.cardview_light_background')).borderRadius(12)

        Column({ space: 12 }) {
          Text($r('app.string.subscribers_detail_label')).fontSize(12)
          Column() {
            this.detailRow({ label: $r('app.string.subscribers_email_label'), value: this.subscriber.emailAddress, link: true })
          }.width('100%').onClick(() => this.onEmailClick(this.subscriber.emailAddress))
          if (this.subscriber.country.length > 0) {
            this.detailRow({ label: $r('app.string.subscribers_country_label'), value: this.subscriber.country, link: false })
          }
          if (this.subscriber.url.length > 0) {
            Column() { this.detailRow({ label: $r('app.string.subscribers_site_label'), value: this.subscriber.url, link: true }) }
              .width('100%').onClick(() => this.onUrlClick(this.subscriber.url))
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding(20).margin({ top: 16 })
          .backgroundColor($r('app.color.cardview_light_background')).borderRadius(12)

        Row({ space: 8 }) {
          Image($r('app.media.ic_delete_filled')).width(20).height(20)
          Text($r('app.string.subscribers_delete_button')).fontSize(16)
        }.width('100%').justifyContent(FlexAlign.Center).padding(12).margin({ top: 32 })
          .onClick(() => this.onDeleteClick())
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart)
  }
}

@ComponentV2
export struct SubscribersDetailPage {
  @Local private vm: SubscribersDetailPageViewModel = new SubscribersDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      if (this.vm.subscriber) {
        SubscribersDetailContent({
          subscriber: this.vm.subscriber,
          onPlanClick: (index: number) => {
            const planParams: SubscribersPlanRouteParams = { planIndex: index };
            this.pathStack.pushPathByName('SubscribersPlanPage', planParams);
          },
          onEmailClick: (_email: string) => {},
          onUrlClick: (_url: string) => {},
          onDeleteClick: () => {}
        })
      }
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.initialize(ctx.pathInfo.param as SubscriberDetailParams | undefined);
    })
  }
}
