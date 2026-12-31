// PrimaryButtonM3.kt in PrepublishingSocialScreen.kt:41-45
@ComponentV2
export struct JetpackSocialSubscribeButton {
  @Param buttonLabel: ResourceStr = '';
  @Event onButtonClick: () => void = () => {};

  build() {
    Column() {
      Button() {
        Text(this.buttonLabel)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .letterSpacing(0.1)
          .textCase(TextCase.UpperCase)
          .fontColor($r('app.color.white'))
      }
      .width('100%')
      .height(40)
      .backgroundColor($r('app.color.jetpack_green_70'))
      .borderRadius(4)
      .type(ButtonType.Normal)
      .onClick(() => this.onButtonClick())
    }
    .width('100%')
    .padding({
      left: $r('app.float.jp_migration_buttons_padding_horizontal'),
      right: $r('app.float.jp_migration_buttons_padding_horizontal'),
      top: 20,
      bottom: 10
    })
  }
}