// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/DisplayNameWithStatus.kt
@ComponentV2
export struct ElementDisplayNameWithStatus {
  @Param name?: string = undefined
  @Param status?: Object = undefined
  @Param style?: Font = undefined
  @Param nameColor?: ResourceColor = undefined
  @Param nameFontStyle?: Object = undefined

  build() {
    Row({ space: 4 }) {
      Text(this.name ?? '').font(this.style ?? { size: 16 }).fontColor(this.nameColor ?? $r('app.color.compound_text_primary'))
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
      if (typeof this.status === 'string') { Text(this.status).fontColor($r('app.color.compound_text_secondary')) }
    }.width('100%')
  }
}
