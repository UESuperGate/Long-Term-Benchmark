import { tintFilter } from '../IconTint'
// Implementation: MessagesPage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/IconColorButton.kt
@ComponentV2
export struct ElementIconColorButton {
  @Event uiOnClick?: () => void
  @Param imageVector?: Resource = undefined
  @Param contentDescription?: string = undefined
  @Param buttonSize?: Object = undefined
  @Param iconColorButtonStyle?: Object = undefined

  private diameter(): number {
    return this.buttonSize === 'Small' ? 20 : this.buttonSize === 'LargeLowPadding' ? 30 : 24
  }
  build() {
    Stack() {
      Image(this.imageVector).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_on_solid_primary')))
        .width(this.diameter()).height(this.diameter()).padding(this.diameter() === 30 ? 3 : 2)
        .backgroundColor(this.iconColorButtonStyle === 'Disabled' ? $r('app.color.compound_icon_disabled') :
          this.iconColorButtonStyle === 'Secondary' ? $r('app.color.compound_icon_secondary') : $r('app.color.compound_icon_primary')).borderRadius(15)
    }.width(48).height(48).accessibilityText(this.contentDescription ?? '').accessibilityDescription(this.contentDescription ?? '')
      .onClick(() => { if (this.iconColorButtonStyle !== 'Disabled') { this.uiOnClick?.() } })
  }
}
