@ComponentV2
export struct BlockUnblockDialog2 {
  @Param visible: boolean = false
  @Param onDismiss: () => void = () => {}
  @Param onConfirm: () => void = () => {}

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#80000000')
          .onClick(() => this.onDismiss())
        Column() {
          Text('BlockUnblock')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .margin({ bottom: 12 })
          Text('// TODO(ui-fidelity): dialog/sheet body per Android source')
            .fontSize(14)
          Button($r('app.string.RecipientPreferenceActivity_unblock'))
            .margin({ top: 16 })
            .onClick(() => {
              this.onConfirm()
            })
        }
        .padding(24)
        .backgroundColor($r('app.color.signal_background_primary'))
        .borderRadius(12)
        .width('85%')
      }
      .width('100%')
      .height('100%')
    }
  }
}
