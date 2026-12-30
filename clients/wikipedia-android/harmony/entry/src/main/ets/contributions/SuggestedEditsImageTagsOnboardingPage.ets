import { ConfigurationConstant } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { OnboardingPageView } from '../configuration/components/OnboardingPageView/OnboardingPageView'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

@Builder
export function SuggestedEditsImageTagsOnboardingPageBuilder() {
  SuggestedEditsImageTagsOnboardingPage()
}

@ComponentV2
export struct SuggestedEditsImageTagsOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private landscape: boolean = false

  private illustration(): Resource {
    const dark = wikiTheme.followSystem ?
      this.getUIContext().getHostContext()?.resourceManager.getConfigurationSync().colorMode === 0 :
      wikiTheme.mode === 1 || wikiTheme.mode === 2
    return dark ? $r('app.media.ic_image_tags_onboarding_dark') : $r('app.media.ic_image_tags_onboarding_light')
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          OnboardingPageView({
            centeredImage: this.illustration(),
            imageSize: 160,
            landscape: this.landscape,
            primaryText: $r('app.string.suggested_edits_image_tags_onboarding_title'),
            secondaryText: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
              $r('app.string.suggested_edits_image_tags_onboarding_text').id),
            tertiaryText: $r('app.string.suggested_edits_image_tags_onboarding_note')
          })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Center)

        Divider().strokeWidth(0.5).color(wikiTheme.border)
        Row() {
          Button($r('app.string.onboarding_get_started'), { type: ButtonType.Normal })
            .fontSize(16)
            .fontColor(wikiTheme.progressive)
            .backgroundColor(Color.Transparent)
            .constraintSize({ minHeight: 48 })
            .padding({ left: 16, right: 16 })
            .onClick(() => {
              const context = this.getUIContext().getHostContext() as common.UIAbilityContext
              const prefs = preferences.getPreferencesSync(context, { name: `${context.applicationInfo.name}_preferences` })
              prefs.putSync('imageTagsOnboardingShown', false)
              prefs.flush()
              this.pathStack.pop(true, true)
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.End)
      }
      .width('100%')
      .height('100%')
      .onAreaChange((_old: Area, area: Area) => {
        this.landscape = Number(area.width) > Number(area.height)
      })
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}
