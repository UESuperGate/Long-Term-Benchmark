// Shared implementation of fullscreen_error_with_retry.xml.
@ComponentV2
export struct FullscreenErrorWithRetry {
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  @Param showSubtitle: boolean = false;
  @Param showClose: boolean = false;
  @Param showContact: boolean = false;
  @Event onRetry: () => void = () => {};
  @Event onClose: () => void = () => {};
  @Event onContact: () => void = () => {};
  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column({ space: 16 }) {
        Text(this.title).textAlign(TextAlign.Center).fontSize(20).width('100%')
        if (this.showSubtitle) { Text(this.subtitle).textAlign(TextAlign.Center).width('100%') }
        Button($r('app.string.retry')).onClick(() => this.onRetry())
        if (this.showContact) { Text($r('app.string.contact_support')).onClick(() => this.onContact()) }
      }.width('100%').height('100%').padding({ left: 24, right: 24 }).justifyContent(FlexAlign.Center)
      if (this.showClose) {
        Image($r('app.media.ic_close_white_24dp')).width(48).height(48).padding(12).onClick(() => this.onClose())
      }
    }.width('100%').height('100%')
  }
}
