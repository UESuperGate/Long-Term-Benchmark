import { ElementAsyncFailure } from '../AsyncFailure/AsyncFailure'
import { ElementAsyncIndicator } from '../AsyncIndicator/AsyncIndicator'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncIndicatorHost.kt
@ComponentV2
export struct ElementAsyncIndicatorHost {
  @Param state?: Object = undefined
  @Param enterTransition?: Object = undefined
  @Param exitTransition?: Object = undefined

  build() {
    if (this.state === 'Failure') { ElementAsyncFailure() }
    else if (this.state === 'Loading') { ElementAsyncIndicator() }
  }
}
