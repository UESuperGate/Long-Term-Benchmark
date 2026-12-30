import { ElementButton } from '../Button/Button'
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/JoinButton.kt
@ComponentV2
export struct ElementJoinButton {
  @Param showProgress: boolean = false
  @Event uiOnClick: () => void = () => {}

  build() {
    ElementButton({ text: $r('app.string.action_join'), uiSize: 'LargeLowPadding', variant: 'Text',
      contentColor: $r('app.color.compound_text_action_accent'), uiOnClick: this.uiOnClick, showProgress: this.showProgress })
  }
}
