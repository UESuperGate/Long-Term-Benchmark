import { withAlphaOf } from '../ThemeColor'
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/background/OnboardingBackground.kt
@ComponentV2
export struct ElementOnboardingBackground {


  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height(220)
        .linearGradient({ direction: GradientDirection.Right, colors: [[$r('app.color.onboarding_green'), 0], [$r('app.color.onboarding_blue'), 1]] })
    
      Column().width('100%').height(220)
        .linearGradient({ direction: GradientDirection.Bottom, colors: [[$r('app.color.compound_bg_canvas_default'), 0], [withAlphaOf($r('app.color.compound_bg_canvas_default'), 0.5), 1]] })
    }.width('100%').height('100%').backgroundColor($r('app.color.compound_bg_canvas_default')).hitTestBehavior(HitTestMode.None)
  }
}
