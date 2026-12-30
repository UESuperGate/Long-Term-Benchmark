import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct WikiCard {
  @Param hasBorder: boolean = false
  @Param elevation: number = 8
  @Param containerColor: ResourceColor = wikiTheme.paper
  @Param contentColor: ResourceColor = wikiTheme.paper
  @Param borderOptions: BorderOptions | undefined = undefined
  @Param shape: number = 12
  @Event action?: () => void
  @BuilderParam content: () => void
  @Param cardWidth: Length = '100%'

  build() {
    Column() {
      this.content()
    }.width(this.cardWidth).backgroundColor(this.containerColor).border(this.hasBorder ? { width: 0.5, color: wikiTheme.border } : this.borderOptions).borderRadius(this.shape)
    .shadow({ radius: wikiTheme.mode === 1 || wikiTheme.mode === 2 ? 0 : this.elevation, color: $r('app.color.gray300') })
    .clip(true).onClick(this.action).hitTestBehavior(this.action ? HitTestMode.Default : HitTestMode.None)
  }
}
