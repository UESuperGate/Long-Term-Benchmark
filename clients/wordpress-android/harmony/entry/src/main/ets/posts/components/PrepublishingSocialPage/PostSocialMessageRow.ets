// PostSocialMessageItem.kt
@ComponentV2
export struct PostSocialMessageRow {
  @Param shareMessageText: string = '';
  @Param rowEnabled: boolean = true;
  @Event onRowClick: () => void = () => {};

  private titleAlpha(): number {
    return this.rowEnabled ? 0.74 : 0.38;
  }

  build() {
    Column() {
      Text($r('app.string.social_item_message_title'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .letterSpacing(0.15)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(this.titleAlpha())

      Text(this.shareMessageText)
        .margin({ top: 4 })
        .fontSize(14)
        .letterSpacing(0.25)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(this.titleAlpha())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: $r('app.float.margin_extra_large'),
      right: $r('app.float.margin_extra_large'),
      top: $r('app.float.margin_medium_large'),
      bottom: $r('app.float.margin_medium_large')
    })
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (this.rowEnabled) {
        this.onRowClick();
      }
    })
  }
}