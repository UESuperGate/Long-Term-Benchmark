export interface BackupParams {
  initialElement?: string
  mode?: string
  service?: BackupService
}

export interface BackupService {
  readStatus: () => Promise<BackupStatus>
  enableBackup: () => Promise<void>
  disableBackup: () => Promise<void>
  generateRecoveryKey: () => Promise<string>
  confirmRecoveryKey: (key: string) => Promise<void>
  resetIdentity: () => Promise<'password' | 'oauth'>
  verifyPassword: (password: string) => Promise<void>
}

export interface BackupStatus {
  storage: Storage
  recovery: Recovery
}

export enum BackupStep {
  Root, Setup, Change, Disable, Enter, Reset, Password
}

export enum Storage {
  Checking, Failed, Disabled, Enabled, Disabling
}

export enum Recovery {
  Unknown, Disabled, Enabled, Incomplete
}
