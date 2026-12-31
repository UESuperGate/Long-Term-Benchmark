import { VoiceToContentScreen } from '../../../posts/components/PostRsListPage/VoiceToContentScreen';
import { VoiceToContentPendingAction } from '../../model/VoiceToContentDialog/VoiceToContentTypes';
import { VoiceToContentDialogViewModel } from '../../viewmodel/VoiceToContentDialogViewModel';
import { VoiceToContentPermissionDialog } from './VoiceToContentPermissionDialog';

/**
 * VoiceToContentDialogFragment — expanded bottom sheet hosting VoiceToContentScreen (Compose).
 * Mount via bindSheet(SheetSize.LARGE) on WPMainActivity / MainShell hosts.
 */
@ComponentV2
export struct VoiceToContentDialog {
  @Event onDismiss: () => void = () => {};
  @Event onLaunchEditPost: (siteId: number, content: string) => void = (_siteId: number, _content: string) => {};
  @Event onLaunchExternalBrowser: (url: string) => void = (_url: string) => {};
  @Event onRequestRecordPermission: () => void = () => {};

  @Local private vm: VoiceToContentDialogViewModel = new VoiceToContentDialogViewModel();

  aboutToAppear(): void {
    this.vm.start();
  }

  aboutToDisappear(): void {
    if (this.vm.isRecording) {
      this.vm.pauseRecording();
    }
    this.vm.onBottomSheetClosed();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === VoiceToContentPendingAction.DISMISS) {
      this.onDismiss();
      return;
    }
    if (action === VoiceToContentPendingAction.REQUEST_PERMISSION) {
      this.onRequestRecordPermission();
      this.vm.showRecordingPermissionRationale();
      return;
    }
    if (action === VoiceToContentPendingAction.LAUNCH_EDIT_POST) {
      const payload = this.vm.takeEditPostPayload();
      this.onLaunchEditPost(payload.site.siteId, payload.content);
      this.onDismiss();
      return;
    }
    if (action === VoiceToContentPendingAction.LAUNCH_EXTERNAL_BROWSER) {
      this.onLaunchExternalBrowser(this.vm.externalBrowserUrl);
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      VoiceToContentScreen({ vm: this.vm, outsideTouchCancelable: this.vm.cancelableOutsideTouch })
        .width('100%')

      if (this.vm.showPermissionDeniedDialog) {
        VoiceToContentPermissionDialog({
          onDismiss: () => this.vm.dismissPermissionDeniedDialog(),
          onOpenSettings: () => {
            this.vm.dismissPermissionDeniedDialog();
            // UNWIRED: VoiceToContentDialogFragment.kt:165 — open app settings via system intent
            this.vm.onPermissionGranted();
          }
        })
      }
    }
    .width('100%')
  }
}