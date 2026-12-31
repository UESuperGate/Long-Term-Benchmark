import {
  AccountSettingsDialogKind,
  AccountSettingsLoadState,
  AccountSettingsSignalLoginState,
  PinDialogState,
  RegistrationLockDialogState
} from '../model/AccountSettingsPage/AccountSettingsDialogState'
import { TwoFactorMethod, TwoFactorMethodKind } from '../model/AccountSettingsPage/TwoFactorMethod'

@ObservedV2
export class AccountSettingsPageViewModel {
  // TODO(data-layer): load from AccountSettingsRepository on resume.
  @Trace hasPin: boolean = true
  @Trace hasRestoredAep: boolean = true
  @Trace pinRemindersEnabled: boolean = true
  @Trace registrationLockEnabled: boolean = true
  @Trace userUnregistered: boolean = false
  @Trace clientDeprecated: boolean = false
  @Trace canTransferWhileUnregistered: boolean = true
  @Trace isPhoneNumberless: boolean = false
  @Trace arePasskeysSupported: boolean = true
  @Trace signalLogin: AccountSettingsSignalLoginState | null = null
  @Trace dialogKind: AccountSettingsDialogKind = 'none'
  @Trace pinDialog: PinDialogState = new PinDialogState()
  @Trace registrationLockDialog: RegistrationLockDialogState = new RegistrationLockDialogState()
  @Trace removeMethodTarget: TwoFactorMethod | null = null

  isNotDeprecatedOrUnregistered(): boolean {
    return !(this.userUnregistered || this.clientDeprecated)
  }

  modifyPinTitleIsChange(): boolean {
    return this.hasPin || this.hasRestoredAep
  }

  dismissDialog(): void {
    this.dialogKind = 'none'
    this.pinDialog = new PinDialogState()
    this.registrationLockDialog = new RegistrationLockDialogState()
    this.removeMethodTarget = null
  }

  onPinRemindersToggled(enabled: boolean): void {
    if (!enabled) {
      this.dialogKind = 'confirmPinReminders'
      this.pinDialog = new PinDialogState()
    } else {
      this.pinRemindersEnabled = true
    }
  }

  onPinEntryChanged(pin: string): void {
    this.pinDialog.pin = pin
    this.pinDialog.incorrectPin = false
    this.pinDialog.canSubmit = pin.length >= 4
  }

  togglePinKeyboard(): void {
    this.pinDialog.pin = ''
    this.pinDialog.isAlphanumericKeyboard = !this.pinDialog.isAlphanumericKeyboard
    this.pinDialog.incorrectPin = false
    this.pinDialog.canSubmit = false
  }

  onDisablePinRemindersConfirmed(): void {
  // TODO(data-layer): verify PIN with SVR and persist reminder preference.
    if (this.pinDialog.pin.length < 4) {
      this.pinDialog.incorrectPin = true
      return
    }
    this.pinRemindersEnabled = false
    this.dismissDialog()
  }

  onRegistrationLockToggled(enabled: boolean): void {
    this.registrationLockDialog = new RegistrationLockDialogState()
    this.registrationLockDialog.enable = enabled
    this.dialogKind = 'confirmRegistrationLock'
  }

  onRegistrationLockConfirmed(): void {
  // TODO(data-layer): toggle registration lock on server.
    this.registrationLockEnabled = this.registrationLockDialog.enable
    this.dismissDialog()
  }

  onDeleteAllDataClicked(): void {
    this.dialogKind = 'confirmDeleteAllData'
  }

  onDeleteAllDataConfirmed(): void {
  // TODO(data-layer): wipe application user data.
    this.dismissDialog()
  }

  onRemoveMethodClicked(method: TwoFactorMethod): void {
  // TODO(data-layer): biometrics gate before showing confirm dialog.
    this.removeMethodTarget = method
    this.dialogKind = 'confirmRemoveMethod'
  }

  onRemoveMethodConfirmed(): void {
  // TODO(data-layer): remove method from account.
    if (this.signalLogin !== null && this.removeMethodTarget !== null) {
      this.signalLogin.twoFactorMethods = this.signalLogin.twoFactorMethods
        .filter((m: TwoFactorMethod) => m.key() !== this.removeMethodTarget?.key())
    }
    this.dismissDialog()
  }

  shouldBlockNewTotp(): boolean {
    if (this.signalLogin === null || this.signalLogin.maxTotpApps <= 0) {
      return false
    }
    const count = this.signalLogin.twoFactorMethods
      .filter((m: TwoFactorMethod) => m.kind === TwoFactorMethodKind.AUTHENTICATOR_APP).length
    return count >= this.signalLogin.maxTotpApps
  }

  shouldBlockNewTwoFactor(): boolean {
    if (this.signalLogin === null || this.signalLogin.maxTwoFactorMethods <= 0) {
      return false
    }
    return this.signalLogin.twoFactorMethods.length >= this.signalLogin.maxTwoFactorMethods
  }

  onAddTotpAppClicked(navigate: () => void): void {
    if (this.shouldBlockNewTotp()) {
      this.showMaxTotpAppsDialog()
      return
    }
    if (this.shouldBlockNewTwoFactor()) {
      this.showMaxTwoFactorMethodsOverlay()
      return
    }
    navigate()
  }

  onAddPasskeyClicked(navigate: () => void): void {
    if (this.shouldBlockNewTwoFactor()) {
      this.showMaxTwoFactorMethodsOverlay()
      return
    }
    navigate()
  }

  showMaxTotpAppsDialog(): void {
    this.dialogKind = 'maxTotpAppsReached'
  }

  showMaxTwoFactorMethodsOverlay(): void {
    // OVERLAY: MaxTwoFactorMethodsReachedDialog
    this.dialogKind = 'maxTwoFactorMethodsReached'
  }
}