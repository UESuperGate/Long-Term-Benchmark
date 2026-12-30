export interface LockScreenSettingsParams {
  showRemovePinOption?: boolean
  showToggleBiometric?: boolean
  isBiometricEnabled?: boolean
  removePin?: () => Promise<void>
  setBiometricEnabled?: (enabled: boolean) => Promise<void>
}
