import { PushAuthDialogPendingAction } from '../../model/NotificationsUtilsDialog/PushAuthTypes';
import { NotificationsUtilsDialogViewModel } from '../../viewmodel/NotificationsUtilsDialogViewModel';

@ComponentV2
struct PushAuthAlertDialogButton {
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
 * NotificationsUtils.showPushAuthAlert — MaterialAlertDialogBuilder with approve / ignore.
 * Host: WPMainActivity.launchWithNoteId after validate2FAuthorizationTokenFromIntentExtras.
 */
@ComponentV2
export struct NotificationsUtilsDialog {
  @Param title: string = '';
  @Param message: string = '';
  @Param token: string = '';
  @Event onDismiss: () => void = () => {};

  @Local private vm: NotificationsUtilsDialogViewModel = new NotificationsUtilsDialogViewModel();

  aboutToAppear(): void {
    this.vm.bindToken(this.token);
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action: PushAuthDialogPendingAction = this.vm.consumePendingAction();
    if (action === PushAuthDialogPendingAction.DISMISS) {
      this.onDismiss();
    }
  }

  build() {
    Column() {
      Text(this.title)
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 18 })
      Text(this.message)
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
        .padding({ left: 24, right: 24, top: 16, bottom: 18 })
      Row() {
        PushAuthAlertDialogButton({
          label: $r('app.string.ignore'),
          onTap: () => { this.vm.onIgnorePressed(); }
        })
        PushAuthAlertDialogButton({
          label: $r('app.string.mnu_comment_approve'),
          onTap: () => { this.vm.onApprovePressed(); }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
      .padding({ top: 2, bottom: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}