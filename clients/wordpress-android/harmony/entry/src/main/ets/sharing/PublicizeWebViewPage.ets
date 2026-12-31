import { webview } from '@kit.ArkWeb';
import { PublicizeWebViewPageViewModel } from './viewmodel/PublicizeWebViewPageViewModel';
import { buildAutoPostHtml } from '../plugins/jetpack/WebFormPostHtml';

@ComponentV2
export struct PublicizeWebViewPage {
  @Param serviceId: string = '';
  @Param connectionId: number = 0;
  @Param onVerify: (serviceId: string, denied: boolean) => void = () => {};
  @Param onClose: () => void = () => {};
  @Local private vm: PublicizeWebViewPageViewModel = new PublicizeWebViewPageViewModel();
  private controller: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    this.vm.onVerifySuccess = (sid: string, denied: boolean) => { this.onVerify(sid, denied); };
    const fields = this.vm.resolveAuthUrl(this.serviceId, this.connectionId);
    const html = buildAutoPostHtml('https://wordpress.com/wp-login.php', fields.toRecord());
    this.controller.loadData(html, 'text/html', 'UTF-8', 'https://wordpress.com/wp-login.php');
  }

  build() {
    Column() {
      Row() {
        Text('✕').fontSize(24).padding(12).onClick(() => { this.onClose(); })
        Text(this.vm.pageTitle).layoutWeight(1)
      }.width('100%')
      Stack() {
        Web({ src: this.vm.url, controller: this.controller })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .cacheMode(CacheMode.None)
          .onProgressChange((event) => { this.vm.onProgress(event?.newProgress ?? 0); })
          .onTitleReceive((event) => {
            const title = event?.title ?? '';
            if (!title.toLowerCase().startsWith('http')) {
              this.vm.pageTitle = title;
            }
          })
          .onUrlLoadIntercept((event) => {
            const request = event?.data as WebResourceRequest;
            const url = request !== undefined ? request.getRequestUrl() : '';
            this.vm.onPageFinished(url);
            return false;
          })
        if (this.vm.loading) {
          LoadingProgress().width(40).height(40)
        }
      }.layoutWeight(1)
    }.width('100%').height('100%')
  }
}