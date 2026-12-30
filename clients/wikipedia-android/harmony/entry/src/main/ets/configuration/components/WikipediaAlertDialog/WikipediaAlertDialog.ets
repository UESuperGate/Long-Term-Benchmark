import { wikiTheme, WikiTheme } from '../../WikiTheme'

@ComponentV2
export struct WikipediaAlertDialog {
  @Param theme: WikiTheme = wikiTheme
  @Param title: ResourceStr = ''
  @Param titleTextAlign: TextAlign = TextAlign.Start
  @Param message: ResourceStr = ''
  @Param messageTextAlign: TextAlign = TextAlign.Start
  @BuilderParam image?: () => void
  @Param confirmButtonText: ResourceStr = ''
  @Param confirmButtonColor: ResourceColor = wikiTheme.progressive
  @Param dismissButtonText: ResourceStr | undefined = undefined
  @Param dismissButtonColor: ResourceColor = wikiTheme.progressive
  @Event onDismissRequest: () => void = () => {}
  @Event onConfirmButtonClick: () => void = () => {}
  @Event onDismissButtonClick?: () => void

  build() {
    Column({ space: 16 }) {
      if (this.image) {
        this.image()
      }
      Text(this.title).fontSize(24).fontColor(this.theme.primary).width('100%').textAlign(this.titleTextAlign)
      Text(this.message).fontSize(14).fontColor(this.theme.secondary).width('100%').textAlign(this.messageTextAlign)
      Row({ space: 8 }) {
        if (this.dismissButtonText) {
          Button(this.dismissButtonText).fontColor(this.dismissButtonColor).backgroundColor(Color.Transparent)
            .onClick(this.onDismissButtonClick ?? this.onDismissRequest)
        }
        Button(this.confirmButtonText).fontColor(this.confirmButtonColor).backgroundColor(Color.Transparent)
          .onClick(this.onConfirmButtonClick)
      }.width('100%').justifyContent(FlexAlign.End)
    }.padding(24).borderRadius(28).backgroundColor(this.theme.paper).constraintSize({ maxWidth: 560 })
  }
}
