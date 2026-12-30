import { wikiTheme } from '../../../configuration/WikiTheme'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'

@ComponentV2
export struct PageActivityDialog {
  @Require @Param qNumber: string
  @Param historyScheme: string = 'https'
  @Event onOpenLink: (url: string) => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(resource: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(resource.id)
  }

  private guideReason(): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(
      $r('app.string.description_edit_revert_reason1').id,
      this.str($r('app.string.wikidata_description_guide_url')))
  }

  private historyReason(): string {
    const uri = this.historyScheme + '://m.wikidata.org/wiki/Special:History/' + encodeURIComponent(this.qNumber)
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(
      $r('app.string.description_edit_revert_history').id, uri)
  }

  build() {
    Column() {
      Text($r('app.string.notification_reverted_title'))
        .fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        .width('100%').padding({ left: 24, right: 24, top: 24 })
      Scroll() {
        Column({ space: 16 }) {
          Text($r('app.string.description_edit_revert_subtitle'))
            .fontSize(16).lineHeight(20).fontColor(wikiTheme.primary).width('100%')
          Text($r('app.string.description_edit_revert_intro'))
            .fontSize(16).lineHeight(20).fontColor(wikiTheme.primary).width('100%')
          Row() {
            Text('•').fontSize(16).fontColor(wikiTheme.primary).width(16)
            HtmlText({ text: this.guideReason(), style: { size: 16 }, lineHeight: 20,
              linkInteractionListener: (url: string) => this.onOpenLink(url) }).layoutWeight(1)
          }.width('100%').alignItems(VerticalAlign.Top)
          Row() {
            Text('•').fontSize(16).fontColor(wikiTheme.primary).width(16)
            Text($r('app.string.description_edit_revert_reason2'))
              .fontSize(16).lineHeight(20).fontColor(wikiTheme.primary).layoutWeight(1)
          }.width('100%').alignItems(VerticalAlign.Top)
          HtmlText({ text: this.historyReason(), style: { size: 16 }, lineHeight: 20,
            linkInteractionListener: (url: string) => this.onOpenLink(url) }).width('100%')
        }.width('100%').padding(24).alignItems(HorizontalAlign.Start)
      }.width('100%').align(Alignment.TopStart)
      Row() {
        Button($r('app.string.reverted_edit_dialog_ok_button_text'))
          .fontSize(14).fontColor(wikiTheme.progressive).backgroundColor(Color.Transparent)
          .onClick(() => this.onDismiss())
      }.width('100%').justifyContent(FlexAlign.End).padding({ left: 24, right: 24, bottom: 16 })
    }.width('100%').backgroundColor(wikiTheme.paper).borderRadius(28)
      .alignItems(HorizontalAlign.Start).constraintSize({ maxWidth: 560 })
  }
}
