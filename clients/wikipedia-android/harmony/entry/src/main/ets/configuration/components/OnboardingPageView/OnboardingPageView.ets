import { wikiTheme } from '../../WikiTheme'
import { HtmlText } from '../HtmlText/HtmlText'

@ComponentV2
export struct OnboardingPageView {
  @Param centeredImage: Resource | undefined = undefined
  @Param primaryText: ResourceStr | undefined = undefined
  @Param secondaryText: string | undefined = undefined
  @Param tertiaryText: ResourceStr | undefined = undefined
  @Param dataType: string | undefined = undefined
  @Param pageBackground: Resource | undefined = undefined
  @Param imageSize: number = 0
  @Param patrollerTasksButtons: boolean = false
  @Param landscape: boolean = false
  @Event onLinkClick?: (url: string) => void
  @Event onListActionButtonClicked?: () => void
  @BuilderParam tasks?: () => void

  build() {
    Column() {
      if (this.centeredImage) {
        Image(this.centeredImage).width(this.imageSize > 0 ? this.imageSize : '100%')
          .objectFit(ImageFit.Contain).autoResize(true)
      }
      if (this.primaryText) {
        Text(this.primaryText).fontSize(20).lineHeight(28).fontWeight(FontWeight.Bold)
          .textAlign(this.landscape ? TextAlign.Center : TextAlign.Start).fontColor(wikiTheme.primary)
          .width('100%').margin({ bottom: 12 })
      }
      if (this.secondaryText) {
        HtmlText({ text: this.secondaryText, linkInteractionListener: this.onLinkClick,
          textAlign: this.landscape ? TextAlign.Center : TextAlign.Start,
          style: { size: 16 }, color: wikiTheme.secondary, lineHeight: 24 })
      }
      if (this.tertiaryText) {
        Text(this.tertiaryText).fontSize(12).fontColor(this.landscape ? wikiTheme.secondary : wikiTheme.placeholder)
          .width('100%').textAlign(this.landscape ? TextAlign.Center : TextAlign.Start)
          .margin({ top: 40 }).onClick(this.onListActionButtonClicked)
      }
      if (this.patrollerTasksButtons && this.tasks) {
        this.tasks()
      }
    }.width('100%').padding(16).alignItems(this.landscape ? HorizontalAlign.Center : HorizontalAlign.Start)
      .backgroundImage(this.pageBackground).backgroundImageSize(ImageSize.Cover)
  }
}
