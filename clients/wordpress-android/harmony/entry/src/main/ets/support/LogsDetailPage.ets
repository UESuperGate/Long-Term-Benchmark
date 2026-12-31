import { bundleManager, common } from '@kit.AbilityKit'
import { LogsDetailArguments, LogsDetailPageViewModel } from './viewmodel/LogsDetailPageViewModel'

@Builder
export function LogsDetailPageBuilder() { LogsDetailPage() }

@ComponentV2
export struct LogsDetailPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: LogsDetailPageViewModel = new LogsDetailPageViewModel()

  private async shareLog(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    let appName = 'WordPress'
    try {
      const bundleInfo =
        await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION)
      appName = await context.resourceManager.getStringValue(bundleInfo.appInfo.labelId)
    } catch (_e) {
    }
    const logsTitle = await context.resourceManager.getStringValue($r('app.string.support_screen_application_logs_title'))
    const subject = `${appName} ${logsTitle} - ${this.vm.fileName}`
    const result = await this.vm.share(context, subject)
    if (result === 'general') {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.logs_screen_general_error') })
    } else if (result === 'share') {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.reader_toast_err_share_intent') })
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
            .onClick(() => this.pathStack.pop())
          Text(this.vm.title).fontSize(22).layoutWeight(1).margin({ left: 16 })
        }.width('100%').height(64).padding({ left: 16, right: 16 })
        Stack({ alignContent: Alignment.BottomEnd }) {
          List() {
            ForEach(this.vm.lines, (line: string, index: number) => {
              ListItem() {
                Text(line).fontFamily('monospace').fontSize(12).lineHeight(16).width('100%')
              }
            }, (line: string, index: number) => `${this.vm.fileName}_${index}_${line}`)
          }.width('100%').height('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
          Button() {
            Image($r('app.media.ic_share_white_24dp')).width(24).height(24)
          }.width(56).height(56).margin({ right: 16, bottom: 16 })
          .accessibilityText($r('app.string.reader_btn_share'))
          .accessibilityDescription($r('app.string.reader_btn_share'))
          .onClick(() => { this.shareLog() })
        }.width('100%').layoutWeight(1).backgroundColor($r('app.color.m3_sys_color_dynamic_light_surface_variant'))
      }.width('100%').height('100%')
    }.hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const file = ctx.pathInfo.param as LogsDetailArguments
      if (!file || !file.fileName || !file.filePath) {
        this.pathStack.pop()
      } else {
        this.vm.load(file)
      }
    })
  }
}