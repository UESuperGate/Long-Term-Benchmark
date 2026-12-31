@ComponentV2
export struct SafetyBottomSheetContent {
  @Param onContinue: () => void = () => {
  };
  @Param onSeeKeyAgain: () => void = () => {
  };

  build() {
    Scroll() {
      Column() {
        Column()
          .width(48)
          .height(4)
          .margin({ top: 10, bottom: 8 })
          .borderRadius(1000)
          .backgroundColor($r('app.color.signal_colorOutline'))
          .alignSelf(ItemAlign.Center)

        Image($r('app.media.image_signal_backups_key'))
          .width(80)
          .height(80)
          .margin({ top: 26 })
          .alignSelf(ItemAlign.Center)

        Text($r('app.string.MessageBackupsKeyRecordScreen__keep_your_key_safe'))
          .fontSize(22)
          .fontWeight(FontWeight.Medium)
          .textAlign(TextAlign.Center)
          .width('100%')
          .margin({ top: 16 })

        Text($r('app.string.MessageBackupsKeyRecordScreen__signal_will_not'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
          .textAlign(TextAlign.Center)
          .width('100%')
          .margin({ top: 12 })

        Button($r('app.string.MessageBackupsKeyRecordScreen__continue'))
          .constraintSize({ minWidth: 220 })
          .height(48)
          .margin({ top: 54, bottom: 16 })
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .onClick(() => {
            this.onContinue();
          })

        Button($r('app.string.MessageBackupsKeyRecordScreen__see_key_again'), { type: ButtonType.Normal })
          .constraintSize({ minWidth: 220 })
          .height(48)
          .margin({ bottom: 24 })
          .backgroundColor(Color.Transparent)
          .fontColor($r('app.color.signal_colorPrimary'))
          .onClick(() => {
            this.onSeeKeyAgain();
          })
      }
      .width('100%')
      .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter') })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .align(Alignment.TopStart)
  }
}