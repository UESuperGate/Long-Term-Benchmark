import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct TwoButtonBottomBar {
  @Param primaryButtonText: ResourceStr = ''
  @Param secondaryButtonText: ResourceStr = ''
  @Event onPrimaryOnClick: () => void = () => {}
  @Event onSecondaryOnClick: () => void = () => {}

  build() {
    Row({ space: 24 }) {
      Button(this.secondaryButtonText).layoutWeight(1).fontSize(14).fontColor(wikiTheme.progressive)
        .backgroundColor(wikiTheme.paper).border({ width: 1, color: wikiTheme.border }).onClick(this.onSecondaryOnClick)
        .constraintSize({ minHeight: 40, minWidth: 58 }).padding({ left: 24, right: 24, top: 8, bottom: 8 })
      Button(this.primaryButtonText).layoutWeight(1).fontSize(14).fontColor(wikiTheme.paper)
        .backgroundColor(wikiTheme.progressive).onClick(this.onPrimaryOnClick)
        .constraintSize({ minHeight: 40, minWidth: 58 }).padding({ left: 24, right: 24, top: 8, bottom: 8 })
    }.width('100%')
  }
}
