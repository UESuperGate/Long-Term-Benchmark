import { ColorMetrics } from '@kit.ArkUI'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { OnboardingPageView } from '../configuration/components/OnboardingPageView/OnboardingPageView'

@Builder
export function SuggestedEditsRecentEditsOnboardingPageBuilder() {
  SuggestedEditsRecentEditsOnboardingPage()
}

@ComponentV2
export struct SuggestedEditsRecentEditsOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  private pager: SwiperController = new SwiperController()
  @Local private page: number = 0
  @Local private landscape: boolean = false

  private taskBackground(): Resource {
    const dark = ColorMetrics.resourceColor(wikiTheme.progressive).red ===
      ColorMetrics.resourceColor($r('app.color.blue300')).red
    return dark ? $r('app.color.blue600_30') : $r('app.color.blue300_15')
  }

  @Builder
  task(icon: Resource, title: Resource, description: Resource) {
    Row({ space: 20 }) {
      Image(icon).width(36).height(36).padding(8).borderRadius(18)
        .backgroundColor(this.taskBackground()).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
        .accessibilityLevel('no')
      Column({ space: 6 }) {
        Text(title).fontSize(16).lineHeight(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        Text(description).fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').alignItems(VerticalAlign.Top).margin({ top: 24 })
  }

  @Builder
  tasks() {
    Column() {
      this.task($r('app.media.ic_heart_24'), $r('app.string.patroller_onboarding_two_thank_title'),
        $r('app.string.patroller_onboarding_two_thank_content'))
      this.task($r('app.media.ic_star_24'), $r('app.string.patroller_onboarding_two_watch_title'),
        $r('app.string.patroller_onboarding_two_watch_content'))
      this.task($r('app.media.ic_notification_user_talk'), $r('app.string.patroller_onboarding_two_talk_title'),
        $r('app.string.patroller_onboarding_two_talk_content'))
      this.task($r('app.media.ic_undo_themed_24dp'), $r('app.string.patroller_onboarding_two_undo_title'),
        $r('app.string.patroller_onboarding_two_undo_content'))
    }.width('100%').padding({ bottom: 8 })
  }

  @Builder
  slide(first: boolean) {
    Row() {
      if (this.landscape) {
        Stack() {
          if (first) {
            OnboardingPageView({ centeredImage: $r('app.media.illustration_patroller_tasks'), imageSize: 260,
              landscape: this.landscape })
          }
        }.layoutWeight(1).height('100%').clip(true)
      }
      Scroll() {
        if (first) {
          OnboardingPageView({
            centeredImage: this.landscape ? undefined : $r('app.media.illustration_patroller_tasks'),
            imageSize: 260,
            landscape: this.landscape,
            primaryText: $r('app.string.patroller_onboarding_one_title'),
            secondaryText: this.getUIContext().getHostContext()!.resourceManager
              .getStringSync($r('app.string.patroller_onboarding_one_content').id)
          })
        } else {
          // The Android layout-land variant omits the patroller task container.
          OnboardingPageView({
            primaryText: $r('app.string.patroller_onboarding_two_title'),
            landscape: this.landscape,
            patrollerTasksButtons: !this.landscape,
            tasks: this.tasks.bind(this)
          })
        }
      }.layoutWeight(1).height('100%').align(Alignment.Center)
    }.width('100%').height('100%')
  }

  @Builder
  dot(index: number) {
    Row() {
      Circle().width(8).height(8).fill(this.page === index ? wikiTheme.progressive : wikiTheme.border)
    }.padding({ left: 8, right: 8 }).height(48)
    .accessibilityText($r('app.string.content_description_for_page_indicator', index + 1, 2))
    .accessibilityDescription($r('app.string.content_description_for_page_indicator', index + 1, 2))
    .accessibilityGroup(true)
    .onClick(() => this.pager.changeIndex(index, true))
  }

  @Builder
  control(label: Resource, skip: boolean) {
    Button(label, { type: ButtonType.Normal })
      .height(48).padding({ left: 16, right: 16 }).backgroundColor(Color.Transparent)
      .fontSize(16).fontWeight(FontWeight.Medium).fontColor(skip ? wikiTheme.placeholder : wikiTheme.progressive)
      .onClick(() => {
        if (skip || this.page === 1) {
          this.pathStack.pop(true, true)
        } else {
          this.pager.showNext()
        }
      })
  }

  build() {
    NavDestination() {
      Column() {
        Swiper(this.pager) {
          this.slide(true)
          this.slide(false)
        }.width('100%').layoutWeight(1).loop(false).indicator(false)
        .onChange((index: number) => { this.page = index })
        Divider().strokeWidth(0.5).color(wikiTheme.border)
        Stack({ alignContent: Alignment.Center }) {
          Row() {
            if (this.page === 0) {
              this.control($r('app.string.onboarding_skip'), true)
            }
            Blank()
            if (this.page === 0) {
              this.control($r('app.string.onboarding_continue'), false)
            } else {
              this.control($r('app.string.onboarding_get_started'), false)
            }
          }.width('100%')
          Row() {
            this.dot(0)
            this.dot(1)
          }
        }.width('100%')
      }.width('100%').height('100%')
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
