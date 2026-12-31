import { pasteboard } from '@kit.BasicServicesKit';
import { promptAction } from '@kit.ArkUI';
import { TotpSetupStepCard } from './components/TotpSetupPage/TotpSetupStepCard';
import { TotpSetupSurfaceButton } from './components/TotpSetupPage/TotpSetupSurfaceButton';
import { TotpSetupPageViewModel } from './viewmodel/TotpSetupPageViewModel';

@Builder
export function TotpSetupPageBuilder() {
  TotpSetupPage();
}

@ComponentV2
export struct TotpSetupPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: TotpSetupPageViewModel = new TotpSetupPageViewModel();

  aboutToAppear(): void {
    this.vm.initialize();
  }

  private navigateBack(): void {
    this.pathStack.pop();
  }

  private openTotpApp(): void {
    // UNWIRED: TotpSetupFragment.kt:64-73 — ACTION_VIEW totp setup URI; on failure TotpSetupEvent.NoTotpAppFound → toast.
    this.vm.onOpenTotpAppClicked();
  }

  private copySetupKey(): void {
    const key = this.vm.onCopyKeyClicked();
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, key);
    pasteboard.getSystemPasteboard().setData(data).then(() => {
      promptAction.showToast({ message: $r('app.string.TotpSetupScreen__copied_to_clipboard') });
    }).catch(() => {
      promptAction.showToast({ message: $r('app.string.TotpSetupScreen__copied_to_clipboard') });
    });
  }

  private continueToCodeEntry(): void {
    this.pathStack.pushPathByName('TotpCodeEntryPage', null);
  }

  private dismissSetupDialog(): void {
    this.vm.onDialogDismissed();
    this.navigateBack();
  }

  @Builder
  private introText() {
    Text() {
      Span($r('app.string.TotpSetupScreen__follow_these_steps'))
      Span(' ')
      Span($r('app.string.TotpSetupScreen__learn_more'))
        .fontColor($r('app.color.signal_colorPrimary'))
    }
    .fontSize(14)
    .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
    .width('100%')
    .padding({ left: 24, right: 24, top: 16, bottom: 16 })
  }

  @Builder
  private stepTwoExtra() {
    Column() {
      TotpSetupSurfaceButton({
        text: $r('app.string.TotpSetupScreen__open'),
        icon: $r('app.media.symbol_open_20'),
        actionEnabled: this.vm.canContinue(),
        actionHandler: () => {
          this.openTotpApp();
        }
      })
        .margin({ top: 16 })

      Divider()
        .strokeWidth(1.5)
        .color($r('app.color.signal_colorSurface5'))
        .width('100%')
        .margin({ top: 24 })

      Text($r('app.string.TotpSetupScreen__or_you_can_copy_this_key'))
        .fontSize(14)
        .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
        .width('100%')
        .margin({ top: 24 })

      if (this.vm.loading) {
        LoadingProgress()
          .width(20)
          .height(20)
          .margin({ top: 8 })
      } else {
        Text(this.vm.setupKey)
          .fontSize(15)
          .lineHeight(28)
          .letterSpacing(0.9)
          .fontFamily('monospace')
          .fontColor($r('app.color.signal_colorOnSurface'))
          .width('100%')
          .margin({ top: 4 })
      }

      TotpSetupSurfaceButton({
        text: $r('app.string.TotpSetupScreen__copy'),
        icon: $r('app.media.symbol_copy_android_24'),
        actionEnabled: this.vm.canContinue(),
        actionHandler: () => {
          this.copySetupKey();
        }
      })
        .margin({ top: 16 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private settingsWidthColumn() {
    Column() {
      this.introText()

      TotpSetupStepCard({
        title: $r('app.string.TotpSetupScreen__step_1'),
        body: $r('app.string.TotpSetupScreen__install_a_trusted_authenticator_app'),
        illustration: $r('app.media.image_authenticator_install_app'),
        illustrationWidth: 64,
        illustrationHeight: 64
      })

      TotpSetupStepCard({
        title: $r('app.string.TotpSetupScreen__step_2'),
        body: $r('app.string.TotpSetupScreen__open_your_authenticator_app'),
        illustration: $r('app.media.image_authenticator_open_app'),
        illustrationWidth: 64,
        illustrationHeight: 96,
        extraContent: () => {
          this.stepTwoExtra();
        }
      })

      TotpSetupStepCard({
        title: $r('app.string.TotpSetupScreen__step_3'),
        body: $r('app.string.TotpSetupScreen__copy_the_code_thats_generated'),
        illustration: $r('app.media.image_authenticator_copy_code'),
        illustrationWidth: 64,
        illustrationHeight: 64
      })

      Blank().height(24)
    }
    .width('100%')
    .constraintSize({ maxWidth: 624 })
    .padding({ left: 16, right: 16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private setupDialog() {
    Column() {
      if (this.vm.dialogKind === 'max_apps') {
        Text($r('app.string.TotpSetupScreen__you_cant_add_more_than_d', this.vm.maxAuthenticatorApps))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .width('100%')
      } else if (this.vm.dialogKind === 'network_failure') {
        Text($r('app.string.TotpSetupScreen__couldnt_reach_signal'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .width('100%')
      }

      Button($r('app.string.MessageBackupsKeyRecordScreen__ok'), { type: ButtonType.Normal })
        .width('100%')
        .margin({ top: 16 })
        .onClick(() => {
          this.dismissSetupDialog();
        })
    }
    .padding(24)
    .width('100%')
    .constraintSize({ maxWidth: 320 })
    .borderRadius(28)
    .backgroundColor($r('app.color.signal_background_dialog'))
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Row() {
            Image($r('app.media.symbol_arrow_start_24'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.signal_colorOnSurface'))
              .onClick(() => {
                this.navigateBack();
              })
            Text($r('app.string.TotpSetupScreen__set_up_your_authenticator_app'))
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.signal_colorOnSurface'))
              .margin({ left: 16 })
              .layoutWeight(1)
          }
          .width('100%')
          .height(64)
          .padding({ left: 16, right: 16 })
          .alignItems(VerticalAlign.Center)

          Column() {
            Scroll() {
              Column() {
                this.settingsWidthColumn()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
            .layoutWeight(1)
            .width('100%')
            .align(Alignment.TopStart)

            Column() {
              Button($r('app.string.TotpSetupScreen__continue'), { type: ButtonType.Normal })
                .width('100%')
                .constraintSize({ maxWidth: 624 })
                .height(48)
                .padding({ left: 24, right: 24, top: 12, bottom: 12 })
                .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
                .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
                .enabled(this.vm.canContinue())
                .onClick(() => {
                  this.continueToCodeEntry();
                })
            }
            .width('100%')
            .constraintSize({ maxWidth: 624 })
            .padding({ left: 40, right: 40, top: 16, bottom: 16 })
          }
          .width('100%')
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Start)

        if (this.vm.dialogKind !== 'none') {
          Stack({ alignContent: Alignment.Center }) {
            // HIT-TEST: blocks-input: SetupDialog modal scrim blocks page interaction while errors are shown.
            Column()
              .width('100%')
              .height('100%')
              .backgroundColor('#80000000')
              .onClick(() => {
                this.dismissSetupDialog();
              })
            Column() {
              this.setupDialog()
            }
            .padding({ left: 24, right: 24 })
            .width('100%')
            .alignItems(HorizontalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
    .onBackPressed(() => {
      if (this.vm.dialogKind !== 'none') {
        this.dismissSetupDialog();
        return true;
      }
      this.navigateBack();
      return true;
    })
  }
}