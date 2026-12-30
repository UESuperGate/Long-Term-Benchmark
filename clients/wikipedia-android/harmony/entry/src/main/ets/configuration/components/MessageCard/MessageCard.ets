import { wikiTheme } from '../../WikiTheme'
import { WikiCard } from '../WikiCard/WikiCard'
import { HtmlText } from '../HtmlText/HtmlText'

@ComponentV2
export struct MessageCard {
  @Param label: ResourceStr | undefined = undefined
  @Param title: ResourceStr | undefined = undefined
  @Param message: string = ''
  @Param imageRes: Resource | undefined = undefined
  @Param positiveButtonText: ResourceStr | undefined = undefined
  @Param negativeButtonText: ResourceStr | undefined = undefined
  @Event onPositiveButtonClick?: () => void
  @Event onNegativeButtonClick?: () => void
  @Event onContainerClick?: () => void

  build() {
    WikiCard({ action: this.onContainerClick }) {
      Column() {
        if (this.imageRes) {
          Image(this.imageRes).width('100%').objectFit(ImageFit.Contain)
        }
        if (this.label) {
          Text(this.label).fontSize(12).fontColor(wikiTheme.secondary).height(24)
            .padding({ left: 8, right: 8 }).border({ width: 1, color: wikiTheme.border, radius: 6 }).margin({ bottom: 16 })
        }
        if (this.title) {
          Text(this.title).fontSize(20).lineHeight(28).fontColor(wikiTheme.primary).margin({ bottom: 12 })
        }
        HtmlText({ text: this.message })
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End }) {
          if (this.negativeButtonText) {
            Button(this.negativeButtonText).fontSize(16).backgroundColor(Color.Transparent)
              .fontColor(wikiTheme.progressive).onClick(this.onNegativeButtonClick).margin({ right: 8, top: 8 })
          }
          if (this.positiveButtonText) {
            Button(this.positiveButtonText).fontSize(16).backgroundColor(wikiTheme.progressive)
              .fontColor(wikiTheme.paper).onClick(this.onPositiveButtonClick).margin({ top: 8 })
          }
        }
      }.alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16, top: 16, bottom: 8 })
    }
  }
}
