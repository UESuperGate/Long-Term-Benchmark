import { withAlphaOf } from '../../../pages/common/ThemeColor';
import { ProgressDialogState } from '../../model/ProgressDialog/ProgressDialogTypes';

/**
 * Compose ProgressDialog (WordPress/src/main/java/org/wordpress/android/ui/compose/components/ProgressDialog.kt).
 * Panel content only — hosts mount with PromptAction.openCustomDialog or a full-screen modal Stack.
 */
@ComponentV2
export struct ProgressDialog {
  @Param message?: ResourceStr = undefined;
  @Param progress?: number = undefined;
  @Param showCancel: boolean = false;
  /** Host maps to PromptAction.autoCancel / back-press when mounting (ProgressDialog.kt:40-44). */
  @Param dismissible: boolean = true;
  @Event onDismiss: () => void = () => {};

  @Builder
  private cancelButton() {
    Button({ type: ButtonType.Normal }) {
      Text($r('app.string.cancel'))
        .fontSize(14)
        .fontColor($r('app.color.m3_sys_color_light_on_surface'))
        .padding(2)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(20)
    .borderWidth(1)
    .borderColor(withAlphaOf($r('app.color.m3_sys_color_light_on_surface'), 0.12))
    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
    .margin({ left: 16, right: 16, bottom: 16 })
    .onClick(() => { this.onDismiss(); })
  }

  build() {
    Column() {
      if (this.progress !== undefined) {
        Progress({
          value: Math.max(0, Math.min(100, this.progress * 100)),
          total: 100,
          type: ProgressType.Ring
        })
          .width(40)
          .height(40)
          .color($r('app.color.colorPrimary'))
          .padding(16)
      } else {
        LoadingProgress()
          .width(40)
          .height(40)
          .color($r('app.color.colorPrimary'))
          .padding(16)
      }
      if (this.message !== undefined) {
        Text(this.message)
          .fontSize(16)
          .fontColor($r('app.color.m3_sys_color_light_on_surface'))
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 16 })
      }
      if (this.showCancel) {
        this.cancelButton()
      }
    }
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .constraintSize({ minWidth: 100, minHeight: 100 })
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
    .borderRadius(8)
  }
}

/** Applies {@link ProgressDialog} when state is non-null (Flow overload on Android). */
@ComponentV2
export struct ProgressDialogFromState {
  @Param state?: ProgressDialogState | null = null;
  @Event onDismiss: () => void = () => {};

  build() {
    if (this.state !== null && this.state !== undefined) {
      ProgressDialog({
        message: this.state.message,
        progress: this.state.progress,
        showCancel: this.state.showCancel ?? false,
        dismissible: this.state.dismissible ?? true,
        onDismiss: this.onDismiss
      })
    }
  }
}