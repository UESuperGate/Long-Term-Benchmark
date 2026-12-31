import { BackupDownloadPageViewModel } from '../../viewmodel/BackupDownloadPageViewModel'

/** Shared presentation for the backup/restore wizard. Host owns the operations and state. */
@ComponentV2
export struct JetpackBackupRestoreContent {
  @Param vm: BackupDownloadPageViewModel = new BackupDownloadPageViewModel()
  @Param onDownload: () => void = () => {}
  @Param onShare: () => void = () => {}
  @Param onDone: () => void = () => {}

  @Builder checkbox(index: number, label: Resource, hint?: Resource) {
    Row() {
      Checkbox({ name: 'backup-' + index }).select(this.vm.selected[index])
        .onChange((value: boolean) => this.vm.toggle(index, value))
      Column() {
        Text(label).fontSize(16)
        if (hint !== undefined) { Text(hint).fontSize(14) }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Center)
  }

  build() {
    Scroll() {
      Column() {
        if (this.vm.step === 'details') {
          Image($r('app.media.ic_get_app_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.backup_download_details_header')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.backup_download_details_description_with_two_parameters', this.vm.publishedDate, this.vm.publishedTime)).fontSize(16).margin({ top: 16 })
          Button($r('app.string.backup_download_details_action_button')).width('100%').margin({ top: 24 })
            .enabled(this.vm.anySelected()).onClick(() => this.vm.createDownload())
          if (this.vm.notice) { Text($r('app.string.backup_download_generic_failure')).margin({ top: 12 }) }
          Text($r('app.string.backup_download_details_choose_items_header')).fontSize(16).fontWeight(FontWeight.Medium).margin({ top: 24, bottom: 8 })
          this.checkbox(0, $r('app.string.backup_item_themes'))
          this.checkbox(1, $r('app.string.backup_item_plugins'))
          this.checkbox(2, $r('app.string.backup_item_media_uploads'))
          this.checkbox(3, $r('app.string.backup_item_sqls'), $r('app.string.backup_item_sqls_hint'))
          this.checkbox(4, $r('app.string.backup_item_roots'), $r('app.string.backup_item_roots_hint'))
          this.checkbox(5, $r('app.string.backup_item_contents'), $r('app.string.backup_item_content_hint'))
        } else if (this.vm.step === 'progress') {
          Image($r('app.media.ic_get_app_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.backup_download_progress_header')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.backup_download_progress_description_with_two_parameters', this.vm.publishedDate, this.vm.publishedTime)).margin({ top: 16 })
          Progress({ value: this.vm.progress, total: 100, type: ProgressType.Linear }).width('100%').margin({ top: 24 })
          Text(this.vm.progress + '%').margin({ top: 8 })
          Text($r('app.string.backup_download_progress_footnote')).margin({ top: 24 })
        } else if (this.vm.step === 'complete') {
          Image($r('app.media.ic_cloud_done_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.backup_download_complete_header')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.backup_download_complete_description_with_two_parameters', this.vm.publishedDate, this.vm.publishedTime)).margin({ top: 16 })
          Button($r('app.string.backup_download_complete_download_action_button')).width('100%').margin({ top: 24 }).onClick(() => this.onDownload())
          Button($r('app.string.backup_download_complete_download_share_action_button')).width('100%').margin({ top: 12 }).onClick(() => this.onShare())
          Text($r('app.string.backup_download_complete_info')).margin({ top: 24 })
        } else if (this.vm.step === 'remoteError') {
          Text($r('app.string.backup_download_status_failure_heading')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.backup_download_status_failure_bullet1')).margin({ top: 16 })
          Text($r('app.string.backup_download_status_failure_bullet2')).margin({ top: 16 })
          Text($r('app.string.backup_download_status_failure_bullet3')).margin({ top: 16 })
          Button($r('app.string.restore_complete_failed_action_button')).width('100%').margin({ top: 24 }).onClick(() => this.onDone())
        } else {
          Image($r('app.media.ic_cloud_off_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.backup_download_complete_failed_description')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.request_failed_message')).margin({ top: 16 })
          Button($r('app.string.backup_download_complete_failed_action_button')).width('100%').margin({ top: 24 }).onClick(() => this.onDone())
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 24, right: 24, top: 24, bottom: 24 })
    }.align(Alignment.TopStart).width('100%').layoutWeight(1)
  }
}

/** Restore uses the same Android adapter, with its own state and actions supplied by the host. */
@ComponentV2
export struct JetpackRestoreContent {
  @Param step: string = 'details'
  @Param selected: boolean[] = [true, true, true, true, true, true]
  @Param awaitingCredentials: boolean = false
  @Param siteSettingsUrl: string = ''
  @Param publishedDate: string = ''
  @Param publishedTime: string = ''
  @Param progress: number = 0
  @Param indeterminate: boolean = false
  @Param onToggle: (index: number, value: boolean) => void = () => {}
  @Param onStart: () => void = () => {}
  @Param onConfirm: () => void = () => {}
  @Param onCancel: () => void = () => {}
  @Param onCredentials: () => void = () => {}
  @Param onDone: () => void = () => {}
  @Param onVisitSite: () => void = () => {}

  private anySelected(): boolean { return this.selected.some((value: boolean) => value) }

  @Builder checkbox(index: number, label: Resource, hint?: Resource) {
    Row() {
      Checkbox({ name: 'restore-' + index }).select(this.selected[index]).enabled(!this.awaitingCredentials)
        .onChange((value: boolean) => this.onToggle(index, value))
      Column() {
        Text(label).fontSize(16)
        if (hint !== undefined) { Text(hint).fontSize(14) }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Center)
  }

  build() {
    Scroll() {
      Column() {
        if (this.step === 'details') {
          Image($r('app.media.ic_history_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.restore_details_header')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.restore_details_description_with_two_parameters', this.publishedDate, this.publishedTime)).fontSize(16).margin({ top: 16 })
          Button($r('app.string.restore_details_action_button')).width('100%').margin({ top: 24 })
            .enabled(!this.awaitingCredentials && this.anySelected()).onClick(() => this.onStart())
          if (this.awaitingCredentials) {
            Text($r('app.string.restore_details_enter_server_creds_msg', this.siteSettingsUrl)).fontSize(14)
              .margin({ top: 16 }).onClick(() => this.onCredentials())
          }
          Text($r('app.string.restore_details_choose_items_header')).fontSize(16).fontWeight(FontWeight.Medium).margin({ top: 24, bottom: 8 })
          this.checkbox(0, $r('app.string.backup_item_themes'))
          this.checkbox(1, $r('app.string.backup_item_plugins'))
          this.checkbox(2, $r('app.string.backup_item_media_uploads'))
          this.checkbox(3, $r('app.string.backup_item_sqls'), $r('app.string.backup_item_sqls_hint'))
          this.checkbox(4, $r('app.string.backup_item_roots'), $r('app.string.backup_item_roots_hint'))
          this.checkbox(5, $r('app.string.backup_item_contents'), $r('app.string.backup_item_content_hint'))
        } else if (this.step === 'warning') {
          Image($r('app.media.ic_notice_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.restore_warning_header')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.restore_warning_description_with_two_parameters', this.publishedDate, this.publishedTime)).margin({ top: 16 })
          Button($r('app.string.restore_warning_action_button')).width('100%').margin({ top: 24 }).onClick(() => this.onConfirm())
          Button($r('app.string.cancel')).width('100%').margin({ top: 12 }).onClick(() => this.onCancel())
        } else if (this.step === 'progress') {
          Image($r('app.media.ic_history_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.restore_progress_header')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.restore_progress_description_with_two_parameters', this.publishedDate, this.publishedTime)).margin({ top: 16 })
          if (this.indeterminate) { LoadingProgress().width(32).height(32).margin({ top: 24 }) }
          else {
            Progress({ value: this.progress, total: 100, type: ProgressType.Linear }).width('100%').margin({ top: 24 })
            Text(this.progress + '%').margin({ top: 8 })
          }
          Text($r('app.string.restore_progress_footnote')).margin({ top: 24 })
        } else if (this.step === 'complete') {
          Image($r('app.media.ic_history_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.restore_complete_header')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.restore_complete_description_with_two_parameters', this.publishedDate, this.publishedTime)).margin({ top: 16 })
          Button($r('app.string.restore_complete_done_action_button')).width('100%').margin({ top: 24 }).onClick(() => this.onDone())
          Button($r('app.string.restore_complete_visit_site_action_button')).width('100%').margin({ top: 12 }).onClick(() => this.onVisitSite())
        } else if (this.step === 'remoteError') {
          Text($r('app.string.restore_status_failure_heading')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.restore_status_failure_bullet1')).margin({ top: 16 })
          Text($r('app.string.restore_status_failure_bullet2')).margin({ top: 16 })
          Text($r('app.string.restore_status_failure_bullet3')).margin({ top: 16 })
          Button($r('app.string.restore_complete_failed_action_button')).width('100%').margin({ top: 24 }).onClick(() => this.onDone())
        } else {
          Image($r('app.media.ic_notice_white_24dp')).width(48).height(48).margin({ bottom: 16 })
          Text($r('app.string.restore_complete_failed_description')).fontSize(20).fontWeight(FontWeight.Medium)
          Text($r('app.string.request_failed_message')).margin({ top: 16 })
          Button($r('app.string.restore_complete_failed_action_button')).width('100%').margin({ top: 24 }).onClick(() => this.onDone())
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 24, right: 24, top: 24, bottom: 24 })
    }.align(Alignment.TopStart).width('100%').layoutWeight(1)
  }
}
