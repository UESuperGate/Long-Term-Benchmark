// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/RedIndicatorAtom.kt
@ComponentV2
export struct ElementRedIndicatorAtom {
  @Param uiSize: number = 10
  @Param borderSize: number = 1
  @Param color: ResourceColor = $r('app.color.compound_bg_critical_primary')

  build() {
    Circle().width(this.uiSize).height(this.uiSize).fill(this.color)
      .strokeWidth(this.borderSize).stroke($r('app.color.compound_bg_canvas_default'))
  }
}
