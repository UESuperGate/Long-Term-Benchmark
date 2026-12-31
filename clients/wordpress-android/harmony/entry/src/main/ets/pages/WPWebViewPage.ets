import { webview } from '@kit.ArkWeb';
import { common } from '@kit.AbilityKit';
import { Want } from '@kit.AbilityKit';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { WPWebProgressLayout } from './components/WPWebViewPage/ProgressLayout';
import { WPWebViewPageViewModel, WPWebViewRouteParams } from './viewmodel/WPWebViewPageViewModel';

@Builder
export function WPWebViewPageBuilder() {
  WPWebViewPage();
}

@ComponentV2
export struct WPWebViewPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  private uiContext?: common.UIAbilityContext;
  @Local private vm: WPWebViewPageViewModel = new WPWebViewPageViewModel();
  @Local private currentUrl: string = '';

  private navigateBack(): void {
    if (this.controller.accessBackward()) {
      this.controller.backward();
      this.vm.canBack = this.controller.accessBackward();
      this.vm.canForward = this.controller.accessForward();
    } else {
      this.pathStack.pop();
    }
  }

  private async sharePage(): Promise<void> {
    if (this.uiContext === undefined) {
      return;
    }
    const want: Want = {
      action: 'ohos.want.action.sendData',
      type: 'text/plain',
      parameters: {
        'ohos.extra.param.SHARE_DATA': this.vm.shareUrl(this.currentUrl),
        'ohos.extra.param.SHARE_TITLE': this.vm.shareSubject
      }
    };
    try {
      await this.uiContext.startAbility(want);
    } catch (_e) {
      // ignore
    }
  }

  private async openExternal(): Promise<void> {
    const url = this.vm.externalUrl(this.currentUrl);
    if (this.uiContext !== undefined && url.length > 0) {
      try {
        await this.uiContext.openLink(url);
      } catch (_e) {
        // ignore
      }
    }
  }

  private loadCurrent(): void {
    if (this.vm.invalidParams) {
      return;
    }
    if (this.vm.shouldPostAuthForm()) {
      const html = this.vm.buildAuthPostHtml();
      if (html !== undefined) {
        this.controller.loadData(html, 'text/html', 'UTF-8', this.vm.authUrl);
        return;
      }
    }
    if (this.vm.url.length > 0) {
      this.controller.loadUrl(this.vm.url);
    }
  }

  private applyPreviewWidth(): void {
    const width = this.vm.previewWidthVp();
    this.controller.runJavaScript(`document.body.style.maxWidth='${width}px';document.body.style.margin='0 auto';`);
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).onClick(() => this.navigateBack())
          Column() {
            Text(this.vm.title.length > 0 ? this.vm.title : this.vm.host).fontSize(18).maxLines(1)
            if (this.vm.host.length > 0) {
              Text(this.vm.host).fontSize(12).maxLines(1)
            }
          }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
          Text('↻').fontSize(22).onClick(() => { this.vm.started(); this.controller.refresh(); })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        if (this.vm.invalidParams) {
          Column() {
            if (this.vm.directMessageRes !== undefined) {
              Text(this.vm.directMessageRes).fontSize(18)
            } else {
              Text($r('app.string.error_generic')).fontSize(18)
            }
            Button($r('app.string.close')).margin({ top: 16 }).onClick(() => this.pathStack.pop())
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Stack({ alignContent: Alignment.TopStart }) {
            Web({ src: this.vm.url, controller: this.controller })
              .javaScriptAccess(true).domStorageAccess(true)
              .width('100%').height('100%')
              .onPageBegin((event: OnPageBeginEvent) => {
                this.vm.started();
                this.currentUrl = event.url.length > 0 ? event.url : this.vm.url;
              })
              .onPageEnd(() => {
                this.vm.finished();
                this.vm.canBack = this.controller.accessBackward();
                this.vm.canForward = this.controller.accessForward();
                if (this.vm.showPreview) {
                  setTimeout(() => { this.applyPreviewWidth(); }, 250);
                }
              })
              .onErrorReceive(() => { this.vm.error(); })
              .onOverrideUrlLoading((request: WebResourceRequest) => {
                const target = request.getRequestUrl();
                if (target.startsWith('file:///android_asset/webkit/')) {
                  return true;
                }
                if (target.length > 0 && this.vm.host.length > 0) {
                  const hostMatch = target.match(/^https?:\/\/([^/?#]+)/i);
                  const targetHost = hostMatch ? hostMatch[1] : '';
                  if (targetHost.length > 0 && targetHost !== this.vm.host && !target.startsWith('blob:')) {
                    void this.openExternal();
                    return true;
                  }
                }
                return false;
              })
            if (this.vm.loading) {
              WPWebProgressLayout()
            }
            if (this.vm.failed) {
              Column() {
                Text($r('app.string.error_network_connection'))
                Button($r('app.string.retry')).onClick(() => {
                  this.vm.started();
                  this.loadCurrent();
                })
              }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            }
          }.width('100%').layoutWeight(1)
          Row() {
            Button('◀').enabled(this.vm.canBack).onClick(() => {
              this.controller.backward();
              this.vm.canBack = this.controller.accessBackward();
              this.vm.canForward = this.controller.accessForward();
            })
            Button('▶').enabled(this.vm.canForward).onClick(() => {
              this.controller.forward();
              this.vm.canBack = this.controller.accessBackward();
              this.vm.canForward = this.controller.accessForward();
            })
            Button($r('app.string.button_share')).onClick(() => { void this.sharePage(); })
            Button($r('app.string.reader_open_in_browser')).onClick(() => { void this.openExternal(); })
            if (this.vm.showPreview) {
              Button('📱').onClick(() => {
                this.vm.togglePreviewMode();
                this.loadCurrent();
              })
            }
          }.width('100%').padding(8).justifyContent(FlexAlign.SpaceAround)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        this.uiContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
        AccountSessionStore.hydrate().then(() => {
          this.vm.configure(ctx.pathInfo.param as WPWebViewRouteParams);
          if (this.vm.invalidParams) {
            return;
          }
          this.loadCurrent();
        });
      })
      .onBackPressed(() => {
        this.navigateBack();
        return true;
      })
  }
}