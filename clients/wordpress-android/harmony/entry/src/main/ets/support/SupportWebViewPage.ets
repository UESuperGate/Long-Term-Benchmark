import { webview } from '@kit.ArkWeb';
import { common } from '@kit.AbilityKit';
import { SupportHelperDialog } from './components/SupportHelperDialog/SupportHelperDialog';
import { SupportChatUrlBuilder } from './util/SupportChatUrlBuilder';
import { SupportWebViewPageViewModel } from './viewmodel/SupportWebViewPageViewModel';

interface SupportWebViewParams {
  url?: string;
  URL_TO_LOAD?: string;
  extra_tags?: string[];
}

class SupportChatJsBridge {
  private onMessage: (payload: string) => void;

  constructor(onMessage: (payload: string) => void) {
    this.onMessage = onMessage;
  }

  postMessage(message: string): void {
    this.onMessage(message);
  }
}

@Builder
export function SupportWebViewPageBuilder() { SupportWebViewPage() }

@ComponentV2
export struct SupportWebViewPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  private jsBridge: SupportChatJsBridge = new SupportChatJsBridge((msg: string) => { this.onChatMessage(msg); });
  private uiContext?: common.UIAbilityContext;
  @Local private vm: SupportWebViewPageViewModel = new SupportWebViewPageViewModel();

  private onChatMessage(raw: string): void {
    void this.vm.onSupportHistoryReceived(raw, () => {
      this.pathStack.replacePathByName('UnifiedSupportPage', null);
      this.pathStack.pop();
    });
  }

  private back(): void {
    if (this.vm.url.length > 0 && this.controller.accessBackward()) {
      this.controller.backward();
    } else {
      this.pathStack.pop();
    }
  }

  private onUrlOverride(url: string): boolean {
    if (SupportChatUrlBuilder.isTrustedAssetUrl(this.vm.url) && !SupportChatUrlBuilder.isTrustedAssetUrl(url)) {
      if (this.uiContext !== undefined) {
        void this.uiContext.openLink(url);
      }
      return true;
    }
    return false;
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => { this.back(); })
            Text($r('app.string.help')).fontSize(20).margin({ left: 24 })
          }.width('100%').height(56).padding({ left: 16, right: 16 })
          Stack({ alignContent: Alignment.TopStart }) {
            if (this.vm.url.length > 0) {
              Web({ src: this.vm.url, controller: this.controller })
                .javaScriptAccess(true).domStorageAccess(true)
                .javaScriptProxy({
                  object: this.jsBridge,
                  name: 'jsObject',
                  methodList: ['postMessage'],
                  controller: this.controller
                })
                .width('100%').height('100%')
                .onPageBegin(() => { this.vm.started(); })
                .onPageEnd(() => { this.vm.finished(); })
                .onErrorReceive(() => { this.vm.error(); })
                .onOverrideUrlLoading((event) => this.onUrlOverride(event?.getRequestUrl() ?? ''))
            }
            if (this.vm.loading && this.vm.url.length > 0) {
              Progress({ value: 0, total: 100, type: ProgressType.Linear }).width('100%')
                .hitTestBehavior(HitTestMode.None)
            }
            if (this.vm.failed) {
              Column() {
                Button($r('app.string.retry')).onClick(() => { this.vm.started(); this.controller.refresh(); })
              }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            }
          }.width('100%').layoutWeight(1)
        }.width('100%').height('100%')
        if (this.vm.ticketProgress) {
          Column() {
            LoadingProgress().width(36).height(36)
            Text($r('app.string.contact_support_bot_ticket_loading')).margin({ top: 8 })
          }.padding(24).backgroundColor($r('app.color.white')).borderRadius(8)
        }
        if (this.vm.showIdentityDialog) {
          Column() {
            SupportHelperDialog({
              emailSuggestion: this.vm.identityEmailSuggestion,
              nameSuggestion: this.vm.identityNameSuggestion,
              isNameInputHidden: false,
              onDismiss: () => { this.vm.onIdentityCancelled(); },
              onEmailAndNameSelected: (email: string, name: string) => {
                void this.vm.onIdentityConfirmed(email, name);
              }
            })
          }.width('90%').padding(16).backgroundColor($r('app.color.white'))
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        this.uiContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const params = ctx.pathInfo.param as SupportWebViewParams;
        const direct = params?.URL_TO_LOAD ?? params?.url ?? '';
        if (direct.length > 0) {
          this.vm.setUrl(direct);
        }
        if (params?.extra_tags !== undefined) {
          this.vm.extraTags = params.extra_tags;
        }
      })
      .onBackPressed(() => { this.back(); return true; })
  }
}