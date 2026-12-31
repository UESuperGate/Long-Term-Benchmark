import { webview } from '@kit.ArkWeb';
import { tintFilter } from '../pages/common/IconTint';
import {
  GutenbergEmbedWebViewPageParams,
  GutenbergEmbedWebViewPageViewModel
} from './viewmodel/GutenbergEmbedWebViewPageViewModel';

@Builder
export function GutenbergEmbedWebViewPageBuilder() {
  GutenbergEmbedWebViewPage()
}

@ComponentV2
export struct GutenbergEmbedWebViewPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  private webAttached: boolean = false;
  @Local private vm: GutenbergEmbedWebViewPageViewModel = new GutenbergEmbedWebViewPageViewModel();

  aboutToDisappear(): void {
    this.vm.clearTimers();
    if (this.webAttached) {
      try {
        this.controller.clearHistory();
        this.controller.onInactive();
      } catch (_) {
        // Web may already be destroyed.
      }
    }
  }

  private close(): void {
    this.pathStack.pop();
  }

  private injectPageStyles(): void {
    try {
      this.controller.runJavaScript(GutenbergEmbedWebViewPageViewModel.pageStartScript());
    } catch (_) {
      // Injection runs best-effort after navigation starts.
    }
  }

  private scheduleProgressHide(delayMs: number): void {
    this.vm.scheduleProgressHide(delayMs, (fn, delay) => setTimeout(fn, delay) as number);
  }

  private handleBack(): boolean {
    if (this.webAttached && this.controller.accessBackward()) {
      this.controller.backward();
      return true;
    }
    this.close();
    return true;
  }

  @Builder
  private embedToolbar() {
    Row() {
      Image($r('app.media.ic_close_24px'))
        .supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.white')))
        .width(56)
        .height(56)
        .padding(16)
        .accessibilityText($r('app.string.close_desc'))
        .accessibilityDescription($r('app.string.close_desc'))
        .onClick(() => { this.close(); })
      if (this.vm.title.length > 0) {
        Text(this.vm.title)
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.white'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
          .margin({ right: 16 })
      } else {
        Blank().layoutWeight(1)
      }
    }
    .width('100%')
    .height($r('app.float.toolbar_height'))
    .padding({ left: $r('app.float.toolbar_content_offset'), right: $r('app.float.toolbar_content_offset_end') })
    .backgroundColor($r('app.color.status_bar_color'))
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
  }

  build() {
    NavDestination() {
      Column() {
        this.embedToolbar()
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.dataUrl.length > 0) {
            Web({ src: this.vm.dataUrl, controller: this.controller })
              .javaScriptAccess(true)
              .domStorageAccess(true)
              .cacheMode(CacheMode.None)
              .width('100%')
              .height('100%')
              .backgroundColor($r('app.color.black')) // THEME-FIXED: GutenbergEmbedWebViewActivity onPageStarted embed preview always uses #000 background
              .onControllerAttached(() => {
                this.webAttached = true;
              })
              .onPageBegin(() => {
                this.injectPageStyles();
              })
              .onProgressChange((event) => {
                this.vm.onProgressChanged(event.newProgress, (delay) => this.scheduleProgressHide(delay));
              })
          }
          if (this.vm.showProgress) {
            Progress({
              value: this.vm.progress,
              total: 100,
              type: ProgressType.Linear
            })
              .width('100%')
              .height($r('app.float.progress_bar_height'))
              .hitTestBehavior(HitTestMode.None)
          }
        }
        .width('100%')
        .layoutWeight(1)
        .backgroundColor($r('app.color.black')) // THEME-FIXED: GutenbergEmbedWebViewActivity onPageStarted embed preview always uses #000 background
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.status_bar_color'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = (ctx.pathInfo.param as GutenbergEmbedWebViewPageParams) ?? {};
      this.vm.initialize(params);
    })
    .onBackPressed(() => this.handleBack())
  }
}