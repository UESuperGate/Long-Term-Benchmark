import { tintFilter } from '../IconTint'
import { withAlphaOf } from '../ThemeColor'
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/Button.kt
@ComponentV2
export struct ElementButton {
  @Param fullWidth: boolean = false
  @Param text: ResourceStr = ''
  @Event uiOnClick: () => void = () => {}
  @Param uiEnabled: boolean = true
  @Param uiSize: string = 'Large'
  @Param showProgress: boolean = false
  @Param destructive: boolean = false
  @Param leadingIcon?: Resource = undefined
  @Param variant: string = 'Filled'
  @Param contentColor?: ResourceColor = undefined
  private fill(): ResourceColor {
    if (this.destructive) {
      return this.uiEnabled ? $r('app.color.compound_bg_critical_primary') :
        withAlphaOf($r('app.color.compound_bg_critical_primary'), 0.5)
    }
    return this.uiEnabled ? $r('app.color.compound_bg_action_primary_rest') : $r('app.color.compound_bg_action_primary_disabled')
  }

  private ink(): ResourceColor {
    if (this.variant === 'Filled') return $r('app.color.compound_text_on_solid_primary')
    if (this.destructive) return this.uiEnabled ? $r('app.color.compound_text_critical_primary') :
      withAlphaOf($r('app.color.compound_text_critical_primary'), 0.5)
    if (!this.uiEnabled) return $r('app.color.compound_text_disabled')
    return this.contentColor ?? $r('app.color.compound_text_primary')
  }

  private insets(): Padding {
    const small = this.uiSize === 'Small'
    const medium = this.uiSize.startsWith('Medium')
    const vertical = small ? 5 : medium ? 10 : 13
    const low = this.uiSize.endsWith('LowPadding')
    const text = this.variant === 'Text'
    const right = low ? 4 : small ? 16 : text ? (medium && !this.leadingIcon ? 12 : 16) : medium ? 24 : 32
    const left = low || !this.leadingIcon ? right : small ? 8 : text ? 12 : right - 8
    return { top: vertical, bottom: vertical, left: left, right: right }
  }

  build() {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: 8 }) {
        if (this.showProgress) {
          LoadingProgress().width(20).height(20).color(this.ink())
        } else if (this.leadingIcon) {
          Image(this.leadingIcon).width(20).height(20).supportSvg2(true).colorFilter(tintFilter(this.ink()))
        }
        Text(this.text).fontSize(this.uiSize === 'Small' ? 14 : 16).fontWeight(FontWeight.Medium)
          .fontColor(this.ink()).textAlign(TextAlign.Center).flexShrink(1)
      }
    }
    .width(this.fullWidth ? '100%' : 'auto')
    .constraintSize({ minHeight: this.uiSize === 'Small' ? 32 : this.uiSize.startsWith('Medium') ? 40 : 48, minWidth: 58 })
    .padding(this.insets())
    .backgroundColor(this.variant === 'Filled' ? this.fill() : Color.Transparent)
    .border({ width: this.variant === 'Outlined' ? 1 : 0, color: this.destructive ?
      $r('app.color.compound_border_critical_primary') : $r('app.color.compound_border_interactive_secondary') })
    .enabled(this.uiEnabled && !this.showProgress)
    .onClick(() => this.uiOnClick())
  }
}
