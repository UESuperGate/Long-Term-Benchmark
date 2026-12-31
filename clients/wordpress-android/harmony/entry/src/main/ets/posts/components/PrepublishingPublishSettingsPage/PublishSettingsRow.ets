// PostSettingsContainer + PostSettingsTitle / PostSettingsSubtitle (styles.xml:793-810)
@ComponentV2
export struct PublishSettingsRow {
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  @Param showSubtitle: boolean = true;
  @Param rowEnabled: boolean = true;
  @Event onRowClick: () => void = () => {};

  build() {
    Column() {
      Text(this.title)
        .fontSize(16)
        .fontWeight(FontWeight.Regular)
        .letterSpacing(0.15)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(this.rowEnabled ? 0.87 : 0.38)
      if (this.showSubtitle) {
        Text(this.subtitle)
          .margin({ top: 2 })
          .fontSize(12)
          .letterSpacing(0.4)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .opacity(this.rowEnabled ? 0.6 : 0.38)
      }
    }
    .width('100%')
    .padding($r('app.float.margin_extra_large'))
    .alignItems(HorizontalAlign.Start)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (this.rowEnabled) {
        this.onRowClick();
      }
    })
  }
}