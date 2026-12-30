import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { OnboardingListItem } from '../configuration/components/OnboardingListItem/OnboardingListItem'
import { TwoButtonBottomBar } from '../configuration/components/TwoButtonBottomBar/TwoButtonBottomBar'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { ReadingChallengeOnboardingPageViewModel } from './viewmodel/ReadingChallengeOnboardingPageViewModel'

interface ReadingChallengeOnboardingArgs {
  isLoggedIn?: boolean
}

@Builder
export function ReadingChallengeOnboardingPageBuilder() {
  ReadingChallengeOnboardingPage()
}

@ComponentV2
export struct ReadingChallengeOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ReadingChallengeOnboardingPageViewModel = new ReadingChallengeOnboardingPageViewModel()

  private close(): void {
    this.pathStack.pop()
  }

  private learnMore(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const url = context?.resourceManager.getStringSync($r('app.string.reading_challenge_learn_more')) ?? ''
    if (url) {
      context?.openLink(url).catch(() => {})
    }
  }

  private join(): void {
    if (this.vm.join()) {
      this.close()
    }
  }

  private login(): void {
    this.vm.showLoginDialog = false
    this.pathStack.replacePathByName('LoginPage', { login_request_source: 'READING_CHALLENGE' })
  }

  @Builder
  private loginDialog() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
        .hitTestBehavior(HitTestMode.Block)
      WikipediaAlertDialog({
        title: $r('app.string.reading_challenge_onboarding_prompt_title'),
        message: $r('app.string.reading_challenge_onboarding_prompt_message'),
        confirmButtonText: $r('app.string.reading_challenge_onboarding_prompt_login'),
        dismissButtonText: $r('app.string.reading_challenge_onboarding_prompt_no_thanks'),
        dismissButtonColor: wikiTheme.secondary,
        onDismissRequest: () => { this.vm.showLoginDialog = false },
        onConfirmButtonClick: () => this.login(),
        onDismissButtonClick: () => this.close()
      })
    }.width('100%').height('100%').alignContent(Alignment.Center)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Scroll() {
            Column() {
              Row() {
                Row().layoutWeight(1)
                Image($r('app.media.ic_close_black_24dp'))
                  .width(48).height(48).padding(12).supportSvg2(true)
                  .colorFilter(tintFilter(wikiTheme.primary))
                  .onClick(() => this.close())
                  .accessibilityDescription($r('app.string.dialog_close_description'))
              }.width('100%').justifyContent(FlexAlign.End).margin({ bottom: 12 })
              Text($r('app.string.reading_challenge_onboarding_header'))
                .fontSize(24).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
                .textAlign(TextAlign.Center).width('100%').margin({ bottom: 32 })
              OnboardingListItem({
                item: {
                  icon: $r('app.media.ic_contract_24dp'),
                  title: $r('app.string.reading_challenge_onboarding_read_title'),
                  subTitle: $r('app.string.reading_challenge_onboarding_read_subtitle',
                    this.vm.startDate, this.vm.endDate)
                }
              }).width('100%').margin({ bottom: 16 })
              OnboardingListItem({
                item: {
                  icon: $r('app.media.ic_featured_seasonal_and_gifts_24dp'),
                  title: $r('app.string.reading_challenge_onboarding_win_title'),
                  subTitle: $r('app.string.reading_challenge_onboarding_win_description')
                }
              }).width('100%').margin({ bottom: 16 })
              OnboardingListItem({
                item: {
                  icon: $r('app.media.dashboard_customize_24dp'),
                  title: $r('app.string.reading_challenge_onboarding_install_title'),
                  subTitle: $r('app.string.reading_challenge_onboarding_install_description')
                }
              }).width('100%').margin({ bottom: 16 })
              Text($r('app.string.reading_challenge_onboarding_note'))
                .fontSize(12).fontColor(wikiTheme.placeholder).textAlign(TextAlign.Center).width('100%')
            }.width('100%').padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Start)
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
          TwoButtonBottomBar({
            primaryButtonText: $r('app.string.reading_challenge_onboarding_join_button'),
            secondaryButtonText: $r('app.string.reading_challenge_onboarding_learn_more_button'),
            onPrimaryOnClick: () => this.join(),
            onSecondaryOnClick: () => this.learnMore()
          }).width('100%').padding(16)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
        if (this.vm.showLoginDialog) {
          this.loginDialog()
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.init(this.getUIContext().getHostContext() as common.UIAbilityContext)
      })
      .onBackPressed(() => { this.close(); return true })
  }
}
