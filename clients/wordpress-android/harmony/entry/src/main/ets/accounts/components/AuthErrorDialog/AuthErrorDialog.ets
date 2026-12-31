import {
  AuthErrorDialogPendingAction,
  defaultAuthErrorDialogConfigureInput
} from '../../model/AuthErrorDialog/AuthErrorDialogTypes';
import { AuthErrorDialogViewModel } from '../../viewmodel/AuthErrorDialogViewModel';
import { SiteReference } from '../../../siteSettings/model/BlogPreferencesPage/SiteReference';

function newAuthErrorDialogViewModel(): AuthErrorDialogViewModel {
  const vm: AuthErrorDialogViewModel = new AuthErrorDialogViewModel();
  vm.setArgs(defaultAuthErrorDialogConfigureInput());
  return vm;
}

@ComponentV2
struct AuthErrorDialogButton {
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
 * AuthErrorDialogFragment — MaterialAlertDialogBuilder for XML-RPC auth failures.
 * Mount with PromptAction.openCustomDialog (cancelable, autoCancel true).
 */
@ComponentV2
export struct AuthErrorDialog {
  @Event onDismiss: () => void = () => {};
  @Event onOpenBlogSettings: (site: SiteReference) => void = (_site: SiteReference) => {};

  @Param vm: AuthErrorDialogViewModel = newAuthErrorDialogViewModel();

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === AuthErrorDialogPendingAction.DISMISS) {
      this.onDismiss();
      return;
    }
    if (action === AuthErrorDialogPendingAction.OPEN_BLOG_SETTINGS) {
      const payload = this.vm.takeBlogSettingsPayload();
      this.onOpenBlogSettings(payload.site);
      this.onDismiss();
    }
  }

  build() {
    Column() {
      Text(this.vm.title)
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 18 })
      Text(this.vm.message)
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
        .padding({ left: 24, right: 24, top: 16, bottom: 18 })
      Row() {
        AuthErrorDialogButton({
          label: $r('app.string.cancel'),
          onTap: () => { this.vm.onCancelTapped(); }
        })
        AuthErrorDialogButton({
          label: $r('app.string.settings'),
          onTap: () => { this.vm.onSettingsTapped(); }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
      .padding({ top: 2, bottom: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}