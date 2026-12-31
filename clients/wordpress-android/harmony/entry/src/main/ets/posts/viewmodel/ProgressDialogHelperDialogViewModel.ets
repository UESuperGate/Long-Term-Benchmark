import {
  ProgressDialogHelperDialogSession,
  ProgressDialogHelperStateApplier,
  ProgressDialogHelperUiState
} from '../model/ProgressDialogHelperDialog/ProgressDialogHelperDialogTypes';

/**
 * Host-side mirror of ProgressDialogHelper.updateProgressDialogState for custom-dialog integration.
 */
@ObservedV2
export class ProgressDialogHelperDialogViewModel {
  @Trace session: ProgressDialogHelperDialogSession | null = null;

  // SETTER-UNUSED: invoked by host pages when preview/post-loading state changes (PagesFragment.kt:409, EditPostActivity.kt:1830).
  updateProgressDialogState(state: ProgressDialogHelperUiState): void {
    this.session = ProgressDialogHelperStateApplier.apply(this.session, state);
  }

  isDialogOpen(): boolean {
    if (this.session === null) {
      return false;
    }
    return this.session.isShowing;
  }

  currentCancelable(): boolean {
    if (this.session === null) {
      return false;
    }
    return this.session.cancelable;
  }
}