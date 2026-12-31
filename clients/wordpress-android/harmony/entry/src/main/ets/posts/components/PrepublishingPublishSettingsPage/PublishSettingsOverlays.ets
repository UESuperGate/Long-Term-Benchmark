import { SchedulingReminderPeriod } from '../../model/PrepublishingPublishSettingsPage/PrepublishingPublishSettingsModels';
import { PrepublishingPublishSettingsPageViewModel } from '../../viewmodel/PrepublishingPublishSettingsPageViewModel';

// PostDatePickerDialogFragment / PostTimePickerDialogFragment / PostNotificationScheduleTimeDialogFragment
@ComponentV2
export struct PublishSettingsOverlays {
  @Param vm: PrepublishingPublishSettingsPageViewModel = new PrepublishingPublishSettingsPageViewModel();
  @Builder
  dialogScrim(dismiss: () => void) {
    Column()
      .width('100%')
      .height('100%')
      // Android dialog scrim: black at 50% (fab_menu_scrim / MaterialAlertDialog)
      .backgroundColor($r('app.color.black_translucent_50'))
      .onClick(() => dismiss())
  }

  @Builder
  datePickerPanel() {
    Column() {
      Text($r('app.string.post_settings_time_and_date'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.chucker_color_on_surface'))
      Row() {
        Button($r('app.string.cancel')).onClick(() => this.vm.onDatePickerDismissed())
        Button($r('app.string.immediately'))
          .margin({ left: 8 })
          .onClick(() => {
            this.vm.publishNow();
            this.vm.onDatePickerDismissed();
          })
        Button($r('app.string.dialog_button_ok'))
          .margin({ left: 8 })
          .onClick(() => {
            const now: Date = new Date();
            this.vm.onDateSelected(now.getFullYear(), now.getMonth(), now.getDate());
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: 16 })
    }
    .width('88%')
    .padding(24)
    .borderRadius(8)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  timePickerPanel() {
    Column() {
      Text($r('app.string.post_settings_time_and_date'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
      Row() {
        Button($r('app.string.cancel')).onClick(() => this.vm.onTimePickerDismissed())
        Button($r('app.string.dialog_button_ok'))
          .margin({ left: 8 })
          .onClick(() => {
            const now: Date = new Date();
            this.vm.onTimeSelected(now.getHours(), now.getMinutes());
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: 16 })
    }
    .width('88%')
    .padding(24)
    .borderRadius(8)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  notificationOption(label: Resource, period: SchedulingReminderPeriod) {
    Row() {
      Radio({ value: period.toString(), group: 'publish-notification-period' })
        .checked(this.vm.dialogNotificationPeriod === period)
        .onChange((checked: boolean) => {
          if (checked) {
            this.vm.selectDialogNotificationPeriod(period);
          }
        })
      Text(label)
        .margin({ left: 8 })
    }
    .width('100%')
    .height(56)
    .padding({ left: 20, right: 20 })
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Start)
    .onClick(() => {
      this.vm.selectDialogNotificationPeriod(period);
    })
  }

  @Builder
  notificationPickerPanel() {
    Column() {
      Text($r('app.string.post_settings_notification'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .margin({ bottom: 16 })
      this.notificationOption($r('app.string.post_notification_off'), SchedulingReminderPeriod.OFF)
      this.notificationOption($r('app.string.post_notification_one_hour_before'),
        SchedulingReminderPeriod.ONE_HOUR)
      this.notificationOption($r('app.string.post_notification_ten_minutes_before'),
        SchedulingReminderPeriod.TEN_MINUTES)
      this.notificationOption($r('app.string.post_notification_when_published'),
        SchedulingReminderPeriod.WHEN_PUBLISHED)
      Row() {
        Button($r('app.string.cancel')).onClick(() => this.vm.onNotificationPickerDismissed())
        Button($r('app.string.dialog_button_ok'))
          .margin({ left: 8 })
          .onClick(() => this.vm.onNotificationDialogConfirm())
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: 16 })
    }
    .width('88%')
    .padding({ top: 24, bottom: 16 })
    .borderRadius(8)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.vm.showDatePickerOverlay) {
        this.dialogScrim(() => this.vm.onDatePickerDismissed())
        this.datePickerPanel()
      }
      if (this.vm.showTimePickerOverlay) {
        this.dialogScrim(() => this.vm.onTimePickerDismissed())
        this.timePickerPanel()
      }
      if (this.vm.showNotificationOverlay) {
        this.dialogScrim(() => this.vm.onNotificationPickerDismissed())
        this.notificationPickerPanel()
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(this.vm.showDatePickerOverlay || this.vm.showTimePickerOverlay ||
      this.vm.showNotificationOverlay ? HitTestMode.Default : HitTestMode.None)
  }
}