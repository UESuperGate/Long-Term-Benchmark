import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct SettingsSection {
  @Param title: ResourceStr = ''
  @BuilderParam content: () => void

  build() {
    Column() {
      Text(this.title).fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
        .padding({ left: 16, right: 16, bottom: 8 })
      this.content()
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
