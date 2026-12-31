import { AppThemeM3 } from './AppThemeM3';
import { PostResolutionOverlayPanel } from './PostResolutionOverlayPanel';
import {
  PostResolutionConfirmationPayload,
  PostResolutionContentItemModel,
  PostResolutionPostInput,
  PostResolutionType
} from '../../model/PostResolutionOverlayDialog/PostResolutionTypes';
import {
  PostResolutionOverlayDialogViewModel,
  PostResolutionOverlayPendingAction
} from '../../viewmodel/PostResolutionOverlayDialogViewModel';

/**
 * sheet:PostResolutionOverlayFragment — full-screen draggable bottom sheet (fillScreen).
 * Mount from PagesPage / PostsListPage via bindSheet(SheetSize.LARGE).
 */
@ComponentV2
export struct PostResolutionOverlayDialog {
  @Param postInput: PostResolutionPostInput | undefined = undefined;
  @Param resolutionType: PostResolutionType | undefined = undefined;
  @Event onDismiss: () => void = () => {};
  @Event onConfirmed: (payload: PostResolutionConfirmationPayload) => void = () => {};
  @Local private vm: PostResolutionOverlayDialogViewModel = new PostResolutionOverlayDialogViewModel();

  aboutToAppear(): void {
    this.vm.start(this.postInput, this.resolutionType);
    this.dispatchPending();
  }

  aboutToDisappear(): void {
    this.vm.onDialogDismissed();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    this.dispatchPending();
  }

  private dispatchPending(): void {
    const action = this.vm.consumePendingAction();
    if (action === PostResolutionOverlayPendingAction.NONE) {
      return;
    }
    if (action === PostResolutionOverlayPendingAction.CONFIRMED) {
      const payload = this.vm.consumeConfirmation();
      if (payload !== null) {
        this.onConfirmed(payload);
      }
    }
    if (action === PostResolutionOverlayPendingAction.DISMISS ||
      action === PostResolutionOverlayPendingAction.CONFIRMED) {
      this.onDismiss();
    }
  }

  build() {
    AppThemeM3() {
      if (this.vm.uiState !== null) {
        PostResolutionOverlayPanel({
          uiState: this.vm.uiState!,
          onClose: () => {
            this.vm.onCloseClick();
          },
          onCancel: () => {
            this.vm.onCancelClick();
          },
          onConfirm: () => {
            this.vm.onConfirmClick();
          },
          onItemSelected: (item: PostResolutionContentItemModel) => {
            this.vm.onItemSelected(item);
          }
        })
      } else {
        Blank().visibility(Visibility.None).hitTestBehavior(HitTestMode.None)
      }
    }
  }
}