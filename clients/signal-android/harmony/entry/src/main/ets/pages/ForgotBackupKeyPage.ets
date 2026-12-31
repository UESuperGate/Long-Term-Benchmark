import { pasteboard } from '@kit.BasicServicesKit';
import { BackupKeySaveErrorKind } from './model/ForgotBackupKeyPage/BackupKeySaveState';
import { ForgotBackupKeyPageViewModel } from './viewmodel/ForgotBackupKeyPageViewModel';

@Builder
export function ForgotBackupKeyPageBuilder() {
  ForgotBackupKeyPage();
}

@ComponentV2
export struct ForgotBackupKeyPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: ForgotBackupKeyPageViewModel = new ForgotBackupKeyPageViewModel();

  private goBack(): void {
    if (this.vm.showExitBackupDialog) {
      this.vm.showExitBackupDialog = false;
      return;
    }
    this.vm.showExitBackupDialog = true;
  }

  private confirmExitBackupSetup(): void {
    this.vm.showExitBackupDialog = false;
    this.pathStack.pop();
  }

  private navigateNext(): void {
    this.pathStack.pushPathByName('ConfirmBackupKeyDisplayPage', null);
  }

  private copyBackupKey(): void {
    const formatted = this.vm.formattedBackupKey();
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, formatted);
    const systemPasteboard = pasteboard.getSystemPasteboard();
    systemPasteboard.setData(data).then(() => {
      this.vm.copyKeyRequested();
    }).catch(() => {
      this.vm.copyKeyRequested();
    });
  }

  @Builder
  private saveConfirmDialog() {
    Column({ space: 12 }) {
      Text($r('app.string.MessageBackupsKeyRecordScreen__confirm_save_to_password_manager_body'))
        .fontSize(16)
        .fontColor($r('app.color.signal_colorOnSurface'))
      Row({ space: 12 }) {
        Button($r('app.string.CommunicationActions_cancel'), { type: ButtonType.Normal })
          .layoutWeight(1)
          .onClick(() => {
            this.vm.onBackupKeySaveUserCanceled();
          })
        Button($r('app.string.MessageBackupsKeyRecordScreen__continue'))
          .layoutWeight(1)
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .onClick(() => {
            this.vm.onBackupKeySaveConfirmed();
          })
      }.width('100%')
    }
    .padding(24)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private missingCredentialManagerErrorDialog() {
    Column({ space: 12 }) {
      Text($r('app.string.MessageBackupsKeyRecordScreen__cant_save_to_password_manager_title'))
        .fontSize(20).fontWeight(FontWeight.Medium).width('100%')
      Text($r('app.string.MessageBackupsKeyRecordScreen__missing_password_manager_message'))
        .fontSize(16).fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
      if (this.vm.canOpenPasswordManagerSettings) {
        Button($r('app.string.MessageBackupsKeyRecordScreen__go_to_settings'))
          .width('100%')
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .onClick(() => {
            // UNWIRED: MessageBackupsKeyRecordScreen.kt:145 — open password manager settings intent.
            this.vm.onBackupKeySaveUserCanceled();
          })
      }
      Button(this.vm.canOpenPasswordManagerSettings ? $r('app.string.CommunicationActions_cancel') :
        $r('app.string.MessageBackupsKeyRecordScreen__ok'), { type: ButtonType.Normal })
        .width('100%')
        .onClick(() => {
          this.vm.onBackupKeySaveUserCanceled();
        })
    }
    .padding(24)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private savePromptDisabledErrorDialog() {
    Column({ space: 12 }) {
      Text($r('app.string.MessageBackupsKeyRecordScreen__cant_save_to_password_manager_title'))
        .fontSize(20).fontWeight(FontWeight.Medium).width('100%')
      Text($r('app.string.MessageBackupsKeyRecordScreen__password_save_prompt_disabled_message'))
        .fontSize(16).fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
      if (this.vm.canOpenPasswordManagerSettings) {
        Button($r('app.string.MessageBackupsKeyRecordScreen__go_to_settings'))
          .width('100%')
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .onClick(() => {
            // UNWIRED: MessageBackupsKeyRecordScreen.kt:145 — open password manager settings intent.
            this.vm.onBackupKeySaveUserCanceled();
          })
      }
      Button(this.vm.canOpenPasswordManagerSettings ? $r('app.string.CommunicationActions_cancel') :
        $r('app.string.MessageBackupsKeyRecordScreen__ok'), { type: ButtonType.Normal })
        .width('100%')
        .onClick(() => {
          this.vm.onBackupKeySaveUserCanceled();
        })
    }
    .padding(24)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private exitBackupDialog() {
    Column({ space: 12 }) {
      Text($r('app.string.MessageBackupsKeyRecordScreen__exit_backup_setup'))
        .fontSize(20).fontWeight(FontWeight.Medium).width('100%')
      Text($r('app.string.MessageBackupsKeyRecordScreen__you_have_not_finished_setting_up_backups'))
        .fontSize(16).fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
      Row({ space: 12 }) {
        Button($r('app.string.CommunicationActions_cancel'), { type: ButtonType.Normal })
          .layoutWeight(1)
          .onClick(() => {
            this.vm.showExitBackupDialog = false;
          })
        Button($r('app.string.MessageBackupsKeyRecordScreen__exit_backup_setup_confirm'))
          .layoutWeight(1)
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .onClick(() => {
            this.confirmExitBackupSetup();
          })
      }.width('100%')
    }
    .padding(24)
    .width('100%')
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
              .onClick(() => {
                this.goBack();
              })
            Blank()
          }
          .width('100%')
          .height(56)
          .padding({ left: 16, right: 16 })

          Column() {
            Scroll() {
              Column() {
                Image($r('app.media.image_signal_backups_lock'))
                  .width(80)
                  .height(80)
                  .margin({ top: 24 })

                Text($r('app.string.MessageBackupsKeyRecordScreen__record_your_backup_key'))
                  .fontSize(28)
                  .fontWeight(FontWeight.Medium)
                  .textAlign(TextAlign.Center)
                  .width('100%')
                  .margin({ top: 16 })

                Text(this.vm.subtitleResource())
                  .fontSize(16)
                  .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
                  .textAlign(TextAlign.Center)
                  .width('100%')
                  .margin({ top: 12 })

                Column() {
                  Text(this.vm.formattedBackupKey())
                    .fontSize(18)
                    .lineHeight(36)
                    .letterSpacing(1.44)
                    .fontFamily('monospace')
                    .textAlign(TextAlign.Center)
                    .width('100%')
                }
                .alignItems(HorizontalAlign.Center)
                .width('100%')
                .backgroundColor($r('app.color.signal_colorSurface1'))
                .borderRadius(10)
                .padding(24)
                .margin({ top: 24, bottom: 16 })

                Button($r('app.string.MessageBackupsKeyRecordScreen__copy_to_clipboard'), { type: ButtonType.Normal })
                  .height(40)
                  .onClick(() => {
                    this.copyBackupKey();
                  })

                if (this.vm.passwordManagerSupported) {
                  Button($r('app.string.MessageBackupsKeyRecordScreen__save_to_password_manager'),
                    { type: ButtonType.Normal })
                    .height(40)
                    .margin({ top: 8 })
                    .onClick(() => {
                      this.vm.onBackupKeySaveRequested();
                    })
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
            .layoutWeight(1)
            .width('100%')
            .align(Alignment.TopStart)

            if (this.vm.showSaveSuccessMessage) {
              Text($r('app.string.MessageBackupsKeyRecordScreen__save_to_password_manager_success'))
                .fontSize(14)
                .fontColor($r('app.color.signal_colorOnSurface'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .margin({ bottom: 8 })
            }

            Row() {
              Blank()
              Button($r('app.string.MessageBackupsKeyRecordScreen__next'))
                .height(48)
                .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
                .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
                .onClick(() => {
                  this.navigateNext();
                })
            }
            .width('100%')
            .padding({ bottom: 24 })
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter') })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Start)

        if (this.vm.showExitBackupDialog) {
          Column() {
            this.exitBackupDialog()
          }
          .width('100%')
          .padding({ left: 24, right: 24, top: 120 })
          .backgroundColor($r('app.color.mtrl_scrim_color'))
          .height('100%')
          .onClick(() => {
            this.vm.showExitBackupDialog = false;
          })
        }

        if (this.vm.keySaveState === 'requesting_confirmation') {
          Column() {
            this.saveConfirmDialog()
          }
          .width('100%')
          .padding({ left: 24, right: 24, top: 120 })
          .backgroundColor($r('app.color.mtrl_scrim_color'))
          .height('100%')
        }

        if (this.vm.keySaveState !== null && typeof this.vm.keySaveState === 'object' &&
          this.vm.keySaveState.kind === 'error') {
          Column() {
            if (this.vm.keySaveState.errorType === BackupKeySaveErrorKind.MissingCredentialManager) {
              this.missingCredentialManagerErrorDialog()
            } else {
              this.savePromptDisabledErrorDialog()
            }
          }
          .width('100%')
          .padding({ left: 24, right: 24, top: 120 })
          .backgroundColor($r('app.color.mtrl_scrim_color'))
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      if (false) {
        this.vm.onBackupKeySaveError(BackupKeySaveErrorKind.MissingCredentialManager);
      }
    })
    .onBackPressed(() => {
      if (this.vm.showExitBackupDialog) {
        this.vm.showExitBackupDialog = false;
        return true;
      }
      if (this.vm.keySaveState === 'requesting_confirmation' ||
        (this.vm.keySaveState !== null && typeof this.vm.keySaveState === 'object')) {
        this.vm.onBackupKeySaveUserCanceled();
        return true;
      }
      this.goBack();
      return true;
    })
  }
}