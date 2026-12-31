import { AccountSettingsPageViewModel } from '../../viewmodel/AccountSettingsPageViewModel'
import { TwoFactorMethod, TwoFactorMethodKind } from '../../model/AccountSettingsPage/TwoFactorMethod'
import { MaxTwoFactorMethodsReachedDialog } from '../MaxTwoFactorMethodsReachedDialog/MaxTwoFactorMethodsReachedDialog'

@ComponentV2
export struct AccountSettingsDialogLayer {
  @Param vm: AccountSettingsPageViewModel = new AccountSettingsPageViewModel()
  @Param onLearnMore: (url: string) => void = (_url: string) => {}
  @Param onDismiss: () => void = () => {}

  private maxAppsBody(max: number): string {
    const rm = this.getUIContext().getHostContext()?.resourceManager
    if (rm) {
      const template = rm.getStringSync($r('app.string.AccountSettingsFragment__you_cant_add_more_than_d').id)
      return template.replace('%d', `${max}`)
    }
    return ''
  }

  @Builder
  private alertActions(confirmLabel: Resource, onConfirm: () => void, dismissLabel: Resource = $r('app.string.CommunicationActions_cancel')) {
    Row({ space: 12 }) {
      Button(dismissLabel, { type: ButtonType.Normal })
        .layoutWeight(1)
        .onClick(() => {
          this.onDismiss()
        })
      Button(confirmLabel)
        .layoutWeight(1)
        .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
        .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
        .onClick(() => {
          onConfirm()
        })
    }.width('100%')
  }

  @Builder
  private simpleAlert(title: Resource, body: Resource, confirm: Resource, onConfirm: () => void,
    dismiss?: Resource, onDismissExtra?: () => void) {
    Column({ space: 12 }) {
      Text(title).fontSize(20).fontWeight(FontWeight.Medium).width('100%')
      Text(body).fontSize(16).fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
      if (dismiss !== undefined && onDismissExtra !== undefined) {
        Row({ space: 12 }) {
          Button(dismiss, { type: ButtonType.Normal })
            .layoutWeight(1)
            .onClick(() => {
              onDismissExtra()
            })
          Button(confirm)
            .layoutWeight(1)
            .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
            .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
            .onClick(() => {
              onConfirm()
            })
        }.width('100%')
      } else {
        Button(confirm)
          .width('100%')
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .onClick(() => {
            onConfirm()
          })
      }
    }
    .padding(24)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private confirmRemoveMethodDialog() {
    if (this.vm.removeMethodTarget?.kind === TwoFactorMethodKind.AUTHENTICATOR_APP) {
      this.simpleAlert(
        $r('app.string.AccountSettingsFragment__remove_authenticator_app'),
        $r('app.string.AccountSettingsFragment__you_wont_be_able_to_use_this_app'),
        $r('app.string.AccountSettingsFragment__remove'),
        () => {
          this.vm.onRemoveMethodConfirmed()
        },
        $r('app.string.CommunicationActions_cancel'),
        () => {
          this.onDismiss()
        }
      )
    } else if (this.vm.removeMethodTarget?.kind === TwoFactorMethodKind.PASSKEY) {
      this.simpleAlert(
        $r('app.string.AccountSettingsFragment__remove_passkey'),
        $r('app.string.AccountSettingsFragment__you_wont_be_able_to_use_this_passkey'),
        $r('app.string.AccountSettingsFragment__remove'),
        () => {
          this.vm.onRemoveMethodConfirmed()
        },
        $r('app.string.CommunicationActions_cancel'),
        () => {
          this.onDismiss()
        }
      )
    } else {
      this.simpleAlert(
        $r('app.string.AccountSettingsFragment__remove_two_factor_method'),
        $r('app.string.AccountSettingsFragment__you_wont_be_able_to_use_this_method'),
        $r('app.string.AccountSettingsFragment__remove'),
        () => {
          this.vm.onRemoveMethodConfirmed()
        },
        $r('app.string.CommunicationActions_cancel'),
        () => {
          this.onDismiss()
        }
      )
    }
  }

  @Builder
  private pinDialog() {
    Column({ space: 12 }) {
      Text($r('app.string.preferences_app_protection__confirm_your_signal_pin'))
        .fontSize(20).fontWeight(FontWeight.Medium).width('100%')
      Text($r('app.string.preferences_app_protection__make_sure_you_memorize_or_securely_store_your_pin'))
        .fontSize(16).fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
      TextInput({
        text: this.vm.pinDialog.pin,
        placeholder: $r('app.string.preferences_app_protection__confirm_pin')
      })
        .type(this.vm.pinDialog.isAlphanumericKeyboard ? InputType.Password : InputType.NUMBER_PASSWORD)
        .margin({ top: 8 })
        .onChange((value: string) => {
          this.vm.onPinEntryChanged(value)
        })
      Button({ type: ButtonType.Normal }) {
        Row() {
          Image(this.vm.pinDialog.isAlphanumericKeyboard ?
            $r('app.media.symbol_number_pad_24') : $r('app.media.symbol_keyboard_24'))
            .width(24).height(24).margin({ right: 8 })
          Text($r('app.string.RegistrationLockFragment__switch_keyboard'))
        }
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => {
        this.vm.togglePinKeyboard()
      })
      if (this.vm.pinDialog.incorrectPin) {
        Text($r('app.string.preferences_app_protection__incorrect_pin_try_again'))
          .fontSize(14)
          .fontColor($r('app.color.signal_colorError'))
          .width('100%')
          .textAlign(TextAlign.Center)
      }
      this.alertActions(
        $r('app.string.preferences_app_protection__turn_off'),
        () => {
          this.vm.onDisablePinRemindersConfirmed()
        }
      )
    }
    .padding(24)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private registrationLockDialog() {
    Column({ space: 12 }) {
      Text(this.vm.registrationLockDialog.enable ?
        $r('app.string.RegistrationLockV2Dialog_turn_on_registration_lock') :
        $r('app.string.RegistrationLockV2Dialog_turn_off_registration_lock'))
        .fontSize(20).fontWeight(FontWeight.Medium).width('100%')
      if (this.vm.registrationLockDialog.enable) {
        Text($r('app.string.RegistrationLockV2Dialog_if_you_forget_your_signal_pin_when_registering_again'))
          .fontSize(16).fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
      }
      Row({ space: 12 }) {
        Button($r('app.string.CommunicationActions_cancel'), { type: ButtonType.Normal })
          .layoutWeight(1)
          .onClick(() => {
            this.onDismiss()
          })
        Button(this.vm.registrationLockDialog.enable ?
          $r('app.string.RegistrationLockV2Dialog_turn_on') : $r('app.string.RegistrationLockV2Dialog_turn_off'))
          .layoutWeight(1)
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .onClick(() => {
            this.vm.onRegistrationLockConfirmed()
          })
      }.width('100%')
    }
    .padding(24)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.vm.dialogKind === 'maxTwoFactorMethodsReached') {
      MaxTwoFactorMethodsReachedDialog({
        visible: true,
        onDismiss: () => {
          this.onDismiss()
        }
      })
    } else if (this.vm.dialogKind === 'none') {
      Column()
    } else {
      Column() {
        Column() {
          if (this.vm.dialogKind === 'confirmDeleteAllData') {
            this.simpleAlert(
              $r('app.string.preferences_account_delete_all_data_confirmation_title'),
              $r('app.string.preferences_account_delete_all_data_confirmation_message'),
              $r('app.string.preferences_account_delete_all_data_confirmation_proceed'),
              () => {
                this.vm.onDeleteAllDataConfirmed()
              },
              $r('app.string.preferences_account_delete_all_data_confirmation_cancel'),
              () => {
                this.onDismiss()
              }
            )
          } else if (this.vm.dialogKind === 'confirmPinReminders') {
            this.pinDialog()
          } else if (this.vm.dialogKind === 'confirmRegistrationLock') {
            if (this.vm.registrationLockDialog.inProgress) {
              Column() {
                LoadingProgress().width(48).height(48)
              }.width('100%').padding(48).alignItems(HorizontalAlign.Center)
            } else {
              this.registrationLockDialog()
            }
          } else if (this.vm.dialogKind === 'confirmRemoveMethod' && this.vm.removeMethodTarget !== null) {
            this.confirmRemoveMethodDialog()
          } else if (this.vm.dialogKind === 'maxTotpAppsReached') {
            Column({ space: 12 }) {
              Text($r('app.string.AccountSettingsFragment__cant_add_authenticator_app'))
                .fontSize(20).fontWeight(FontWeight.Medium).width('100%')
              Text(this.maxAppsBody(this.vm.signalLogin?.maxTotpApps ?? 0))
                .fontSize(16).fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
              Row({ space: 12 }) {
                Button($r('app.string.AccountSettingsFragment__learn_more'), { type: ButtonType.Normal })
                  .layoutWeight(1)
                  .onClick(() => {
                    this.onLearnMore('https://support.signal.org/hc/articles/11228705649690')
                    this.onDismiss()
                  })
                Button($r('app.string.LinkDeviceFragment__ok'))
                  .layoutWeight(1)
                  .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
                  .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
                  .onClick(() => {
                    this.onDismiss()
                  })
              }.width('100%')
            }
            .padding(24)
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
        .width('100%')
        .padding({ left: 24, right: 24, top: 120 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#80000000')
      .onClick(() => {
        this.onDismiss()
      })
      .hitTestBehavior(HitTestMode.Default)
    }
  }
}