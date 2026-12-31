/** Payload mirroring CommentFullScreenDialogFragment saveResult Bundle keys. */
export class CollapseFullScreenDialogResult {
  reply: string = '';
  selectionStart: number = 0;
  selectionEnd: number = 0;
}

/** Android CollapseFullScreenDialogFragment.CollapseFullScreenDialogContent handlers. */
export type CollapseFullScreenContentCollapseHandler =
  (controller: CollapseFullScreenDialogController) => boolean;

export type CollapseFullScreenContentConfirmHandler =
  (controller: CollapseFullScreenDialogController) => boolean;

/**
 * Android CollapseFullScreenDialogFragment.CollapseFullScreenDialogController.
 * Content calls collapse/confirm with optional result; setConfirmEnabled toggles the toolbar action.
 */
export class CollapseFullScreenDialogController {
  private readonly onSetConfirmEnabled: (enabled: boolean) => void;
  private readonly onCollapse: (result: CollapseFullScreenDialogResult | null) => void;
  private readonly onConfirm: (result: CollapseFullScreenDialogResult | null) => void;

  constructor(
    onSetConfirmEnabled: (enabled: boolean) => void,
    onCollapse: (result: CollapseFullScreenDialogResult | null) => void,
    onConfirm: (result: CollapseFullScreenDialogResult | null) => void
  ) {
    this.onSetConfirmEnabled = onSetConfirmEnabled;
    this.onCollapse = onCollapse;
    this.onConfirm = onConfirm;
  }

  collapse(result: CollapseFullScreenDialogResult | null): void {
    this.onCollapse(result);
  }

  confirm(result: CollapseFullScreenDialogResult | null): void {
    this.onConfirm(result);
  }

  setConfirmEnabled(enabled: boolean): void {
    this.onSetConfirmEnabled(enabled);
  }
}