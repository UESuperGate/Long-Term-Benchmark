import { wikiTheme } from '../../WikiTheme'
import { HtmlText } from '../HtmlText/HtmlText'

@ComponentV2
export struct SettingsRow {
  @Param title: ResourceStr = ''
  @Param subtitle: string | undefined = undefined
  @Event action?: () => void
  @Event onSubtitleLinkClick?: (url: string) => void
  @BuilderParam trailingContent?: () => void

  build() {
    Row() {
      Column({ space: 4 }) {
        Text(this.title).fontSize(16).fontColor(wikiTheme.primary)
        if (this.subtitle) {
          HtmlText({ text: this.subtitle, color: wikiTheme.secondary, linkInteractionListener: this.onSubtitleLinkClick })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.trailingContent) {
        this.trailingContent()
      }
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 }).onClick(this.action)
    .hitTestBehavior(this.action ? HitTestMode.Default : HitTestMode.None)
  }
}
