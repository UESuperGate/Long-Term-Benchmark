import { BloggingReminderBottomSheetViewModel } from '../../viewmodel/BloggingReminderBottomSheetViewModel';

// dialog:BloggingReminderTimePicker — BloggingReminderTimePicker.kt (hour/minute selection without system wheel)
@ComponentV2
export struct BloggingReminderTimePickerDialog {
  @Param vm: BloggingReminderBottomSheetViewModel = new BloggingReminderBottomSheetViewModel();
  @Local private pickHour: number = 10;
  @Local private pickMinute: number = 0;

  aboutToAppear(): void {
    this.pickHour = this.vm.getSelectedHour();
    this.pickMinute = this.vm.getSelectedMinute();
  }

  private formatPreview(): string {
    const date = new Date(2000, 0, 1, this.pickHour, this.pickMinute);
    return date.toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' });
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.black_translucent_50'))
        .onClick(() => this.vm.onTimePickerDismissed())
      Column() {
        Text($r('app.string.blogging_reminders_notification_time'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.chucker_color_on_surface'))
        Text(this.formatPreview())
          .fontSize(32)
          .fontWeight(FontWeight.Medium)
          .margin({ top: 16, bottom: 16 })
        Row() {
          Column() {
            Text($r('app.string.post_settings_time_and_date'))
              .fontSize(12)
              .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
            Row() {
              Button('−')
                .onClick(() => { this.pickHour = (this.pickHour + 23) % 24; })
              Text(`${this.pickHour}`)
                .fontSize(18)
                .width(48)
                .textAlign(TextAlign.Center)
              Button('+')
                .onClick(() => { this.pickHour = (this.pickHour + 1) % 24; })
            }
          }
          Column() {
            Text(':')
              .fontSize(18)
              .margin({ left: 12, right: 12 })
          }
          Column() {
            Text('min')
              .fontSize(12)
              .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
            Row() {
              Button('−')
                .onClick(() => { this.pickMinute = (this.pickMinute + 59) % 60; })
              Text(`${this.pickMinute}`)
                .fontSize(18)
                .width(48)
                .textAlign(TextAlign.Center)
              Button('+')
                .onClick(() => { this.pickMinute = (this.pickMinute + 1) % 60; })
            }
          }
        }
        .alignItems(VerticalAlign.Center)
        Row() {
          Button($r('app.string.cancel'))
            .onClick(() => this.vm.onTimePickerDismissed())
          Button($r('app.string.dialog_button_ok'))
            .margin({ left: 8 })
            .onClick(() => this.vm.onTimeSelected(this.pickHour, this.pickMinute))
        }
        .width('100%')
        .justifyContent(FlexAlign.End)
        .margin({ top: 16 })
      }
      .width('88%')
      .padding(24)
      .borderRadius(8)
      .backgroundColor($r('app.color.white'))
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
  }
}