/**
 * android.app.ProgressDialog shown via ProgressDialogHelper.kt:40-44 (message, indeterminate spinner, cancelable).
 * Distinct from Compose overlay:ProgressDialog (ProgressDialog.kt) — no title, no cancel button row.
 */
@ComponentV2
export struct ProgressDialogHelperDialog {
  @Param message: ResourceStr = $r('app.string.post_preview_saving_draft');
  @Param cancelable: boolean = false;
  @Param indeterminate: boolean = true;

  build() {
    Column() {
      LoadingProgress()
        .width(40)
        .height(40)
        .color($r('app.color.colorPrimary'))
      Text(this.message)
        .fontSize(16)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .textAlign(TextAlign.Center)
        .width('100%')
        .margin({ top: 16, bottom: 16 })
    }
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .constraintSize({ minWidth: 100, minHeight: 100 })
    .width('100%')
    .padding({ left: 16, right: 16 })
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}