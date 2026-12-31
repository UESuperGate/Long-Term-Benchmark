import { SchedulingReminderPeriod } from '../../model/PrepublishingPublishSettingsPage/PrepublishingPublishSettingsModels';

// dialog:PostNotificationScheduleTimeDialogFragment — post_notification_type_selector.xml + MaterialAlertDialogBuilder
@ComponentV2
export struct PostNotificationScheduleTimeDialog {
  @Param initialPeriod: SchedulingReminderPeriod = SchedulingReminderPeriod.OFF;
  @Event onDismiss: () => void = () => {};
  @Event onConfirm: (period: SchedulingReminderPeriod) => void = (_period: SchedulingReminderPeriod) => {};
  @Local private selectedPeriod: SchedulingReminderPeriod = SchedulingReminderPeriod.OFF;

  aboutToAppear(): void {
    this.selectedPeriod = this.initialPeriod;
  }

  private selectPeriod(period: SchedulingReminderPeriod): void {
    this.selectedPeriod = period;
  }

  private confirm(): void {
    this.onConfirm(this.selectedPeriod);
  }

  @Builder
  private periodRow(label: Resource, period: SchedulingReminderPeriod) {
    Row() {
      Radio({ value: period.toString(), group: 'post-notification-schedule-period' })
        .checked(this.selectedPeriod === period)
        .onChange((checked: boolean) => {
          if (checked) {
            this.selectPeriod(period);
          }
        })
      Text(label)
        .margin({ left: 8 })
        .fontSize(16)
        .fontColor($r('app.color.chucker_color_on_surface'))
    }
    .width('100%')
    .height($r('app.float.margin_extra_extra_large'))
    .padding({
      left: $r('app.float.stats_widget_color_selector_padding'),
      right: $r('app.float.stats_widget_color_selector_padding')
    })
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Start)
    .onClick(() => {
      this.selectPeriod(period);
    })
  }

  build() {
    // HIT-TEST: covers-below: dialog:PostNotificationScheduleTimeDialogFragment over PublishSettings hosts
    Stack({ alignContent: Alignment.Center }) {
      // HIT-TEST: blocks-input: MaterialAlertDialog scrim (dismiss on outside tap)
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.black_translucent_50'))
        .onClick(() => {
          this.onDismiss();
        })
      Column() {
        Text($r('app.string.post_settings_notification'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .width('100%')
          .padding({
            left: $r('app.float.margin_extra_medium_large'),
            right: $r('app.float.margin_extra_medium_large'),
            top: $r('app.float.margin_extra_large')
          })
        Column() {
          this.periodRow($r('app.string.post_notification_off'), SchedulingReminderPeriod.OFF)
          this.periodRow($r('app.string.post_notification_one_hour_before'), SchedulingReminderPeriod.ONE_HOUR)
          this.periodRow($r('app.string.post_notification_ten_minutes_before'), SchedulingReminderPeriod.TEN_MINUTES)
          this.periodRow($r('app.string.post_notification_when_published'), SchedulingReminderPeriod.WHEN_PUBLISHED)
        }
        .width('100%')
        .padding({
          left: $r('app.float.margin_extra_medium_large'),
          right: $r('app.float.margin_extra_medium_large')
        })
        .alignItems(HorizontalAlign.Start)
        Row() {
          Button($r('app.string.dialog_button_ok'))
            .onClick(() => {
              this.confirm();
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.End)
        .padding({
          left: $r('app.float.margin_extra_medium_large'),
          right: $r('app.float.margin_extra_medium_large'),
          top: 8,
          bottom: 8
        })
      }
      .width('88%')
      .constraintSize({ maxWidth: 560 })
      .borderRadius(4)
      .backgroundColor($r('app.color.bottom_bar_notification_badge'))
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Default)
  }
}