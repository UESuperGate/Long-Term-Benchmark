import { PostDatePickerInitialDate } from '../../model/PostDatePickerDialog/PostDatePickerDialogModels';
import { PostDatePickerDialogViewModel } from '../../viewmodel/PostDatePickerDialogViewModel';

// PostDatePickerDialogFragment.kt — R.style.PostSettingsCalendar DatePickerDialog
@ComponentV2
struct PostDatePickerDialogActionButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimaryEditor'))
        .textCase(TextCase.UpperCase)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minHeight: 48 })
    .padding({ left: 12, right: 12 })
    .onClick(() => {
      this.onTap();
    })
  }
}

@ComponentV2
export struct PostDatePickerDialog {
  /** Android Calendar month index (0 = January), from PublishSettingsViewModel.year/month/day. */
  @Param year: number = 0;
  @Param month: number = 0;
  @Param day: number = 1;
  /** PublishSettingsViewModel.canPublishImmediately — neutral label immediately vs now. */
  @Param canPublishImmediately: boolean = false;
  @Event onDismiss: () => void = () => {};
  @Event onDateSelected: (year: number, month: number, dayOfMonth: number) => void =
    (_year: number, _month: number, _dayOfMonth: number) => {};
  @Event onPublishNow: () => void = () => {};
  @Local private vm: PostDatePickerDialogViewModel = new PostDatePickerDialogViewModel();

  aboutToAppear(): void {
    const seed: PostDatePickerInitialDate = new PostDatePickerInitialDate(this.year, this.month, this.day);
    this.vm.start(seed);
  }

  private neutralLabel(): Resource {
    if (this.canPublishImmediately) {
      return $r('app.string.immediately');
    }
    return $r('app.string.now');
  }

  private confirmDate(): void {
    this.onDateSelected(this.vm.pickYear, this.vm.pickMonth, this.vm.pickDay);
    this.onDismiss();
  }

  private publishImmediately(): void {
    this.onPublishNow();
    this.onDismiss();
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.black_translucent_50'))
        .onClick(() => {
          this.onDismiss();
        })
      Column() {
        CalendarPicker({
          selected: this.vm.selectedDate(),
          start: this.vm.getStartDate(),
          end: this.vm.getEndDate(),
          hintRadius: 20
        })
          .width('100%')
          .margin({ top: 8, bottom: 8 })
          .textStyle({
            color: $r('app.color.chucker_color_on_surface'),
            font: { size: 16, weight: FontWeight.Medium }
          })
          .onChange((value: Date) => {
            this.vm.updateFromDate(value);
          })
        Row() {
          PostDatePickerDialogActionButton({
            label: this.neutralLabel(),
            onTap: () => {
              this.publishImmediately();
            }
          })
          Blank().layoutWeight(1)
          PostDatePickerDialogActionButton({
            label: $r('app.string.dialog_button_ok'),
            onTap: () => {
              this.confirmDate();
            }
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ left: 4, right: 8, top: 4, bottom: 4 })
      }
      .width('88%')
      .constraintSize({ maxWidth: 360 })
      .padding({ top: 16, bottom: 8, left: 8, right: 8 })
      .borderRadius(8)
      .backgroundColor($r('app.color.white'))
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
  }
}