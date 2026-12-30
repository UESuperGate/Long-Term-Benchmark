import { tintFilter } from '../IconTint'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/SpaceInfoRow.kt
@ComponentV2
export struct ElementSpaceInfoRow {
  @Param leftText?: string = undefined
  @Param rightText?: string = undefined
  @Param iconVector?: Resource = undefined

  build() {
    Row({ space: 4 }) {
      if (this.iconVector) { Image(this.iconVector).width(16).height(16).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_tertiary'))) }
      Text(this.leftText ?? '').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      if (this.rightText) { Text(this.rightText).fontSize(14).fontColor($r('app.color.compound_text_secondary')) }
    }
  }
}
