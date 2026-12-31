import { QRCodeAuthPageViewModel } from './viewmodel/QRCodeAuthPageViewModel';

@Builder
export function QRCodeAuthPageBuilder() { QRCodeAuthPage() }

@ComponentV2
export struct QRCodeAuthPage {
  @Local vm: QRCodeAuthPageViewModel = new QRCodeAuthPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private launchScanner(): void {
    this.vm.scanAgain();
    this.pathStack.pushPathByName('BarcodeScanningPage', null, (info: PopInfo) => {
      if (info.result === undefined || info.result === null) {
        this.pathStack.pop();
        return;
      }
      this.vm.ingestScanPayload(info.result as Record<string, Object>);
    });
  }

  private title(): Resource {
    switch (this.vm.screen) {
      case 'done': return $r('app.string.qrcode_auth_flow_done_title');
      case 'expired': return $r('app.string.qrcode_auth_flow_error_expired_title');
      case 'offline': return $r('app.string.qrcode_auth_flow_error_no_connection_title');
      case 'failed': return $r('app.string.qrcode_auth_flow_error_auth_failed_title');
      case 'timeout': return $r('app.string.qrcode_auth_flow_timeout_title');
      case 'validated':
      case 'authenticating':
        return this.vm.browser.length > 0 ?
          $r('app.string.qrcode_auth_flow_validated_title', this.vm.browser, this.vm.location) :
          $r('app.string.qrcode_auth_flow_validated_default_title', this.vm.location);
      default: return $r('app.string.qrcode_auth_flow_error_invalid_data_title');
    }
  }

  private subtitle(): Resource {
    switch (this.vm.screen) {
      case 'done': return $r('app.string.qrcode_auth_flow_done_subtitle');
      case 'expired': return $r('app.string.qrcode_auth_flow_error_expired_subtitle');
      case 'offline': return $r('app.string.qrcode_auth_flow_error_no_connection_subtitle');
      case 'failed': return $r('app.string.qrcode_auth_flow_error_auth_failed_subtitle');
      case 'timeout': return $r('app.string.qrcode_auth_flow_timeout_subtitle');
      case 'validated':
      case 'authenticating': return $r('app.string.qrcode_auth_flow_validated_subtitle');
      default: return $r('app.string.qrcode_auth_flow_error_invalid_data_subtitle');
    }
  }

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          if (this.vm.screen === 'loading') {
            LoadingProgress()
          } else if (this.vm.screen !== 'scanning') {
            Text(this.title()).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
              .padding({ left: 30, right: 30, top: 30 }).width('100%')
            Text(this.subtitle()).fontSize(17).textAlign(TextAlign.Center)
              .padding({ left: 30, right: 30, top: 20 }).width('100%')
            Button(this.vm.screen === 'done' ? $r('app.string.qrcode_auth_flow_dismiss') :
              (this.vm.screen === 'validated' || this.vm.screen === 'authenticating' ?
                $r('app.string.qrcode_auth_flow_validated_primary_action') : $r('app.string.qrcode_auth_flow_scan_again')))
              .enabled(this.vm.screen !== 'authenticating').width('100%')
              .onClick(() => {
                if (this.vm.screen === 'done') { this.pathStack.pop(); }
                else if (this.vm.screen === 'validated') { void this.vm.authenticate(); }
                else { this.launchScanner(); }
              })
            if (this.vm.screen !== 'done') {
              Button($r('app.string.cancel')).enabled(this.vm.screen !== 'authenticating').width('100%')
                .onClick(() => { this.pathStack.pop(); })
            }
            if (this.vm.screen === 'authenticating') { LoadingProgress() }
          }
        }.width('100%').constraintSize({ minHeight: '100%' }).justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
      }.width('100%').height('100%').align(Alignment.TopStart)
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      // TODO(data-layer): deep-link validation uses the authenticated QR login service.
      const params = context.pathInfo.param as Record<string, Object> | undefined;
      if (params && params['is_deep_link_key'] === true) {
        const uri = String(params['deep_link_uri_key'] ?? '');
        if (uri.length > 0) { this.vm.setDeepLink(uri); }
        else { this.vm.scanReceived(); }
      } else {
        this.launchScanner();
      }
    }).onBackPressed(() => { this.pathStack.pop(); return true; })
  }
}
