import { LockScreenSettingsParams } from '../model/LockScreenSettingsPage/LockScreenSettingsState'

@ObservedV2
export class LockScreenSettingsPageViewModel {
  @Trace showRemovePinOption: boolean = false
  @Trace showToggleBiometric: boolean = false
  @Trace isBiometricEnabled: boolean = false
  @Trace showRemovePinConfirmation: boolean = false
  @Trace error: boolean = false
  @Trace busy: boolean = false
  private removePin?: () => Promise<void>
  private setBiometricEnabled?: (enabled: boolean) => Promise<void>

  load(params?: LockScreenSettingsParams): void {
    this.showRemovePinOption = params?.showRemovePinOption ?? false
    this.showToggleBiometric = params?.showToggleBiometric ?? false
    this.isBiometricEnabled = params?.isBiometricEnabled ?? false
    this.removePin = params?.removePin
    this.setBiometricEnabled = params?.setBiometricEnabled
  }

  requestRemovePin(): void { this.showRemovePinConfirmation = true }
  cancelRemovePin(): void { this.showRemovePinConfirmation = false }
  confirmRemovePin(): void {
    this.showRemovePinConfirmation = false
    if (!this.removePin || this.busy) { this.error = true; return }
    this.busy = true
    this.removePin().then(() => {
      this.showRemovePinOption = false
      this.isBiometricEnabled = false
      this.busy = false
    }).catch((error: Error) => {
      console.error(`PIN removal failed: ${error.message}`)
      this.error = true
      this.busy = false
    })
  }
  toggleBiometric(): void {
    if (!this.setBiometricEnabled || this.busy) { this.error = true; return }
    const next = !this.isBiometricEnabled
    this.busy = true
    this.setBiometricEnabled(next).then(() => {
      this.isBiometricEnabled = next
      this.busy = false
    }).catch((error: Error) => {
      console.error(`Biometric setting failed: ${error.message}`)
      this.error = true
      this.busy = false
    })
  }
}
