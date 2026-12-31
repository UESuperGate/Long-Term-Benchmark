@ComponentV2
export struct TotpSetupSurfaceButton {
  @Param text: ResourceStr = '';
  @Param icon: Resource = $r('app.media.symbol_open_20');
  @Param actionEnabled: boolean = true;
  @Param actionHandler: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Normal }) {
      Row() {
        Image(this.icon)
          .width(20)
          .height(20)
          .margin({ right: 8 })
          .fillColor($r('app.color.signal_colorOnPrimaryContainer'))
        Text(this.text)
          .fontSize(14)
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
      }
    }
    .height(40)
    .padding({ left: 24, right: 24, top: 10, bottom: 10 })
    .backgroundColor($r('app.color.signal_colorSurface'))
    .enabled(this.actionEnabled)
    .onClick(() => {
      if (this.actionEnabled) {
        this.actionHandler();
      }
    })
  }
}