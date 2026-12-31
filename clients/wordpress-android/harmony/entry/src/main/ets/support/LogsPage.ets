import { common } from '@kit.AbilityKit'
import { LogShareHelper } from './logging/LogShareHelper'
import { LogsPageFile, LogsPageViewModel } from './viewmodel/LogsPageViewModel'
import { LogsDetailPageViewModel } from './viewmodel/LogsDetailPageViewModel'

@Builder
export function LogsPageBuilder() { LogsPage() }

@ComponentV2
export struct LogsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: LogsPageViewModel = new LogsPageViewModel()
  private hostContext?: common.Context

  aboutToDisappear(): void {
    if (this.hostContext !== undefined) {
      LogShareHelper.cleanupSharedLogsCache(this.hostContext);
    }
  }

  @Builder
  private logRow(file: LogsPageFile) {
    Column() {
      Row() {
        Column() {
          Text(file.title).fontSize(16).fontWeight(FontWeight.Medium).width('100%')
          if (file.subtitle.length > 0) {
            Text(file.subtitle).fontSize(14).width('100%').margin({ top: 4 })
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Image($r('app.media.ic_chevron_right_white_24dp')).width(24).height(24).margin({ left: 8 })
      }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
      .onClick(async () => {
        const host = this.hostContext ?? this.getUIContext().getHostContext() as common.Context
        const withContent = await this.vm.openFile(file)
        this.pathStack.pushPathByName('LogsDetailPage', LogsDetailPageViewModel.fromLogsPageFile(withContent))
      })
      Divider().opacity(0.5)
    }.width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .onClick(() => this.pathStack.pop()).accessibilityText($r('app.string.back'))
            .accessibilityDescription($r('app.string.back'))
          Text($r('app.string.support_screen_application_logs_title')).fontSize(22)
            .layoutWeight(1).margin({ left: 16 })
        }.width('100%').height(64).padding({ left: 16, right: 16 })
        if (this.vm.files.length === 0) {
          Column() {
            Text($r('app.string.logs_screen_empty_state')).fontSize(16).margin({ top: 32 })
          }.width('100%').layoutWeight(1).padding({ left: 16, right: 16 })
        } else {
          List() {
            ForEach(this.vm.files, (file: LogsPageFile) => {
              ListItem() { this.logRow(file) }
            }, (file: LogsPageFile) => `${file.fileName}:${file.title}:${file.subtitle}`)
          }.width('100%').layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.hostContext = this.getUIContext().getHostContext() as common.Context
      this.vm.loadFiles(this.hostContext).then(() => {
        if (this.vm.loadFailedToast) {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.logs_screen_general_error') })
        }
      })
    })
  }
}