/**
 * ProgressDialog.kt:89-95 — Compose progress dialog state.
 */
export interface ProgressDialogState {
  message?: ResourceStr;
  /** Determinate progress in 0..1; omit for indeterminate spinner. */
  progress?: number;
  showCancel?: boolean;
  dismissible?: boolean;
}

export function defaultProgressDialogState(): ProgressDialogState {
  return {
    showCancel: false,
    dismissible: true
  };
}