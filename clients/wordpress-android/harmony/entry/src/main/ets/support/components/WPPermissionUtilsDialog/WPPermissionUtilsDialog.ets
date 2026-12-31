import { WPPermissionUtilsDialogPendingAction } from '../../model/WPPermissionUtilsDialog/WPPermissionUtilsDialogTypes';
import { WPPermissionUtilsDialogViewModel } from '../../viewmodel/WPPermissionUtilsDialogViewModel';

@ComponentV2
struct WPPermissionUtilsDialogButton {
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
 * WPPermissionUtils.showPermissionAlwaysDeniedDialog — MaterialAlertDialogBuilder.
 * WPPermissionUtils.java:237-247 — title, Html message, edit permissions / not now.
 */
@ComponentV2
export struct WPPermissionUtilsDialog {
  @Param permissionLabel: ResourceStr = $r('app.string.unknown');
  @Event onDismiss: () => void = () => {};
  @Event onOpenAppSettings: () => void = () => {};

  @Local private vm: WPPermissionUtilsDialogViewModel = new WPPermissionUtilsDialogViewModel();

  aboutToAppear(): void {
    this.refreshMessage();
  }

  @Monitor('permissionLabel')
  private onPermissionLabelChanged(): void {
    this.refreshMessage();
  }

  private refreshMessage(): void {
    const manager = this.getUIContext().getHostContext()?.resourceManager;
    this.vm.bindPermissionLabel(this.permissionLabel, manager);
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === WPPermissionUtilsDialogPendingAction.DISMISS) {
      this.onDismiss();
      return;
    }
    if (action === WPPermissionUtilsDialogPendingAction.OPEN_APP_SETTINGS) {
      this.onOpenAppSettings();
      this.onDismiss();
    }
  }

  build() {
    Column() {
      Text($r('app.string.permissions_denied_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 18 })
      Column() {
        if (this.vm.message.lead.length > 0) {
          Text(this.vm.message.lead)
            .fontSize(16)
            .fontColor($r('app.color.reader_improvements_recommended_section_text'))
            .width('100%')
            .margin({ bottom: 16 })
        }
        Text() {
          Span(this.vm.message.beforeBold)
          Span(this.vm.message.bold).fontWeight(FontWeight.Bold)
          Span(this.vm.message.afterBold)
        }
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 24, right: 24, top: 16, bottom: 18 })
      Row() {
        WPPermissionUtilsDialogButton({
          label: $r('app.string.button_not_now'),
          onTap: () => { this.vm.onNotNowPressed(); }
        })
        WPPermissionUtilsDialogButton({
          label: $r('app.string.button_edit_permissions'),
          onTap: () => { this.vm.onEditPermissionsPressed(); }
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