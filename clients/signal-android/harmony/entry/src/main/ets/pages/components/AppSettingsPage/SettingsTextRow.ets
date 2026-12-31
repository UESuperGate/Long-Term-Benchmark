@ComponentV2
export struct SettingsTextRow {
  @Param label: ResourceStr = ''
  @Param icon: Resource = $r('app.media.symbol_person_24')
  @Param rowEnabled: boolean = true
  @Param showTrailingInfo: boolean = false
  @Param trailingCount: number = 0
  @Param onRowClick: () => void = () => {}

  build() {
    Row() {
      Image(this.icon)
        .width(24)
        .height(24)
        .fillColor($r('app.color.signal_colorOnSurface'))
        .margin({ right: 16 })
      Text(this.label)
        .fontSize(16)
        .fontColor(this.rowEnabled ? $r('app.color.signal_colorOnSurface') : $r('app.color.signal_text_secondary'))
        .layoutWeight(1)
      if (this.showTrailingInfo) {
        Image($r('app.media.symbol_info_fill_24'))
          .width(24)
          .height(24)
          .fillColor($r('app.color.signal_accent_primary'))
          .margin({ left: 8 })
      }
      if (this.trailingCount > 0) {
        Text(`${this.trailingCount}`)
          .fontSize(14)
          .fontColor($r('app.color.signal_colorOnPrimary'))
          .textAlign(TextAlign.Center)
          .constraintSize({ minWidth: 30 })
          .padding(4)
          .borderRadius(15)
          .backgroundColor($r('app.color.signal_colorPrimary'))
          .margin({ left: 8 })
      }
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 16 })
    .alignItems(VerticalAlign.Center)
    .opacity(this.rowEnabled ? 1 : 0.38)
    .onClick(() => {
      if (this.rowEnabled) {
        this.onRowClick()
      }
    })
  }
}