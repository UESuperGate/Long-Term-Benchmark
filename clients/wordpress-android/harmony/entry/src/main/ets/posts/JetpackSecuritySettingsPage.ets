import { webview } from '@kit.ArkWeb'
import { JetpackSecuritySettingsPageViewModel } from './viewmodel/JetpackSecuritySettingsPageViewModel'
import { SiteRouteParams } from '../sites/repository/SiteRepository'

@Builder
export function JetpackSecuritySettingsPageBuilder() { JetpackSecuritySettingsPage() }

@ComponentV2
export struct JetpackSecuritySettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  private webController: webview.WebviewController = new webview.WebviewController()
  @Local private vm: JetpackSecuritySettingsPageViewModel = new JetpackSecuritySettingsPageViewModel()
  @Local private showLearnMore: boolean = false

  @Builder
  private preference(title: Resource, key: string) {
    Row() {
      Text(title).layoutWeight(1).fontSize(16).opacity(this.vm.enabled(key) ? 1 : 0.4)
      Toggle({ type: ToggleType.Switch, isOn: this.vm.value(key) })
        .enabled(this.vm.enabled(key))
        .onChange((checked: boolean) => this.vm.setValue(key, checked))
    }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16 })
    Divider()
  }

  @Builder
  private category(title: Resource) {
    Text(title).fontSize(14).width('100%').padding({ left: 16, right: 16, top: 24, bottom: 8 })
  }

  @Builder
  private learnMoreContent() {
    Column() {
      Row() {
        Text($r('app.string.site_settings_learn_more_header')).layoutWeight(1).fontSize(20)
        Text($r('app.string.close')).onClick(() => { this.showLearnMore = false })
      }.width('100%').padding(16)
      Web({ src: 'https://jetpack.com/support/sso/', controller: this.webController })
        .javaScriptAccess(true).width('100%').layoutWeight(1)
        .onOverrideUrlLoading((request: WebResourceRequest) => request.getRequestUrl() !== 'https://jetpack.com/support/sso/')
    }.height('100%').width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).accessibilityText($r('app.string.navigate_back_desc'))
            .accessibilityDescription($r('app.string.navigate_back_desc'))
            .onClick(() => this.pathStack.pop(true))
          Text($r('app.string.jetpack_security_setting_title')).fontSize(20).margin({ left: 16 })
        }.height(56).width('100%').padding({ left: 16, right: 16 })
        Scroll() {
          Column() {
            this.preference($r('app.string.jetpack_monitor_uptime_title'), 'monitor')
            this.preference($r('app.string.jetpack_send_email_notifications_title'), 'email')
            this.preference($r('app.string.jetpack_send_wp_notifications_title'), 'wp')
            this.category($r('app.string.jetpack_prevent_brute_force_category_title'))
            this.preference($r('app.string.jetpack_prevent_brute_force_title'), 'protect')
            this.category($r('app.string.jetpack_wpcom_sign_in_category_title'))
            this.preference($r('app.string.jetpack_allow_wpcom_sign_in_title'), 'sso')
            this.preference($r('app.string.jetpack_match_wpcom_via_email_title'), 'match')
            this.preference($r('app.string.jetpack_require_two_factor_title'), 'twoFactor')
            Button($r('app.string.learn_more')).margin({ left: 16, top: 8, bottom: 16 })
              .onClick(() => { this.showLearnMore = true })
              .bindSheet(this.showLearnMore!!, this.learnMoreContent(), { height: SheetSize.LARGE, showClose: false, backgroundColor: $r('app.color.background_color') })
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.align(Alignment.TopStart).layoutWeight(1).width('100%')
      }.height('100%').width('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.background_color'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as SiteRouteParams
        this.vm.initialize(params)
        this.vm.onFirstAppear()
      })
      .onShown(() => { this.vm.onForeground() })
      .onBackPressed(() => { this.pathStack.pop(true); return true })
  }
}
