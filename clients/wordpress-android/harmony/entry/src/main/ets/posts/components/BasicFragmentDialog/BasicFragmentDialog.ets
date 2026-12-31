@ComponentV2
struct BasicFragmentDialogButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimary'))
        .textCase(TextCase.UpperCase)
        .width('100%')
        .textAlign(TextAlign.Start)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minHeight: 48 })
    .padding({ left: 8, right: 8 })
    .layoutWeight(1)
    .onClick(() => { this.onTap(); })
  }
}

// BasicFragmentDialog.kt — MaterialAlertDialogBuilder with MaterialAlertDialogButtonCenter.
@ComponentV2
export struct BasicFragmentDialog {
  @Param instanceTag: string = '';
  @Param showTitle: boolean = false;
  @Param title: ResourceStr = '';
  @Param message: ResourceStr = '';
  @Param positiveButtonLabel: ResourceStr = '';
  @Param showNegativeButton: boolean = false;
  @Param negativeButtonLabel: ResourceStr = '';
  @Param showCancelButton: boolean = false;
  @Param cancelButtonLabel: ResourceStr = '';
  @Event onPositive: (instanceTag: string) => void = (_tag: string) => {};
  @Event onNegative: (instanceTag: string) => void = (_tag: string) => {};
  @Event onCancelButton: (instanceTag: string) => void = (_tag: string) => {};

  build() {
    Column() {
      if (this.showTitle) {
        Text(this.title)
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
          .opacity(0.87)
          .width('100%')
          .padding({ left: 24, right: 24, top: 18 })
      }
      Text(this.message)
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
        .padding({
          left: 24,
          right: 24,
          top: this.showTitle ? 16 : 18,
          bottom: 18
        })
      Row() {
        if (this.showNegativeButton) {
          BasicFragmentDialogButton({
            label: this.negativeButtonLabel,
            onTap: () => { this.onNegative(this.instanceTag); }
          })
        }
        if (this.showCancelButton) {
          BasicFragmentDialogButton({
            label: this.cancelButtonLabel,
            onTap: () => { this.onCancelButton(this.instanceTag); }
          })
        }
        BasicFragmentDialogButton({
          label: this.positiveButtonLabel,
          onTap: () => { this.onPositive(this.instanceTag); }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
      .padding({ top: 2, bottom: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}