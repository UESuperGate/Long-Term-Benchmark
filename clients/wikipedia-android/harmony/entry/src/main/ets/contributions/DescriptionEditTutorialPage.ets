import { OnboardingPageView } from '../configuration/components/OnboardingPageView/OnboardingPageView'
import { wikiTheme } from '../configuration/WikiTheme'

interface PopStatus extends TutorialParams { resultCode: number }


interface TutorialParams {
  showAIOnBoarding?: boolean
}

@Builder
export function DescriptionEditTutorialPageBuilder() {
  DescriptionEditTutorialPage()
}

@ComponentV2
export struct DescriptionEditTutorialPage {
  private pathStack: NavPathStack = new NavPathStack()
  private pager: SwiperController = new SwiperController()
  private params: TutorialParams = {}
  @Local showAI: boolean = false
  @Local current: number = 0
  @Local landscape: boolean = false

  private complete(): void {
    this.pathStack.pop({ resultCode: -1, showAIOnBoarding: this.params.showAIOnBoarding } as PopStatus)
  }

  @Builder
  private slide(illustration: Resource, title: Resource, summary: Resource, index: number) {
    Row() {
      if (this.landscape) {
        OnboardingPageView({ centeredImage: illustration, imageSize: 260, landscape: this.landscape }).layoutWeight(1)
      }
      Scroll() {
        OnboardingPageView({
          centeredImage: this.landscape ? undefined : illustration,
          imageSize: 260,
          landscape: this.landscape,
          primaryText: title,
          secondaryText: this.getUIContext().getHostContext()?.resourceManager.getStringSync(summary.id),
          tertiaryText: index === (this.showAI ? 2 : 1) ? $r('app.string.description_edit_tutorial_promise') : undefined
        })
      }
      .align(Alignment.Center)
      .layoutWeight(1)
      .height('100%')
    }.width('100%').height('100%')
  }

  @Builder
  private dot(index: number) {
    Stack() {
      Circle().width(8).height(8).fill(this.current === index ? wikiTheme.progressive : wikiTheme.border)
    }
    .width(16).height(48)
    .onClick(() => this.pager.changeIndex(index, true))
  }

  @Builder
  private controls() {
    Divider().strokeWidth(0.5).color(wikiTheme.border)
    Stack() {
      Row() {
        if (this.current < (this.showAI ? 2 : 1)) {
          Button($r('app.string.onboarding_skip'), { type: ButtonType.Normal })
            .backgroundColor(Color.Transparent).fontColor(wikiTheme.placeholder)
            .fontSize(16).height(48).padding({ left: 16, right: 16 })
            .onClick(() => this.complete())
        }
        Blank()
        Button(this.current === (this.showAI ? 2 : 1) ?
          $r('app.string.description_edit_tutorial_button_label_start_editing') :
          $r('app.string.onboarding_continue'), { type: ButtonType.Normal })
          .backgroundColor(Color.Transparent).fontColor(wikiTheme.progressive)
          .fontSize(16).height(48).padding({ left: 16, right: 16 })
          .onClick(() => {
            if (this.current === (this.showAI ? 2 : 1)) {
              this.complete()
            } else {
              this.pager.showNext()
            }
          })
      }.width('100%')
      Row() {
        this.dot(0)
        this.dot(1)
        if (this.showAI) {
          this.dot(2)
        }
      }.accessibilityText($r('app.string.content_description_for_page_indicator',
        this.current + 1, this.showAI ? 3 : 2))
        .accessibilityDescription($r('app.string.content_description_for_page_indicator',
          this.current + 1, this.showAI ? 3 : 2))
    }.width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Swiper(this.pager) {
          this.slide($r('app.media.illustration_description_onboard_1'),
            $r('app.string.description_edit_tutorial_title_descriptions'),
            $r('app.string.description_edit_tutorial_title_descriptions_summary'), 0)
          this.slide($r('app.media.illustration_description_onboard_2'),
            $r('app.string.description_edit_tutorial_keep_it_short'),
            $r('app.string.description_edit_tutorial_keep_it_short_instructions'), 1)
          if (this.showAI) {
            this.slide($r('app.media.illustration_ai_article_descriptions'),
              $r('app.string.description_edit_tutorial_machine_suggestions_title'),
              $r('app.string.description_edit_tutorial_machine_suggestions_description'), 2)
          }
        }
        .width('100%').layoutWeight(1).indicator(false).loop(false)
        .onChange((index: number) => {
          this.current = index
          // TODO(data-layer): logOnboardingShown when the AI tutorial is first created.
        })
        this.controls()
      }
      .width('100%').height('100%')
      .onAreaChange((_old: Area, area: Area) => {
        this.landscape = Number(area.width) > Number(area.height)
      })
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.params = (ctx.pathInfo.param as TutorialParams) ?? {}
      this.showAI = this.params.showAIOnBoarding ?? false
    })
  }
}
