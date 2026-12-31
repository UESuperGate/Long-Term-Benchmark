import { SvrMigrationPageViewModel } from './viewmodel/SvrMigrationPageViewModel';
import { CreateSvrPinNavParams } from './NavigationParams';

interface SvrMigrationParams {
  registrationLockEnabled?: boolean;
  hasPin?: boolean;
  isLocked?: boolean;
}

@Builder
export function SvrMigrationPageBuilder() {
  SvrMigrationPage()
}

@ComponentV2
export struct SvrMigrationPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private viewModel: SvrMigrationPageViewModel = new SvrMigrationPageViewModel();

  private learnMore(): void {
    // UNWIRED: SvrSplashFragment.java:126 — open the PIN support link in a browser.
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Blank()
          if (!this.viewModel.registrationLockEnabled) {
            Text('⋮')
              .fontSize(24)
              .padding(16)
              .bindMenu([
                { value: $r('app.string.KbsSplashFragment__learn_more_about_pins'), action: () => this.learnMore() },
                { value: $r('app.string.KbsSplashFragment__disable_pin'), action: () => {
                  // OVERLAY: PinOptOutDialog
                  // TODO(integration): attach shared dialog and finish on confirmation.
                } }
              ])
          }
        }.width('100%')
        Image($r('app.media.ic_kbs_splash'))
          .objectFit(ImageFit.Contain)
          .width('100%')
          .layoutWeight(1)
        Text(this.viewModel.registrationLockEnabled ?
          $r('app.string.KbsSplashFragment__registration_lock_equals_pin') :
          $r('app.string.KbsSplashFragment__introducing_pins'))
          .width('100%').textAlign(TextAlign.Center).fontWeight(FontWeight.Bold)
          .margin({ bottom: 7 })
        Text(this.viewModel.registrationLockEnabled ?
          $r('app.string.KbsSplashFragment__your_registration_lock_is_now_called_a_pin') :
          $r('app.string.KbsSplashFragment__pins_keep_information_stored_with_signal_encrypted'))
          .width('100%').textAlign(TextAlign.Center).fontColor($r('app.color.core_grey_60'))
          .padding({ left: 27, right: 27 }).margin({ bottom: 36 })
        Column() {
          Button(this.viewModel.registrationLockEnabled ?
            $r('app.string.KbsSplashFragment__update_pin') :
            $r('app.string.KbsSplashFragment__create_your_pin'))
            .width('100%').margin({ bottom: 16 })
            .onClick(() => {
              const p: CreateSvrPinNavParams = { isPinChange: this.viewModel.hasPin };
              this.pathStack.pushPathByName('CreateSvrPinPage', p);
            })
          Button($r('app.string.KbsSplashFragment__learn_more'))
            .width('100%').margin({ bottom: 16 }).onClick(() => this.learnMore())
        }.width('100%').padding({ left: 32, right: 32 })
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.background_material_light'))
    .onBackPressed(() => true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as SvrMigrationParams | undefined;
      if (params) {
        this.viewModel.registrationLockEnabled = params.registrationLockEnabled ?? false;
        this.viewModel.hasPin = params.hasPin ?? false;
        this.viewModel.isLocked = params.isLocked ?? false;
      }
      if (this.viewModel.isLocked) {
        this.pathStack.replacePathByName('PassphrasePromptPage', { nextIntent: 'SvrMigrationPage' });
      }
    })
  }
}
