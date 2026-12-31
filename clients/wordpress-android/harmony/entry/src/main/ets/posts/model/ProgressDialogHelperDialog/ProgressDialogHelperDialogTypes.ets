/** Mirrors org.wordpress.android.ui.posts.ProgressDialogUiState sealed class. */
export enum ProgressDialogHelperUiStateKind {
  HIDDEN = 0,
  VISIBLE = 1,
  IGNORE = 2
}

export class ProgressDialogHelperVisibleParams {
  message: ResourceStr = $r('app.string.post_preview_saving_draft');
  cancelable: boolean = false;
  indeterminate: boolean = true;
}

export class ProgressDialogHelperUiState {
  kind: ProgressDialogHelperUiStateKind = ProgressDialogHelperUiStateKind.HIDDEN;
  visible: ProgressDialogHelperVisibleParams = new ProgressDialogHelperVisibleParams();

  static hidden(): ProgressDialogHelperUiState {
    const state = new ProgressDialogHelperUiState();
    state.kind = ProgressDialogHelperUiStateKind.HIDDEN;
    return state;
  }

  static ignore(): ProgressDialogHelperUiState {
    const state = new ProgressDialogHelperUiState();
    state.kind = ProgressDialogHelperUiStateKind.IGNORE;
    return state;
  }

  static visible(message: ResourceStr, cancelable: boolean, indeterminate: boolean): ProgressDialogHelperUiState {
    const state = new ProgressDialogHelperUiState();
    state.kind = ProgressDialogHelperUiStateKind.VISIBLE;
    const params = new ProgressDialogHelperVisibleParams();
    params.message = message;
    params.cancelable = cancelable;
    params.indeterminate = indeterminate;
    state.visible = params;
    return state;
  }
}

/** Open dialog content snapshot after ProgressDialogHelper.updateProgressDialogState. */
export class ProgressDialogHelperDialogSession {
  message: ResourceStr = $r('app.string.post_preview_saving_draft');
  cancelable: boolean = false;
  indeterminate: boolean = true;
  isShowing: boolean = false;
}

/**
 * ProgressDialogHelper.kt:28-48 — dismiss prior dialog, optionally show a new indeterminate ProgressDialog.
 */
export class ProgressDialogHelperStateApplier {
  static apply(
    session: ProgressDialogHelperDialogSession | null,
    state: ProgressDialogHelperUiState
  ): ProgressDialogHelperDialogSession | null {
    if (state.kind === ProgressDialogHelperUiStateKind.HIDDEN) {
      return null;
    }
    if (state.kind === ProgressDialogHelperUiStateKind.IGNORE) {
      return session;
    }
    const next = new ProgressDialogHelperDialogSession();
    next.message = state.visible.message;
    next.cancelable = state.visible.cancelable;
    next.indeterminate = state.visible.indeterminate;
    next.isShowing = true;
    return next;
  }
}