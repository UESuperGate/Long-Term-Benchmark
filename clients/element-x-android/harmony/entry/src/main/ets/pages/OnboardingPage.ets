import { RouteArgs } from './model/RouteArgs'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementButton } from '../components/Button/Button'
import { ElementButtonColumnMolecule } from '../components/ButtonColumnMolecule/ButtonColumnMolecule'
import { ElementFlowStepPage } from '../components/FlowStepPage/FlowStepPage'
import { elementTheme } from '../components/ElementTheme'
import { ElementLoginModeOverlays } from '../components/LoginModeOverlays/LoginModeOverlays'
import { ConfirmationDialog4 } from './components/ConfirmationDialog4/ConfirmationDialog4'
import { OnboardingPageViewModel, OnboardingParams } from './viewmodel/OnboardingPageViewModel'

@Builder
export function OnboardingPageBuilder() {
  OnboardingPage()
}

@ComponentV2
export struct OnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: OnboardingPageViewModel = new OnboardingPageViewModel()
  private visible: boolean = false

  private signIn(): void {
    const provider = this.vm.submit()
    if (!this.visible) return
    if (provider) {
      this.pathStack.pushPathByName('ConfirmProviderPage', {
        accountProviderInput: provider, isAccountCreation: false
      } as RouteArgs)
    }
  }

  @LocalBuilder
  buttons() {
    ElementButtonColumnMolecule() {
      if (this.vm.qr) {
        ElementButton({
          text: $r('app.string.screen_onboarding_sign_in_with_qr_code'),
          fullWidth: true, leadingIcon: $r('app.media.ic_compound_qr_code'),
          uiOnClick: () => {
            // UNWIRED: OnBoardingView.kt:289 — QR sign-in has no migrated route.
          }
        })
      }
      if (this.vm.provider) {
        ElementButton({
          text: $r('app.string.screen_onboarding_sign_in_to', this.vm.provider.replace(/^https?:\/\//, '').replace(/\/$/, '')),
          fullWidth: true, showProgress: this.vm.loading, uiEnabled: this.vm.dialog === '',
          uiOnClick: () => { this.signIn() }
        })
      } else {
        ElementButton({
          text: this.vm.qr || this.vm.create ? $r('app.string.screen_onboarding_sign_in_manually') : $r('app.string.action_continue'),
          fullWidth: true,
          uiOnClick: () => {
            this.pathStack.pushPathByName('ConfirmProviderPage', {
              mustChooseAccountProvider: this.vm.choose, isAccountCreation: false
            } as RouteArgs)
          }
        })
      }
      if (this.vm.create) {
        ElementButton({
          text: $r('app.string.screen_onboarding_sign_up'), fullWidth: true, variant: 'Text',
          uiOnClick: () => { this.pathStack.pushPathByName('ConfirmProviderPage', { isAccountCreation: true } as RouteArgs) }
        })
      }
      if (!this.vm.adding) {
        Text(this.vm.report ? $r('app.string.common_report_a_problem') : $r('app.string.screen_onboarding_app_version', this.vm.version))
          .fontSize(12).lineHeight('17fp').letterSpacing('0.4fp').padding(16)
          .fontColor($r('app.color.compound_text_secondary'))
          .onClick(() => {
            if (this.vm.report) {
              this.pathStack.pushPathByName('BugReportPage', undefined)
            } else {
              this.vm.tapVersion()
            }
          })
      }
    }
  }

  @Builder
  welcome() {
    // BiasAlignment(-0.4) and BiasAlignment(0.6) distribute unused space 30/70 and 80/20.
    Column() {
      Blank().layoutWeight(3)
      Stack() {
        Stack() {
          Image($r('app.media.element_logo')).objectFit(ImageFit.Contain).width(110).height(110)
            .borderRadius(55).shadow({ radius: 35, color: $r('app.color.onboarding_inner_shadow') })
        }.borderRadius(55).shadow({ radius: 35, color: $r('app.color.onboarding_logo_shadow') })
      }
      .width(158).height(158)
      .backgroundColor($r('app.color.onboarding_glass'))
      .border({ width: 0.5, radius: 44, color: $r('app.color.onboarding_border') })
      .shadow({ radius: 60, offsetY: 8, color: $r('app.color.onboarding_shadow') })
      .margin({ top: 30 })
      Blank().layoutWeight(7)
    }.alignItems(HorizontalAlign.Center).width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)

    Column() {
      Blank().layoutWeight(4)
      Text($r('app.string.screen_onboarding_welcome_title'))
        .fontWeight(FontWeight.Bold).fontSize(28).lineHeight('34fp').textAlign(TextAlign.Center)
        .fontColor($r('app.color.compound_text_primary'))
      Text($r('app.string.screen_onboarding_welcome_message', this.vm.productionApplicationName))
        .fontSize(16).lineHeight('22fp').letterSpacing('0.25fp').textAlign(TextAlign.Center)
        .fontColor($r('app.color.compound_text_primary')).margin({ top: 8 })
      Blank().layoutWeight(1)
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  firstAccount() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (!this.vm.logo) {
        Image($r('app.media.onboarding_bg')).width('100%').height('100%').objectFit(ImageFit.Cover)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .hitTestBehavior(HitTestMode.None)
      }
      Column() {
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.logo) {
            Image(this.vm.logo).objectFit(ImageFit.ScaleDown).width('100%').height('100%').padding(16)
              .hitTestBehavior(HitTestMode.None)
          } else {
            this.welcome()
          }
          Row() {
            if (this.vm.developer) {
              ElementBackButton({
                imageVector: $r('app.media.ic_compound_settings_solid'),
                contentDescription: $r('app.string.common_developer_options'),
                uiOnClick: () => { this.pathStack.pushPathByName('DeveloperSettingsPage', undefined) }
              })
            }
            Blank()
            if (this.vm.back) {
              ElementBackButton({
                imageVector: $r('app.media.ic_compound_close'), contentDescription: $r('app.string.action_cancel'),
                uiOnClick: () => { this.pathStack.pop() }
              })
            }
          }.width('100%')
        }.width('100%').layoutWeight(1)
        Column() {
          this.buttons()
        }.width('100%').padding({ left: 16, right: 16 })
      }.width('100%').height('100%').padding(20)
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.vm.adding) {
          ElementFlowStepPage({
            title: this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.common_add_account').id),
            iconStyle: $r('app.media.ic_compound_home_solid'), buttons: this.buttons,
            onBackClick: () => { this.pathStack.pop() }
          })
        } else {
          this.firstAccount()
        }
        ElementLoginModeOverlays({ dialog: this.vm.dialog,
          applicationName: this.vm.productionApplicationName, providerTitle: this.vm.provider,
          onClearError: () => { this.vm.dialog = '' }, onLearnMore: () => {},
          onOpenStore: (_id: string) => {} })
        if (this.vm.dialog === 'ConfirmationDialog4') {
          ConfirmationDialog4({ mode: 'rationale', applicationName: this.vm.productionApplicationName,
            onSubmit: () => { this.vm.dialog = '' }, onDismiss: () => { this.vm.dialog = '' } })
        }
      }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
    }
    .hideTitleBar(true)
    .backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      if (ctx.pathInfo.param) this.vm.configure(ctx.pathInfo.param as OnboardingParams)
    })
    .onShown(() => { this.visible = true })
    .onHidden(() => { this.visible = false })
  }
}
