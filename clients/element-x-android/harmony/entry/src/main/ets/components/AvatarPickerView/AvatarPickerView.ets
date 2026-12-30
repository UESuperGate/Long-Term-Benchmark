import { ElementAvatar } from '../Avatar/Avatar'
import { AvatarData } from '../Avatar/AvatarModels'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/AvatarPickerView.kt
@ComponentV2
export struct ElementAvatarPickerView {
  @Param state?: Object = undefined
  @Event uiOnClick?: () => void
  @Param onClickLabel?: string = undefined
  @Param uiEnabled: boolean = true

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      ElementAvatar({ avatarData: this.state as AvatarData, forcedAvatarSize: 80 })
      Image($r('app.media.ic_compound_edit')).width(30).height(30).padding(5).backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(15)
        .border({ radius: 15, width: 1, color: $r('app.color.compound_border_interactive_secondary') })
    }.accessibilityText(this.onClickLabel ?? 'Edit avatar').accessibilityDescription(this.onClickLabel ?? 'Edit avatar').enabled(this.uiEnabled).onClick(() => this.uiOnClick?.())
  }
}
