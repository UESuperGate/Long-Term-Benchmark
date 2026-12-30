import { common } from '@kit.AbilityKit'
import { webview } from '@kit.ArkWeb'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { SingleWebViewPageViewModel, SingleWebViewParams } from './viewmodel/SingleWebViewPageViewModel'

@Builder
export function SingleWebViewPageBuilder() {
  SingleWebViewPage()
}

@ComponentV2
export struct SingleWebViewPage {
  private pathStack: NavPathStack = new NavPathStack()
  private webController: webview.WebviewController = new webview.WebviewController()
  @Local private vm: SingleWebViewPageViewModel = new SingleWebViewPageViewModel()

  private openExternal(url: string): void {
    if (!url) return
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {})
  }

  private goBack(): void {
    // TODO(data-layer) Forward pageContentInfo donation and year-in-review analytics on article return.
    if (this.vm.pageTitleToLoadOnBackPress) {
      this.pathStack.replacePathByName('PagePage', { title: this.vm.pageTitleToLoadOnBackPress })
    } else {
      this.pathStack.pop()
    }
  }

  private backPressed(): void {
    if (!this.vm.isWebForm && this.webController.accessBackward()) {
      this.webController.backward()
    } else {
      this.goBack()
    }
  }

  private pageFinished(url: string): void {
    this.vm.pageFinished(url)
    const shim = "(function(){let style=document.createElement('style');" +
      "style.innerHTML='.header-chrome { visibility: hidden; margin-top: 0px; height: 0px; } " +
      "#page-secondary-actions { display: none; } .mw-footer { padding-bottom: 0px; } " +
      ".page-actions-menu { display: none; } .minerva__tab-container { display: none; } " +
      ".banner-container { display: none; }';document.head.appendChild(style);})();"
    this.webController.runJavaScript(shim).catch(() => {})
  }

  @Builder
  private externalMenu() {
    Menu() {
      MenuItem() {
        Row({ space: 16 }) {
          Image($r('app.media.ic_open_in_new_black_24px'))
            .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
          Text($r('app.string.menu_single_webview_open_external'))
            .fontSize(16).fontColor(wikiTheme.primary)
        }.padding({ left: 16, right: 16, top: 13, bottom: 13 })
      }.onClick(() => this.openExternal(this.vm.currentUrl))
    }.backgroundColor(wikiTheme.paper).borderRadius(4)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Blank().layoutWeight(1)
          if (!this.vm.loading && this.vm.currentUrl) {
            Image($r('app.media.ic_more_vert_white_24dp'))
              .width(48).height(48).padding(12).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.primary))
              .accessibilityText($r('app.string.nav_item_more'))
              .accessibilityDescription($r('app.string.nav_item_more'))
              .bindMenu(this.externalMenu)
          }
        }.width('100%').height(56)
        if (this.vm.loading) {
          Progress({ value: 0, total: 100, type: ProgressType.Linear })
            .width('100%').height(4).color(wikiTheme.progressive)
            .style({ })
        }
        Web({ src: this.vm.targetUrl, controller: this.webController })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .width('100%').layoutWeight(1)
          .onPageBegin(() => this.vm.pageStarted())
          .onPageEnd((event) => this.pageFinished(event.url))
          .onLoadIntercept((event) => {
            const request = event.data
            const url = request.getRequestUrl()
            if (this.vm.isWebForm && request.getRequestMethod() === 'POST') {
              this.vm.wasFormSubmitted = true
            }
            if (this.vm.isWebForm && url && !url.startsWith(this.vm.targetUrl)) {
              if (!/\/Main_Page\/?(?:[?#].*)?$/.test(url)) {
                this.openExternal(url)
              }
              this.pathStack.pop()
              return true
            }
            return false
          })
          .onConfirm((event) => {
            this.getUIContext().showAlertDialog({
              message: event.message,
              primaryButton: { value: $r('app.string.customize_lang_selection_dialog_cancel_button_text'),
                action: () => event.result.handleCancel() },
              secondaryButton: { value: $r('app.string.customize_lang_selection_dialog_ok_button_text'),
                action: () => event.result.handleConfirm() },
              cancel: () => event.result.handleCancel()
            })
            return true
          })
        if (this.vm.showBackButton) {
          Row() {
            Button($r('app.string.donation_campaign_go_back_button'))
              .width('100%').onClick(() => this.goBack())
          }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load((ctx.pathInfo.param as SingleWebViewParams) ?? {})
    })
    .onBackPressed(() => {
      this.backPressed()
      return true
    })
  }
}
