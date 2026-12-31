export enum MessageBackupsFlowStage {
  EDUCATION = 0,
  BACKUP_KEY_EDUCATION = 1,
  BACKUP_KEY_RECORD = 2,
  BACKUP_KEY_VERIFY = 3,
  TYPE_SELECTION = 4,
  CREATING_IN_APP_PAYMENT = 5,
  CHECKOUT_SHEET = 6,
  PROCESS_FREE = 7,
  COMPLETED = 8,
  CANCEL = 9,
  FAILED_RESERVATION = 10,
}

export enum MessageBackupsPaymentReadyState {
  NOT_READY = 0,
  READY = 1,
  FAILED = 2,
}