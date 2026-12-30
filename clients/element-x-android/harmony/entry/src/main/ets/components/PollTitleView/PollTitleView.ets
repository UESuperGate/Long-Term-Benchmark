import { tintFilter } from '../IconTint'
// features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollTitleView.kt
@ComponentV2
export struct ElementPollTitleView {
  @Param title: string = ''
  @Param isPollEnded: boolean = false

  build() {
    Row({ space: 12 }) {
      Image(this.isPollEnded ? $r('app.media.ic_compound_polls_end') : $r('app.media.ic_compound_polls'))
        .width(22).height(22).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
        .accessibilityText(this.isPollEnded ? $r('app.string.a11y_poll_end') : $r('app.string.a11y_poll')).accessibilityDescription(this.isPollEnded ? $r('app.string.a11y_poll_end') : $r('app.string.a11y_poll'))
      Text(this.title).fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary')).flexShrink(1)
    }.alignItems(VerticalAlign.Top)
  }
}
