import { wikiTheme } from '../../../configuration/WikiTheme'

@ComponentV2
export struct EditSectionActivityDialog {
  @Event onConfirmAbandon: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  build() {
    Column() {
      Text($r('app.string.edit_abandon_confirm'))
        .fontSize(16).fontColor(wikiTheme.primary).width('100%')
      Row({ space: 8 }) {
        Button($r('app.string.edit_abandon_confirm_no'))
          .fontSize(14).fontColor(wikiTheme.progressive).backgroundColor(Color.Transparent)
          .onClick(() => this.onDismiss())
        Button($r('app.string.edit_abandon_confirm_yes'))
          .fontSize(14).fontColor(wikiTheme.progressive).backgroundColor(Color.Transparent)
          .onClick(() => this.onConfirmAbandon())
      }.width('100%').justifyContent(FlexAlign.End).margin({ top: 24 })
    }.width('100%').padding(24).alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.paper).borderRadius(28).constraintSize({ maxWidth: 560 })
  }
}
