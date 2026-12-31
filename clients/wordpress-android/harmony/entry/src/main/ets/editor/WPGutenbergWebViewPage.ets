import webview from '@ohos.web.webview';
import { GutenbergWebViewPageParams, WPGutenbergWebViewPageViewModel } from './viewmodel/WPGutenbergWebViewPageViewModel';

@Builder
export function WPGutenbergWebViewPageBuilder() {
  WPGutenbergWebViewPage()
}

@ComponentV2
export struct WPGutenbergWebViewPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  @Local private vm: WPGutenbergWebViewPageViewModel = new WPGutenbergWebViewPageViewModel();

  build() {
    NavDestination() {
      Column() {
        if (this.vm.urlToLoad.length > 0) {
          Web({ src: this.vm.urlToLoad, controller: this.controller })
            .width('100%')
            .layoutWeight(1)
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .title(this.vm.blockTitle.length > 0 ? $r('app.string.menu_toolbar_title', this.vm.blockTitle) : '')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.initialize((ctx.pathInfo.param as GutenbergWebViewPageParams) ?? {});
    })
  }
}
