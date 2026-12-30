// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/CounterAtom.kt
@ComponentV2
export struct ElementCounterAtom {
  @Param count: number = 0
  @Param containerColor?: ResourceColor = undefined
  @Param contentColor?: ResourceColor = undefined
  @Param contentPadding: Padding = {}
  @Param textStyle: Font = { size: 16, weight: FontWeight.Medium }
  @Param dotSize: number = 12
  @Param isCritical: boolean = false

  build() {
    Row() {
      if (this.count > 0) {
        Text(this.count > 99 ? '99+' : this.count.toString()).font(this.textStyle)
          .fontColor(this.contentColor ?? $r('app.color.compound_text_on_solid_primary'))
          .textAlign(TextAlign.Center).padding(this.contentPadding).margin({ left: 4, right: 4 })
      }
    }.constraintSize({ minWidth: this.count > 0 ? 20 : this.dotSize, minHeight: this.count > 0 ? 20 : this.dotSize })
    .justifyContent(FlexAlign.Center).borderRadius(100).backgroundColor(this.containerColor ??
      (this.isCritical ? $r('app.color.compound_icon_critical_primary') : $r('app.color.compound_icon_accent_primary')))
  }
}
