import { wikiTheme } from '../configuration/WikiTheme'
import { OnboardingPageView } from '../configuration/components/OnboardingPageView/OnboardingPageView'

@Builder
export function SuggestedEditsImageRecsOnboardingPageBuilder() {
  SuggestedEditsImageRecsOnboardingPage()
}

@ComponentV2
export struct SuggestedEditsImageRecsOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private landscape: boolean = false

  private description(): string {
    const resources = this.getUIContext().getHostContext()!.resourceManager
    return resources.getStringSync($r('app.string.image_recommendation_onboarding_2').id) +
      '\n\n' + resources.getStringSync($r('app.string.image_recommendation_onboarding_3').id)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          if (this.landscape) {
            OnboardingPageView({
              centeredImage: $r('app.media.illustration_add_images'),
              imageSize: 360,
              landscape: this.landscape
            }).layoutWeight(1).clip(true)
          }
          Scroll() {
            OnboardingPageView({
              centeredImage: this.landscape ? undefined : $r('app.media.illustration_add_images'),
              imageSize: 360,
              landscape: this.landscape,
              primaryText: $r('app.string.image_recommendation_onboarding_1'),
              secondaryText: this.description(),
              tertiaryText: $r('app.string.image_recommendation_onboarding_4')
            })
          }
          .layoutWeight(1)
          .height('100%')
          .align(Alignment.Center)
          .scrollBar(BarState.Auto)
        }
        .width('100%')
        .layoutWeight(1)

        Divider().strokeWidth(0.5).color(wikiTheme.border)
        Row() {
          Button($r('app.string.onboarding_get_started'), { type: ButtonType.Normal })
            .backgroundColor(Color.Transparent)
            .fontColor(wikiTheme.progressive)
            .fontWeight(FontWeight.Medium)
            .fontSize(16)
            .height(48)
            .padding({ left: 16, right: 16 })
            .onClick(() => this.pathStack.pop(true, true))
        }
        .width('100%')
        .justifyContent(FlexAlign.End)
      }
      .width('100%')
      .height('100%')
      .onAreaChange((_previous: Area, current: Area) => {
        this.landscape = Number(current.width) > Number(current.height)
      })
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}
