// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/PlaceholderAtom.kt
@ComponentV2
export struct ElementPlaceholderAtom {
  @Param uiWidth: number = 0
  @Param uiHeight: number = 0
  @Param color: ResourceColor = $r('app.color.compound_bg_subtle_secondary')

  build() {
    Row().width(this.uiWidth).height(this.uiHeight).backgroundColor(this.color).borderRadius(this.uiHeight / 2)
  }
}
