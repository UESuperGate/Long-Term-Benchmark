import { TwoFactorMethod } from './TwoFactorMethod'

export enum AccountSettingsLoadState {
  LOADING = 'LOADING',
  LOADED = 'LOADED',
  NETWORK_FAILURE = 'NETWORK_FAILURE'
}

export type AccountSettingsDialogKind =
  | 'none'
  | 'confirmDeleteAllData'
  | 'confirmPinReminders'
  | 'confirmRegistrationLock'
  | 'confirmRemoveMethod'
  | 'maxTotpAppsReached'
  | 'maxTwoFactorMethodsReached'

export class PinDialogState {
  pin: string = ''
  isAlphanumericKeyboard: boolean = false
  incorrectPin: boolean = false
  canSubmit: boolean = false
}

export class RegistrationLockDialogState {
  enable: boolean = true
  inProgress: boolean = false
}

export class AccountSettingsSignalLoginState {
  twoFactorMethods: TwoFactorMethod[] = []
  loadState: AccountSettingsLoadState = AccountSettingsLoadState.LOADING
  maxTotpApps: number = 0
  maxTwoFactorMethods: number = 0
}