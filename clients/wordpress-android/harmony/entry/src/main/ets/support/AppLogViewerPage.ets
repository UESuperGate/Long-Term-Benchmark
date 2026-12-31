import { bundleManager, common, Want } from '@kit.AbilityKit'
import pasteboard from '@ohos.pasteboard'
import { AppLogViewerPageViewModel } from './viewmodel/AppLogViewerPageViewModel'
import { isLogHeaderLine, logHtmlToDisplay } from './util/LogHtmlText'

@Builder
export function AppLogViewerPageBuilder() { AppLogViewerPage() }

@ComponentV2
export struct AppLogViewerPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: AppLogViewerPageViewModel = new AppLogViewerPageViewModel()

  private async copyLog(): Promise<void> {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.vm.plainText())
    pasteboard.getSystemPasteboard().setData(data).then(() => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.logs_copied_to_clipboard') })
    }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_copy_to_clipboard') })
    })
  }

  private async shareLog(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    let appName = 'WordPress';
    try {
      const bundleInfo =
        await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      appName = await context.resourceManager.getStringValue(bundleInfo.appInfo.labelId);
    } catch (_e) {
    }
    const title = await context.resourceManager.getStringValue($r('app.string.reader_title_applog'));
    const want: Want = {
      action: 'ohos.want.action.sendData', type: 'text/plain',
      parameters: {
        'ohos.extra.param.key.content': this.vm.plainText(),
        'ability.params.subject': `${appName} ${title}`
      }
    }
    context.startAbility(want).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.reader_toast_err_share_intent') })
    })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .onClick(() => this.pathStack.pop()).accessibilityText($r('app.string.back'))
            .accessibilityDescription($r('app.string.back'))
          Text($r('app.string.reader_title_applog')).fontSize(20).layoutWeight(1).margin({ left: 16 })
          Image($r('app.media.ic_share_white_24dp')).width(24).height(24)
            .onClick(() => { this.shareLog() }).accessibilityText($r('app.string.reader_btn_share'))
            .accessibilityDescription($r('app.string.reader_btn_share'))
          Image($r('app.media.ic_copy_white_24dp')).width(24).height(24).margin({ left: 16 })
            .onClick(() => { this.copyLog() }).accessibilityText($r('app.string.copy_text'))
            .accessibilityDescription($r('app.string.copy_text'))
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        List() {
          ForEach(this.vm.entries, (entry: string, index: number) => {
            ListItem() {
              Row() {
                if (this.vm.lineNumber(index).length > 0) {
                  Text(this.vm.lineNumber(index)).fontSize(14).opacity(0.6)
                }
                Text(logHtmlToDisplay(entry)).fontSize(14).layoutWeight(1).margin({ left: 4 })
                  .fontWeight(isLogHeaderLine(entry) ? FontWeight.Bold : FontWeight.Normal)
              }.width('100%').alignItems(VerticalAlign.Top).padding({ left: 8, right: 8, top: 2 })
            }
          }, (entry: string, index: number) => `${index}:${entry}`)
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const host = this.getUIContext().getHostContext() as common.Context
      this.vm.load(host)
    })
  }
}