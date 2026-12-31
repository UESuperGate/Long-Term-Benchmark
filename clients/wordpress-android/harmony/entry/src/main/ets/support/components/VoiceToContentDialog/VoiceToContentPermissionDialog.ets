/** AlertDialog from VoiceToContentDialogFragment.showPermissionDeniedDialog */
@ComponentV2
export struct VoiceToContentPermissionDialog {
  @Event onDismiss: () => void = () => {};
  @Event onOpenSettings: () => void = () => {};

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.black_translucent_50'))
        .onClick(() => this.onDismiss())
      Column() {
        Text($r('app.string.voice_to_content_permissions_required_title'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .margin({ bottom: 12 })
        Text($r('app.string.voice_to_content_permissions_required_msg'))
          .fontSize(16)
          .margin({ bottom: 24 })
        Row({ space: 8 }) {
          Button($r('app.string.cancel'), { type: ButtonType.Normal })
            .layoutWeight(1)
            .onClick(() => this.onDismiss())
          Button('Settings', { type: ButtonType.Capsule })
            .layoutWeight(1)
            .onClick(() => this.onOpenSettings())
        }
        .width('100%')
        .justifyContent(FlexAlign.Start)
      }
      .width('88%')
      .padding(24)
      .borderRadius(28)
      .backgroundColor($r('app.color.background_color'))
      .alignItems(HorizontalAlign.Start)
      .hitTestBehavior(HitTestMode.Block)
    }
    .width('100%')
    .height('100%')
  }
}