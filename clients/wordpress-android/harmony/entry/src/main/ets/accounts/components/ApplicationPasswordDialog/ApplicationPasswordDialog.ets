@ComponentV2
export struct ApplicationPasswordDialog {
  @Require @Param title: ResourceStr;
  @Require @Param description: ResourceStr;
  @Require @Param confirmText: ResourceStr;
  @Param isLoading: boolean = false;
  @Event onDismiss: () => void = () => {};
  @Event onConfirm: () => void = () => {};

  build() {
    Column() {
      Image($r('app.media.ic_lock_outlined')).width(24).height(24)
      Text(this.title).fontSize(24).textAlign(TextAlign.Center).margin({ top: 16 })
      Scroll() {
        Text(this.description).width('100%').textAlign(TextAlign.Start)
      }.width('100%').constraintSize({ maxHeight: 320 }).margin({ top: 16 }).align(Alignment.TopStart)
      Row({ space: 8 }) {
        Blank().layoutWeight(1)
        Button($r('app.string.cancel'), { type: ButtonType.Normal })
          .enabled(!this.isLoading).onClick(() => this.onDismiss())
        Button({ type: ButtonType.Normal }) {
          if (this.isLoading) { LoadingProgress().width(16).height(16) }
          else { Text(this.confirmText) }
        }.enabled(!this.isLoading).onClick(() => this.onConfirm())
      }.width('100%').margin({ top: 24 })
    }.width('100%').padding(24).borderRadius(28)
      .backgroundColor($r('app.color.background_color'))
  }
}
