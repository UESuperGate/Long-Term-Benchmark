/** Matches Android TAG in PrivateAtCookieRefreshProgressDialog.kt companion. */
export const PRIVATE_AT_COOKIE_PROGRESS_DIALOG_TAG: string = 'private_at_cookie_progress_dialog';

/**
 * Indeterminate progress while private AT / private WP.com cookies refresh.
 * PrivateAtCookieRefreshProgressDialog.kt:15-19 ProgressDialog.show(..., indeterminate=true, cancelable=true).
 * Compose equivalent: ui/compose/components/ProgressDialog.kt (spinner + message, no title).
 */
@ComponentV2
export struct PrivateAtCookieRefreshProgressDialog {
  build() {
    Column() {
      LoadingProgress()
        .width(40)
        .height(40)
        .color($r('app.color.colorPrimary'))
      Text($r('app.string.media_accessing_progress'))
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