import { PREVIEW_MODE_ORDER, PreviewModeKey, previewModeLabel } from '../../model/KtDialog/PreviewModeTypes';
import { PreviewModeMenuItem } from './PreviewModeMenuItem';

/**
 * ListPopupWindow content from PreviewModeSelectorPopup.kt + PreviewModeMenuAdapter.kt.
 * Host mounts on anchor via `.bindMenu(isShow, () => { KtDialog({ ... }) }, { placement: Placement.BottomRight,
 * offset: { x: -margin_extra_large, y: margin_extra_large }, onDisappear })` per PreviewModeSelectorPopup init.
 */
@ComponentV2
export struct KtDialog {
  @Param selectedMode: PreviewModeKey = 'MOBILE';
  @Event onModeSelected: (mode: PreviewModeKey) => void = (_mode: PreviewModeKey) => {};
  @Event onDismiss: () => void = () => {};

  private pick(mode: PreviewModeKey): void {
    if (mode !== this.selectedMode) {
      this.onModeSelected(mode);
    }
    this.onDismiss();
  }

  build() {
    Column() {
      ForEach(PREVIEW_MODE_ORDER, (mode: PreviewModeKey) => {
        PreviewModeMenuItem({
          label: previewModeLabel(mode),
          selected: mode === this.selectedMode,
          onItemClick: () => this.pick(mode)
        })
      }, (mode: PreviewModeKey) => mode)
    }
    .width($r('app.float.web_preview_mode_popup_width'))
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
    .shadow({
      radius: $r('app.float.popup_over_toolbar_elevation'),
      color: $r('app.color.cardview_shadow_start_color'),
      offsetX: 0,
      offsetY: 2
    })
  }
}