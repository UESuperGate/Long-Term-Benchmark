import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct SectionHeader {
  @Param text: ResourceStr = ''

  build() {
    Text(this.text).width('100%').height(56).padding({ top: 8, left: 16, right: 16 })
      .fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.secondary)
  }
}
