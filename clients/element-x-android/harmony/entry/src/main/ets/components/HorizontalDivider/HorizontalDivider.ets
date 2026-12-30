// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/HorizontalDivider.kt
@ComponentV2
export struct ElementHorizontalDivider {
  @Param thickness: number = 1
  @Param color: ResourceColor = $r('app.color.compound_separator_secondary')

  build() {
    Divider().strokeWidth(this.thickness).color(this.color)
  }
}
