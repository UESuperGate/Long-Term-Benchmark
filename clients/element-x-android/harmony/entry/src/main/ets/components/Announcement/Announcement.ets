import { ElementButton } from '../Button/Button'
import { tintFilter } from '../IconTint'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/Announcement.kt
@ComponentV2
export struct ElementAnnouncement {
  @Param title?: string = undefined
  @Param description?: string = undefined
  @Param type?: Object = undefined

  @Param action?: ResourceStr = undefined
  @Event onDismiss?: () => void
  @Event onAction?: () => void
  build() {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        Image(this.type === 'Error' ? $r('app.media.ic_compound_error_solid') : $r('app.media.ic_compound_info')).width(20).height(20).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
        Column({ space: 4 }) {
          Text(this.title ?? '').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary'))
          if (this.description) { Text(this.description).fontSize(14).fontColor($r('app.color.compound_text_secondary')) }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        if (this.onDismiss) { Image($r('app.media.ic_compound_close')).width(24).height(24).accessibilityText($r('app.string.action_close')).accessibilityDescription($r('app.string.action_close')).onClick(() => this.onDismiss?.()) }
      }.width('100%').alignItems(VerticalAlign.Top)
      if (this.action) { ElementButton({ text: this.action, uiSize: 'MediumLowPadding', uiOnClick: () => this.onAction?.() }) }
    }.alignItems(HorizontalAlign.End).padding(16).borderRadius(12).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
  }
}
