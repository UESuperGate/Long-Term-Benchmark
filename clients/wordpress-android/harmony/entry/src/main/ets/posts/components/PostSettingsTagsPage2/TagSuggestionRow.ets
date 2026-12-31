@ComponentV2
export struct TagSuggestionRow {
  @Param label: string = '';
  @Event onRowClick: () => void = () => {};

  build() {
    Column() {
      Row() {
        Text(this.label)
          .fontSize(14)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding($r('app.float.margin_medium'))
      }
      .width('100%')
      .height($r('app.float.tags_list_row_height'))
      .justifyContent(FlexAlign.Start)
      .alignItems(VerticalAlign.Center)
      .onClick(() => this.onRowClick())
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .accessibilityGroup(true)

      Row()
        .width('100%')
        .height($r('app.float.divider_size'))
        .padding({ left: $r('app.float.margin_medium') })
        .backgroundColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.12)
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}