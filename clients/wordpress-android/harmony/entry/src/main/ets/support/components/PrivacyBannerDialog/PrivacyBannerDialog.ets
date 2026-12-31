import {
  PrivacyBannerPendingAction
} from '../../model/PrivacyBannerDialog/PrivacyBannerTypes';
import { PrivacyBannerDialogViewModel } from '../../viewmodel/PrivacyBannerDialogViewModel';

/**
 * PrivacyBannerFragment bottom sheet content (PrivacyBannerScreen.kt / PrivacyBannerFragment.kt).
 * Host must disable scrim dismiss and back cancel (setCancelable(false), setCanceledOnTouchOutside(false)).
 */
@ComponentV2
export struct PrivacyBannerDialog {
  @Event onDismiss: () => void = () => {};
  /** // OVERLAY edge: AppSettingsPage — WPMainActivityViewModel.onPrivacySettingsTapped */
  @Event onShowSettings: () => void = () => {};
  @Event onShowErrorOnSettings: (requestedAnalyticsEnabled: boolean) => void = (_value: boolean) => {};

  @Local private vm: PrivacyBannerDialogViewModel = new PrivacyBannerDialogViewModel();

  aboutToAppear(): void {
    this.vm.start();
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    this.dispatchPendingAction();
  }

  private dispatchPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === PrivacyBannerPendingAction.NONE) {
      return;
    }
    if (action === PrivacyBannerPendingAction.DISMISS) {
      this.onDismiss();
    } else if (action === PrivacyBannerPendingAction.SHOW_SETTINGS) {
      this.onShowSettings();
    } else if (action === PrivacyBannerPendingAction.SHOW_ERROR_ON_SETTINGS) {
      this.onShowErrorOnSettings(this.vm.settingsErrorRequestedValue);
      this.onDismiss();
      return;
    }
    this.onDismiss();
  }

  @Builder
  private saveButtonLabel() {
    if (this.vm.loading) {
      LoadingProgress()
        .width(24)
        .height(24)
        .color($r('app.color.white'))
    } else if (this.vm.showError) {
      Text($r('app.string.retry'))
        .fontColor($r('app.color.white'))
    } else {
      Text($r('app.string.privacy_banner_save'))
        .fontColor($r('app.color.white'))
    }
  }

  build() {
    Column() {
      Scroll() {
        Column() {
          Text($r('app.string.privacy_banner_title'))
            .fontSize($r('app.float.text_sz_extra_large'))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.m3_sys_color_light_on_surface'))
            .width('100%')
            .padding({ left: 16, right: 16 })

          Text($r('app.string.privacy_banner_description'))
            .fontSize($r('app.float.text_sz_medium'))
            .fontColor($r('app.color.m3_sys_color_light_on_surface'))
            .width('100%')
            .margin({ top: 8 })
            .padding({ left: 16, right: 16 })

          Row() {
            Text($r('app.string.privacy_banner_analytics'))
              .fontSize($r('app.float.text_sz_medium'))
              .fontColor($r('app.color.m3_sys_color_light_on_surface'))
              .margin({ left: 16 })
              .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.vm.analyticsSwitchEnabled })
              .margin({ right: 16 })
              .onChange((value: boolean) => this.vm.onAnalyticsEnabledChanged(value))
          }
          .width('100%')
          .margin({ top: 8 })
          .justifyContent(FlexAlign.Start)
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.vm.onAnalyticsEnabledChanged(!this.vm.analyticsSwitchEnabled);
          })

          Text($r('app.string.privacy_banner_analytics_description'))
            .fontSize(14)
            .fontColor($r('app.color.m3_sys_color_light_on_surface'))
            .opacity(0.6)
            .lineHeight(20)
            .width('100%')
            .margin({ top: 8 })
            .padding({ left: 16, right: 64 })

          if (this.vm.showError) {
            Text($r('app.string.privacy_banner_error_save'))
              .fontSize(14)
              .fontColor($r('app.color.m3_sys_color_light_error'))
              .lineHeight(20)
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 8 })
              .padding({ left: 16, right: 16 })
          }

          Row() {
            Button({ type: ButtonType.Normal }) {
              Text($r('app.string.privacy_banner_settings'))
                .fontSize($r('app.float.text_sz_medium'))
                .fontColor($r('app.color.m3_sys_color_light_on_surface'))
            }
              .layoutWeight(1)
              .height(48)
              .backgroundColor($r('app.color.m3_sys_color_light_surface'))
              .borderWidth(1)
              .borderColor($r('app.color.chucker_color_on_surface'))
              .borderRadius(8)
              .onClick(() => this.vm.onSettingsPressed())

            Button({ type: ButtonType.Normal }) {
              this.saveButtonLabel()
            }
              .layoutWeight(1)
              .margin({ left: 8 })
              .height(48)
              .backgroundColor($r('app.color.m3_sys_color_light_primary'))
              .borderRadius(8)
              .enabled(!this.vm.loading)
              .onClick(() => this.vm.onSavePressed())
          }
          .width('100%')
          .margin({ top: 16 })
          .padding({ left: 16, right: 16 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ top: 16, bottom: 16 })
      }
      .width('100%')
      .align(Alignment.TopStart)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}