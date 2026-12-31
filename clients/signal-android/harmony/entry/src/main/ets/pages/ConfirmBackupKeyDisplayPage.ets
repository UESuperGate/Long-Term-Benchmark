import { SafetyBottomSheetContent } from './components/ConfirmBackupKeyDisplayPage/SafetyBottomSheetContent';
import { ConfirmBackupKeyDisplayPageViewModel } from './viewmodel/ConfirmBackupKeyDisplayPageViewModel';

@Builder
export function ConfirmBackupKeyDisplayPageBuilder() {
  ConfirmBackupKeyDisplayPage();
}

@ComponentV2
export struct ConfirmBackupKeyDisplayPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: ConfirmBackupKeyDisplayPageViewModel = new ConfirmBackupKeyDisplayPageViewModel();

  private navigateBackToSeeKey(): void {
    this.pathStack.pop();
  }

  private completeVerification(): void {
    this.vm.onSheetContinue();
    const poppedToVerify = this.pathStack.popToName('VerifyBackupKeyPage', true);
    if (poppedToVerify) {
      this.pathStack.pop({ verifyBackupKeyOk: true });
    } else {
      this.pathStack.pop({ verifyBackupKeyOk: true });
    }
  }

  @Builder
  private safetySheetBuilder() {
    SafetyBottomSheetContent({
      onContinue: () => {
        this.completeVerification();
      },
      onSeeKeyAgain: () => {
        this.vm.onSheetDismissed();
        this.navigateBackToSeeKey();
      }
    });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.navigateBackToSeeKey();
            })
          Text($r('app.string.MessageBackupsKeyVerifyScreen__confirm_your_backup_key'))
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .margin({ left: 32 })
            .layoutWeight(1)
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .justifyContent(FlexAlign.Start)
        .alignItems(VerticalAlign.Center)
        .justifyContent(FlexAlign.Start)

        Column() {
          Scroll() {
            Column() {
              Text($r('app.string.MessageBackupsKeyVerifyScreen__enter_the_backup_key_that_you_just_recorded'))
                .fontSize(16)
                .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
                .width('100%')

              Blank().height(48)

              Text($r('app.string.MessageBackupsKeyVerifyScreen__backup_key'))
                .fontSize(12)
                .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
                .width('100%')
                .margin({ bottom: 4 })

              TextArea({ text: this.vm.displayEnteredKey() })
                .fontFamily('monospace')
                .lineHeight(36)
                .fontSize(16)
                .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
                .borderRadius(4)
                .width('100%')
                .constraintSize({ minHeight: 144 })
                .onChange((value: string) => {
                  this.vm.onEnteredKeyChange(value.replace(/\s/g, ''));
                })

              if (this.vm.showError) {
                Text($r('app.string.MessageBackupsKeyVerifyScreen__incorrect_backup_key'))
                  .fontSize(12)
                  .fontColor($r('app.color.signal_colorError'))
                  .width('100%')
                  .margin({ top: 4 })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.TopStart)
          .onScrollEdge((side: Edge) => {
            if (side === Edge.Bottom) {
              this.vm.onScrollForwardAvailable(false);
            } else {
              this.vm.onScrollForwardAvailable(true);
            }
          })

          Column() {
            Row() {
              Button($r('app.string.MessageBackupsKeyVerifyScreen__see_key_again'), { type: ButtonType.Normal })
                .backgroundColor(Color.Transparent)
                .fontColor($r('app.color.signal_colorPrimary'))
                .onClick(() => {
                  this.navigateBackToSeeKey();
                })

              Blank()

              Button($r('app.string.RegistrationActivity_next'))
                .height(48)
                .enabled(this.vm.isBackupKeyValid())
                .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
                .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
                .onClick(() => {
                  this.vm.openSafetySheet();
                })
            }
            .width('100%')
            .padding({ top: 8, bottom: 24 })
            .justifyContent(FlexAlign.SpaceBetween)
          }
          .width('100%')
          .shadow(this.vm.bottomBarElevated ? {
            radius: 8,
            color: $r('app.color.cardview_shadow_start_color'),
            offsetX: 0,
            offsetY: -2
          } : {
            radius: 0,
            color: $r('app.color.cardview_shadow_start_color'),
            offsetX: 0,
            offsetY: 0
          })
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter') })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .bindSheet($$this.vm.showSafetySheet, this.safetySheetBuilder, {
        showClose: false,
        dragBar: false,
        height: SheetSize.FIT_CONTENT,
        backgroundColor: $r('app.color.signal_colorSurface1'),
        onDisappear: () => {
          this.vm.showSafetySheet = false;
          // TODO(data-layer): SignalStore.backup.lastVerifyKeyTime on sheet dismiss, MessageBackupsKeyVerifyScreen.kt:113-114
        }
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
    .onBackPressed(() => {
      if (this.vm.showSafetySheet) {
        this.vm.onSheetDismissed();
        return true;
      }
      this.navigateBackToSeeKey();
      return true;
    })
  }
}