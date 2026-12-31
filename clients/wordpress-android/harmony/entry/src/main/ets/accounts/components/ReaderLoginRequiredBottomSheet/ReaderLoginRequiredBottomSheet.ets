import { BottomSheetHandleView } from '../../../pages/components/MainBottomSheet/BottomSheetHandleView';
import {
  ReaderLoginRequiredBottomSheetViewModel,
  ReaderLoginRequiredPendingAction
} from '../../viewmodel/ReaderLoginRequiredBottomSheetViewModel';

/**
 * Bottom sheet prompting WordPress.com login when a logged-out user needs auth
 * (ReaderLoginRequiredBottomSheetFragment.kt, subfilter_page_fragment.xml empty state).
 */
@ComponentV2
export struct ReaderLoginRequiredBottomSheet {
  @Event onDismiss: () => void = () => {};
  @Event onOpenMeTab: () => void = () => {};

  @Local private vm: ReaderLoginRequiredBottomSheetViewModel = new ReaderLoginRequiredBottomSheetViewModel();

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    this.dispatchPendingAction();
  }

  private dispatchPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === ReaderLoginRequiredPendingAction.NONE) {
      return;
    }
    if (action === ReaderLoginRequiredPendingAction.OPEN_ME_TAB) {
      this.onOpenMeTab();
    }
    this.onDismiss();
  }

  @Builder
  private loginRequiredEmptyState() {
    Column() {
      Text(this.vm.messageRes)
        .fontSize($r('app.float.text_sz_medium'))
        .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
        .textAlign(TextAlign.Center)
        .maxLines(0)
        .constraintSize({ maxWidth: $r('app.float.reader_subfilter_empty_content_max_width') })
        .margin({ bottom: $r('app.float.margin_extra_extra_medium_large') })

      Button(this.vm.primaryActionRes, { type: ButtonType.Normal, stateEffect: true })
        .width('100%')
        .constraintSize({ minHeight: $r('app.float.default_dialog_button_height') })
        .fontSize($r('app.float.text_sz_large'))
        .fontColor($r('app.color.reader_button_primary_text'))
        .backgroundColor($r('app.color.reader_button_primary_background'))
        .padding({
          top: $r('app.float.margin_large'),
          bottom: $r('app.float.margin_large'),
          left: $r('app.float.margin_extra_large'),
          right: $r('app.float.margin_extra_large')
        })
        .margin({ bottom: $r('app.float.margin_small') })
        .onClick(() => this.vm.onPrimaryActionTap())
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding($r('app.float.margin_extra_large'))
    .accessibilityGroup(true)
  }

  build() {
    Column() {
      BottomSheetHandleView()
        .margin({ bottom: $r('app.float.margin_small') })
      this.loginRequiredEmptyState()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}