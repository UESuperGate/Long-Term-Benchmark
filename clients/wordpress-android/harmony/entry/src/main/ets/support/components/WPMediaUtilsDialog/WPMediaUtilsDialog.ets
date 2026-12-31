import { WPMediaUtilsDialogPendingAction } from '../../model/WPMediaUtilsDialog/WPMediaUtilsDialogTypes';
import { WPMediaUtilsDialogViewModel } from '../../viewmodel/WPMediaUtilsDialogViewModel';

@ComponentV2
struct WPMediaUtilsDialogButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimary'))
        .textCase(TextCase.UpperCase)
        .width('100%')
        .textAlign(TextAlign.Start)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minHeight: 48 })
    .padding({ left: 8, right: 8 })
    .layoutWeight(1)
    .onClick(() => { this.onTap(); })
  }
}

/**
 * MaterialAlertDialogBuilder for external storage not mounted before camera capture.
 * WPMediaUtils.java:327-337 — title sdcard_title, message sdcard_message, android.R.string.ok dismisses.
 */
@ComponentV2
export struct WPMediaUtilsDialog {
  @Event onDismiss: () => void = () => {};

  @Local private vm: WPMediaUtilsDialogViewModel = new WPMediaUtilsDialogViewModel();

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === WPMediaUtilsDialogPendingAction.DISMISS) {
      this.onDismiss();
    }
  }

  build() {
    Column() {
      Text($r('app.string.sdcard_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 18 })
      Text($r('app.string.sdcard_message'))
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
        .padding({ left: 24, right: 24, top: 16, bottom: 18 })
      Row() {
        WPMediaUtilsDialogButton({
          label: $r('app.string.ok'),
          onTap: () => { this.vm.onOkPressed(); }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .padding({ top: 2, bottom: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}