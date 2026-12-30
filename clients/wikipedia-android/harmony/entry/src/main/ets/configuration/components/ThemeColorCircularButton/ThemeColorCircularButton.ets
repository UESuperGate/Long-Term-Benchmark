import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct ThemeColorCircularButton {
  @Event action?: () => void
  @Param text: string = 'Aa'
  @Param buttonSize: number = 40
  @Param defaultBackgroundColor: ResourceColor = wikiTheme.paper
  @Param selectedBackgroundColor: ResourceColor = wikiTheme.background
  @Param buttonBorderColor: ResourceColor = wikiTheme.progressive
  @Param textColor: ResourceColor = wikiTheme.primary
  @Param rippleColor: ResourceColor = Color.Transparent
  @Param isSelected: boolean = false

  build() {
    Button(this.text, { type: ButtonType.Circle }).width(this.buttonSize).height(this.buttonSize)
      .padding(0).backgroundColor(this.isSelected ? this.selectedBackgroundColor : this.defaultBackgroundColor)
      .fontColor(this.textColor).border({ width: this.isSelected ? 2 : 0, color: this.buttonBorderColor })
      .stateEffect(this.rippleColor !== Color.Transparent).onClick(this.action)
  }
}
