import { ElementButton } from '../Button/Button'
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/LoadingButtonAtom.kt
@ComponentV2
export struct ElementLoadingButtonAtom {


  build() {
    ElementButton({ fullWidth: true, uiEnabled: false, text: $r('app.string.common_loading'), showProgress: true }).width('100%')
  }
}
