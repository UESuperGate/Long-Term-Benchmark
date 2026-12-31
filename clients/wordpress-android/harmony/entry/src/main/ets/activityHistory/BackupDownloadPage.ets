import { BackupDownloadPageViewModel, BackupDownloadParams } from './viewmodel/BackupDownloadPageViewModel'
import { JetpackBackupRestoreContent } from './components/BackupDownloadPage/JetpackBackupRestoreContent'
import { common } from '@kit.AbilityKit'

@Builder
export function BackupDownloadPageBuilder() { BackupDownloadPage() }

@ComponentV2
export struct BackupDownloadPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: BackupDownloadPageViewModel = new BackupDownloadPageViewModel()

  private finish(): void {
    let action: number = 0
    if (this.vm.downloadId > 0 && this.vm.step === 'progress') action = 2
    if (this.vm.downloadId > 0 && this.vm.step === 'complete') action = 1
    this.pathStack.pop({ key_backup_download_rewind_id: this.vm.rewindId,
      key_backup_download_download_id: this.vm.downloadId, key_backup_download_action_state_id: action })
  }

  private download(): void {
    if (this.vm.url.length === 0) return
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.openLink(this.vm.url).catch(() => {})
  }

  private share(): void {
    if (this.vm.url.length === 0) return
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.sendData', type: 'text/plain', parameters: { 'ability.params.stream': this.vm.url } }).catch(() => {})
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24).accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back')).onClick(() => this.finish())
          if (this.vm.step === 'progress') { Text($r('app.string.backup_download_progress_page_title')).fontSize(20).margin({ left: 16 }) }
          else if (this.vm.step === 'complete') { Text($r('app.string.backup_download_complete_page_title')).fontSize(20).margin({ left: 16 }) }
          else { Text($r('app.string.backup_download_details_page_title')).fontSize(20).margin({ left: 16 }) }
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        JetpackBackupRestoreContent({ vm: this.vm, onDownload: () => this.download(), onShare: () => this.share(), onDone: () => this.finish() })
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as BackupDownloadParams | undefined
      if (params) this.vm.init(params)
    }).onBackPressed(() => { this.finish(); return true })
  }
}
