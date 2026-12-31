import { common } from '@kit.AbilityKit'
import { JetpackRestoreContent } from './components/BackupDownloadPage/JetpackBackupRestoreContent'
import { RestorePageParams, RestorePageViewModel } from './viewmodel/RestorePageViewModel'

@Builder
export function RestorePageBuilder() { RestorePage() }

@ComponentV2
export struct RestorePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: RestorePageViewModel = new RestorePageViewModel()

  private finish(fromDone: boolean = false): void {
    // Android's Done action returns canceled; system back from complete returns success.
    const completed = !fromDone && this.vm.step === 'complete'
    const inProgress = !fromDone && this.vm.step === 'progress' && this.vm.restoreId > 0
    this.pathStack.pop({ resultOk: completed || inProgress,
      key_restore_rewind_id: inProgress ? this.vm.rewindId : '',
      key_restore_restore_id: inProgress ? this.vm.restoreId : 0 })
  }

  private openExternal(url: string): void {
    if (url.length === 0) return
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.openLink(url).catch(() => {})
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
            .onClick(() => this.finish())
          if (this.vm.step === 'warning') {
            Text($r('app.string.restore_warning_page_title')).fontSize(20).margin({ left: 16 })
          } else if (this.vm.step === 'progress') {
            Text($r('app.string.restore_progress_page_title')).fontSize(20).margin({ left: 16 })
          } else if (this.vm.step === 'complete') {
            Text($r('app.string.restore_complete_page_title')).fontSize(20).margin({ left: 16 })
          } else if (this.vm.step === 'error' || this.vm.step === 'remoteError') {
            Text($r('app.string.restore_complete_failed_title')).fontSize(20).margin({ left: 16 })
          } else {
            Text($r('app.string.restore_details_page_title')).fontSize(20).margin({ left: 16 })
          }
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        JetpackRestoreContent({
          step: this.vm.step, selected: this.vm.selected, awaitingCredentials: this.vm.awaitingCredentials,
          siteSettingsUrl: this.vm.siteSettingsUrl, publishedDate: this.vm.publishedDate,
          publishedTime: this.vm.publishedTime, progress: this.vm.progress, indeterminate: this.vm.indeterminate,
          onToggle: (index: number, value: boolean) => this.vm.toggle(index, value),
          onStart: () => this.vm.start(), onConfirm: () => this.vm.confirm(),
          onCancel: () => { this.vm.step = 'details' }, onDone: () => this.finish(true),
          onCredentials: () => this.openExternal(this.vm.siteSettingsUrl),
          onVisitSite: () => this.openExternal(this.vm.siteUrl)
        })
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as RestorePageParams | undefined
      if (params) this.vm.init(params)
    }).onBackPressed(() => { this.finish(); return true })
  }
}
