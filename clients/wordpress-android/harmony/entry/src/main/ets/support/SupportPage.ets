import { WebViewRouteParams } from '../navigation/CommonRouteParams';
import { common } from '@kit.AbilityKit';
import { SupportPageViewModel } from './viewmodel/SupportPageViewModel';

@Builder
export function SupportPageBuilder() { SupportPage() }

@ComponentV2
export struct SupportPage {
  private pathStack: NavPathStack = new NavPathStack();
  private uiContext?: common.UIAbilityContext;
  @Local private vm: SupportPageViewModel = new SupportPageViewModel();

  @Builder private divider() { Divider().opacity(0.5) }
  @Builder private heading(title: Resource) {
    Text(title).fontWeight(FontWeight.Medium).fontSize(14).width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }
  @Builder private option(title: Resource, description: Resource, action: () => void) {
    Column() {
      Text(title).fontSize(16).fontWeight(FontWeight.Medium)
      Text(description).fontSize(14).margin({ top: 4 })
    }.width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 16, right: 16, top: 16, bottom: 16 }).onClick(action)
  }
  @Builder private retentionChoice(label: Resource, index: number) {
    Row() {
      Radio({ value: index.toString(), group: 'retention' })
        .checked(this.vm.selectedPeriod === index)
        .onChange((checked: boolean) => { if (checked) this.vm.selectedPeriod = index })
      Text(label).fontSize(16)
    }.width('100%').onClick(() => { this.vm.selectedPeriod = index })
  }
  @Builder private trackingDialog() {
    Column() {
      if (this.vm.dialog === 'enable') {
        Text($r('app.string.track_network_requests')).fontSize(20)
        Text($r('app.string.network_requests_enable_dialog_description')).fontSize(14).margin({ top: 16, bottom: 12 })
        this.retentionChoice($r('app.string.network_requests_retention_one_hour'), 0)
        this.retentionChoice($r('app.string.network_requests_retention_one_day'), 1)
        this.retentionChoice($r('app.string.network_requests_retention_one_week'), 2)
        this.retentionChoice($r('app.string.network_requests_retention_until_cleared'), 3)
      } else {
        Text($r('app.string.network_requests_disable_tracking_title')).fontSize(20)
        Text($r('app.string.network_requests_disable_tracking_description')).fontSize(14).margin({ top: 16, bottom: 12 })
      }
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.vm.dismissDialog(); })
        if (this.vm.dialog === 'enable') {
          Button($r('app.string.network_requests_enable')).onClick(() => { void this.vm.confirmTracking(); })
        } else {
          Button($r('app.string.network_requests_disable')).onClick(() => { void this.vm.confirmTracking(); })
        }
      }.width('100%').justifyContent(FlexAlign.End)
    }.width('90%').padding(24).backgroundColor($r('app.color.white'))
      .alignItems(HorizontalAlign.Start)
  }

  private async openHelpCenter(): Promise<void> {
    const url = 'https://apps.wordpress.com/support/mobile';
    if (this.uiContext !== undefined) {
      try {
        await this.uiContext.openLink(url);
      } catch (_e) {
        const webParams: WebViewRouteParams = { url_to_load: url };
        this.pathStack.pushPathByName('WPWebViewPage', webParams);
      }
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
              .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
            Text($r('app.string.support_screen_title')).fontSize(22).layoutWeight(1).margin({ left: 16 })
          }.height(64).width('100%').padding({ left: 16, right: 16 })
          Scroll() {
            Column() {
              if (this.vm.loggedIn) {
                Row() {
                  if (this.vm.avatarUrl.length > 0) {
                    Image(this.vm.avatarUrl).width(64).height(64).borderRadius(32)
                  } else { Image($r('app.media.ic_user_white_24dp')).width(64).height(64).borderRadius(32) }
                  Column() {
                    Text(this.vm.userName).fontWeight(FontWeight.Bold).fontSize(24)
                    Text(this.vm.userEmail).fontSize(16)
                  }.alignItems(HorizontalAlign.Start).margin({ left: 16 })
                }.width('100%').padding({ left: 16, right: 16, top: 24, bottom: 24 })
              } else {
                Button($r('app.string.support_screen_login_button'))
                  .width('100%').onClick(() => {
                    this.pathStack.pushPathByName('LoginShell', 'LoginPrologueRevampedPage', () => {
                      void this.vm.refresh();
                    })
                  })
                Text($r('app.string.support_screen_login_description')).fontSize(14).textAlign(TextAlign.Center)
                  .width('100%').margin({ top: 8 })
              }
              this.divider()
              this.heading($r('app.string.support_screen_how_can_we_help_title'))
              this.divider()
              this.option($r('app.string.support_screen_help_center_title'), $r('app.string.support_screen_help_center_description'), () => {
                void this.openHelpCenter();
              })
              this.divider()
              if (this.vm.showUnifiedSupport && this.vm.loggedIn) {
                this.option($r('app.string.support_screen_unified_support_title'), $r('app.string.support_screen_unified_support_description'), () => {
                  this.pathStack.pushPathByName('UnifiedSupportPage', null)
                })
                this.divider()
              }
              this.heading($r('app.string.support_screen_diagnostics_section_title'))
              this.divider()
              this.option($r('app.string.support_screen_application_logs_title'), $r('app.string.support_screen_application_logs_description'), () => {
                this.pathStack.pushPathByName('LogsPage', null)
              })
              this.divider()
              if (this.vm.showNetworkDebugging) {
                Row() {
                  Column() {
                    Text($r('app.string.track_network_requests')).fontSize(16).fontWeight(FontWeight.Medium)
                    Text($r('app.string.track_network_requests_description')).fontSize(14).margin({ top: 4 })
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                  Toggle({ type: ToggleType.Switch, isOn: this.vm.tracking })
                    .onChange(() => this.vm.toggleTracking())
                }.width('100%').padding(16)
                if (this.vm.tracking) {
                  Text(this.vm.retentionSummary()).padding({ left: 16, bottom: 8 })
                  Text($r('app.string.view_network_requests')).width('100%').padding(16).onClick(() => {
                    // Chucker equivalent pending wiring.md shared network inspector
                  })
                }
                this.divider()
              }
              Text($r('app.string.version_with_name_param', this.vm.appVersion.length > 0 ? this.vm.appVersion : '—'))
                .width('100%').textAlign(TextAlign.Center).padding({ top: 24, bottom: 24 })
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).align(Alignment.TopStart)
        }.width('100%').height('100%')
        if (this.vm.dialog.length > 0) {
          Column() { this.trackingDialog() }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .backgroundColor('rgba(0,0,0,0.35)')
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.uiContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      void this.vm.refresh();
    }).onShown(() => {
      void this.vm.refresh();
    })
  }
}