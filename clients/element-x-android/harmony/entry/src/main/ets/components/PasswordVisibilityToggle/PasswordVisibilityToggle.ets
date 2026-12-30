import { tintFilter } from '../IconTint'
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/PasswordVisibilityToggle.kt
@ComponentV2
export struct ElementPasswordVisibilityToggle {
  @Param visible: boolean = false
  @Event onToggle: () => void = () => {}

  build() {
    Image(this.visible ? $r('app.media.ic_compound_visibility_on') : $r('app.media.ic_compound_visibility_off'))
      .width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      .accessibilityText(this.visible ? $r('app.string.a11y_hide_password') : $r('app.string.a11y_show_password')).accessibilityDescription(this.visible ? $r('app.string.a11y_hide_password') : $r('app.string.a11y_show_password'))
      .onClick(() => this.onToggle())
  }
}
