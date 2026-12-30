import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct AppTextButton {
  @Event action?: () => void
  @Param isEnabled: boolean = true
  @Param buttonBackground: ResourceColor = Color.Transparent
  @Param contentColor: ResourceColor = wikiTheme.progressive
  @Param disabledContainerColor: ResourceColor = wikiTheme.inactive
  @Param disabledContentColor: ResourceColor = wikiTheme.paper
  @BuilderParam content: () => void

  build() {
    Button({ type: ButtonType.Capsule }) {
      this.content()
    }.constraintSize({ minWidth: 58, minHeight: 40 }).padding({ top: 8, bottom: 8, left: 12, right: 12 })
    .backgroundColor(this.isEnabled ? this.buttonBackground : this.disabledContainerColor)
    .fontColor(this.isEnabled ? this.contentColor : this.disabledContentColor).enabled(this.isEnabled).onClick(this.action)
  }
}
