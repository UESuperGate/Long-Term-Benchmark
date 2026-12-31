import { common } from '@kit.AbilityKit';
import { openInternalStorageSettings } from '../../model/StorageNotificationDialog/StorageNotificationDialogLaunch';
import {
  StorageNotificationDialogConfig,
  StorageNotificationPendingAction
} from '../../model/StorageNotificationDialog/StorageNotificationDialogTypes';
import { StorageNotificationDialogViewModel } from '../../viewmodel/StorageNotificationDialogViewModel';

/**
 * StorageNotificationDialogFragment.kt — MaterialAlertDialogBuilder (title, message, positive / neutral / negative).
 * Host mounts content via PromptAction.openCustomDialog; autoCancel should mirror onCancel analytics.
 */
@ComponentV2
struct StorageNotificationDialogButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimary'))
        .textCase(TextCase.UpperCase)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minWidth: 64, minHeight: 48 })
    .padding({ left: 8, right: 8 })
    .onClick(() => {
      this.onTap();
    })
  }
}

@ComponentV2
export struct StorageNotificationDialog {
  @Param isInternalStorageSettingsResolved: boolean = false;
  @Param sourceDescription: string = 'editor';
  @Event onDismiss: () => void = () => {};
  @Local private vm: StorageNotificationDialogViewModel = new StorageNotificationDialogViewModel();

  aboutToAppear(): void {
    const config = new StorageNotificationDialogConfig(
      this.isInternalStorageSettingsResolved,
      this.sourceDescription
    );
    this.vm.start(config);
  }

  aboutToDisappear(): void {
    this.vm.onDialogCanceled();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    this.dispatchPendingAction();
  }

  private dispatchPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === StorageNotificationPendingAction.NONE) {
      return;
    }
    if (action === StorageNotificationPendingAction.DISMISS_AND_OPEN_STORAGE_SETTINGS) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      openInternalStorageSettings(context);
    }
    this.onDismiss();
  }

  build() {
    Column() {
      Text($r('app.string.storage_utils_dialog_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 18 })
      Text($r('app.string.storage_utils_dialog_message'))
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
        .padding({ left: 24, right: 24, top: 16, bottom: 18 })
      Row() {
        if (this.vm.isInternalStorageSettingsResolved) {
          StorageNotificationDialogButton({
            label: $r('app.string.cancel'),
            onTap: () => {
              this.vm.onNegativeClick();
            }
          })
        }
        StorageNotificationDialogButton({
          label: $r('app.string.storage_utils_dialog_dont_show_button'),
          onTap: () => {
            this.vm.onDontShowAgainClick();
          }
        })
        StorageNotificationDialogButton({
          label: this.vm.okButtonLabel(),
          onTap: () => {
            this.vm.onPositiveClick();
          }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}