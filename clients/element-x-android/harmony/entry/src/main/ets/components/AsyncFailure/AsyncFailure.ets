import { ElementButton } from '../Button/Button'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncFailure.kt
@ComponentV2
export struct ElementAsyncFailure {
  @Param throwable?: Object = undefined
  @Event onRetry?: () => void

  build() {
    Column({ space: 24 }) {
      Text(this.throwable instanceof Error ? this.throwable.message : $r('app.string.error_unknown')).fontColor($r('app.color.compound_text_primary'))
      if (this.onRetry) { ElementButton({ text: $r('app.string.action_retry'), uiOnClick: () => this.onRetry?.() }) }
    }.padding(32)
  }
}
