import { tintFilter } from '../IconTint'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/molecules/IconTitleSubtitleMolecule.kt
@ComponentV2
export struct ElementIconTitleSubtitleMolecule {
  @Param title?: string = undefined
  @Param subTitle?: string = undefined
  @Param iconStyle?: Object = undefined
  @Param showBetaLabel: boolean = false

  build() {
    Column() {
      if (this.iconStyle) {
        Image(this.iconStyle as Resource).width(40).height(40).margin({ bottom: 16 }).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      }
      Text(this.title ?? '').fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary')).textAlign(TextAlign.Center)
      if (this.subTitle) {
        Text(this.subTitle).fontSize(16).fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center).margin({ top: 8 })
      }
    }.width('100%')
  }
}
