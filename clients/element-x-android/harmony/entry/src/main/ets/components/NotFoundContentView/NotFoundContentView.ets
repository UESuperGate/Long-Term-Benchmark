import { tintFilter } from '../IconTint'
// Implementation: MessagesPage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/media/contentvalidation/NotFoundContentView.kt
@ComponentV2
export struct ElementNotFoundContentView {
  @Param contentPadding?: Padding = undefined
  @Event onTextLayout?: (arg0: Object) => void


  build() {
    Row({ space: 8 }) {
      Image($r('app.media.ic_compound_error_solid')).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_critical_primary'))).width(20).height(20)
      Column({ space: 4 }) {
        Text($r('app.string.content_scanner_not_found_title')).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_critical_primary'))
        Text($r('app.string.content_scanner_not_found')).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          .onAreaChange((_, area) => this.onTextLayout?.(area))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').padding(this.contentPadding ?? 0)
  }
}
