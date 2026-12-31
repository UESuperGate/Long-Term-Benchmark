@ComponentV2
export struct TotpSetupStepCard {
  @Param title: ResourceStr = '';
  @Param body: ResourceStr = '';
  @Param illustration: Resource = $r('app.media.image_authenticator_install_app');
  @Param illustrationWidth: number = 64;
  @Param illustrationHeight: number = 64;
  @BuilderParam extraContent: () => void = this.emptyContent;

  @Builder
  emptyContent() {
  }

  build() {
    Column() {
      Row() {
        Column() {
          Text(this.title)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.signal_colorOnSurface'))
            .width('100%')
          Text(this.body)
            .fontSize(14)
            .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
            .width('100%')
            .margin({ top: 2 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Image(this.illustration)
          .width(this.illustrationWidth)
          .height(this.illustrationHeight)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      this.extraContent()
    }
    .width('100%')
    .padding({ left: 24, right: 24, top: 20, bottom: 20 })
    .margin({ top: 8, bottom: 8 })
    .borderRadius(24)
    .backgroundColor($r('app.color.signal_colorSurface2'))
    .alignItems(HorizontalAlign.Start)
  }
}