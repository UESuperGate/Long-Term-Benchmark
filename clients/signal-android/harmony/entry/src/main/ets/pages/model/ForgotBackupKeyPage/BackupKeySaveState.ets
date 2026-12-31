export enum BackupKeySaveErrorKind {
  MissingCredentialManager = 0,
  SavePromptDisabled = 1
}

export interface BackupKeySaveErrorState {
  kind: 'error';
  errorType: BackupKeySaveErrorKind;
}

export type BackupKeySaveState =
  | null
  | 'requesting_confirmation'
  | 'awaiting_credential_manager'
  | 'success'
  | BackupKeySaveErrorState;