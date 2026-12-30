import { common } from '@kit.AbilityKit'
import { elementTheme } from '../components/ElementTheme'
import { ElementHeaderFooterPage } from '../components/HeaderFooterPage/HeaderFooterPage'
import { ElementOnboardingBackground } from '../components/OnboardingBackground/OnboardingBackground'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementClickableLinkText } from '../components/ClickableLinkText/ClickableLinkText'
import { ElementVisualList } from '../components/VisualList/VisualList'
import { ElementButtonColumnMolecule } from '../components/ButtonColumnMolecule/ButtonColumnMolecule'
import { ElementButton } from '../components/Button/Button'
import { AnalyticsOptInPageViewModel } from './viewmodel/AnalyticsOptInPageViewModel'

@Builder
export function AnalyticsOptInPageBuilder() {
  AnalyticsOptInPage()
}

@ComponentV2
export struct AnalyticsOptInPage {
  @Local private vm: AnalyticsOptInPageViewModel = new AnalyticsOptInPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private label(id: Resource, argument?: Resource): string {
    const resources = this.getUIContext().getHostContext()!.resourceManager
    return argument ? resources.getStringSync(id.id, resources.getStringSync(argument.id)) :
      resources.getStringSync(id.id)
  }

  @LocalBuilder
  backdrop() {
    ElementOnboardingBackground()
  }

  @LocalBuilder
  intro() {
    Column() {
      ElementIconTitleSubtitleMolecule({
        title: this.label($r('app.string.screen_analytics_prompt_title'), $r('app.string.app_name')),
        subTitle: this.label($r('app.string.screen_analytics_prompt_help_us_improve')),
        iconStyle: $r('app.media.ic_compound_chart')
      }).padding({ top: 60, bottom: 28 })
      if (this.vm.policyLink.length > 0) {
        ElementClickableLinkText({
          text: this.label($r('app.string.screen_analytics_prompt_read_terms'),
            $r('app.string.screen_analytics_prompt_read_terms_content_link')),
          linkify: false,
          linkAnnotationTag: 'link',
          style: { size: 16 },
          color: $r('app.color.compound_text_secondary'),
          uiOnClick: () => this.vm.openPolicy(this.getUIContext().getHostContext() as common.UIAbilityContext)
        }).padding(8)
      }
    }.width('100%')
  }

  @LocalBuilder
  disclosures() {
    Column() {
      Blank().layoutWeight(3)
      ElementVisualList({
        items: this.vm.items,
        iconTint: $r('app.color.compound_icon_success_primary'),
        textStyle: { size: 16, weight: FontWeight.Medium }
      })
      Blank().layoutWeight(7)
    }.width('100%').height('100%')
  }

  @LocalBuilder
  actions() {
    Column() {
      ElementButtonColumnMolecule() {
      ElementButton({
        text: $r('app.string.action_ok'), fullWidth: true,
        uiOnClick: () => this.vm.complete(true, this.pathStack,
          this.getUIContext().getHostContext() as common.UIAbilityContext)
      })
      ElementButton({
        text: $r('app.string.action_not_now'), fullWidth: true, variant: 'Text', uiSize: 'Medium',
        uiOnClick: () => this.vm.complete(false, this.pathStack,
          this.getUIContext().getHostContext() as common.UIAbilityContext)
      })
      }
    }.padding({ left: 16, right: 16, top: 16 })
  }

  build() {
    NavDestination() {
      ElementHeaderFooterPage({
        containerColor: elementTheme.canvas(),
        contentPadding: { top: 20, left: 20, right: 20, bottom: 20 },
        backdropBuilder: this.backdrop,
        header: this.intro,
        content: this.disclosures,
        footer: this.actions
      })
    }
    .hideTitleBar(true)
    .backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      void this.vm.skipWhenAnswered(this.pathStack,
        this.getUIContext().getHostContext() as common.UIAbilityContext)
    })
    .onBackPressed(() => {
      this.vm.complete(false, this.pathStack,
        this.getUIContext().getHostContext() as common.UIAbilityContext)
      return true
    })
  }
}
