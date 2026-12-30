import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { onThisDayGameChrome, OnThisDayGamePageViewModel } from '../../viewmodel/OnThisDayGamePageViewModel'

@ComponentV2
export struct OnThisDayGameToolbar {
  @Param showDate: boolean = false
  @Param dateText: string = ''
  @Param gameEnded: boolean = false
  @Event onClose: () => void = () => {}
  @Event onNotificationChanged: (enabled: boolean) => void = () => {}
  @Local private game: OnThisDayGamePageViewModel = onThisDayGameChrome
  private notificationDialogId: number = -1
  private undoDialogId: number = -1
  private undoState: string = ''

  private stringValue(value: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(value.id)
  }

  private openExternal(resource: Resource): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.viewData', uri: this.stringValue(resource) }).catch(() => {})
  }

  private reportFeature(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const manager = context.resourceManager
    const subject = manager.getStringSync($r('app.string.on_this_day_game_report_email_subject').id)
    const body = manager.getStringSync($r('app.string.on_this_day_game_report_email_body').id)
    const email = manager.getStringSync($r('app.string.support_email').id)
    context.startAbility({ action: 'ohos.want.action.viewData',
      uri: 'mailto:' + email + '?subject=' + encodeURIComponent(subject) + '&body=' + encodeURIComponent(body) }).catch(() => {})
  }

  private notificationIcon(): Resource {
    if (this.game.notificationState === 'ENABLED') {
      return $r('app.media.outline_notifications_active_24')
    }
    if (this.game.notificationState === 'DISABLED') {
      return $r('app.media.outline_notifications_off_24')
    }
    return $r('app.media.outline_notification_add_24')
  }

  private closeNotificationDialog(): void {
    if (this.notificationDialogId >= 0) {
      this.getUIContext().getPromptAction().closeCustomDialog(this.notificationDialogId)
      this.notificationDialogId = -1
    }
  }

  private closeUndoDialog(): void {
    if (this.undoDialogId >= 0) {
      this.getUIContext().getPromptAction().closeCustomDialog(this.undoDialogId)
      this.undoDialogId = -1
    }
  }

  private showUndo(previousState: string, enabled: boolean): void {
    this.undoState = previousState
    this.getUIContext().getPromptAction().openCustomDialog({
      builder: () => { this.undoContent(enabled) },
      width: '90%', backgroundColor: wikiTheme.paper, cornerRadius: 4,
      backgroundBlurStyle: BlurStyle.NONE, alignment: DialogAlignment.Bottom
    }).then((id: number) => {
      this.undoDialogId = id
      setTimeout(() => this.closeUndoDialog(), 5000)
    }).catch(() => {})
  }

  private changeNotification(enabled: boolean, undo: boolean): void {
    const previous = this.game.notificationState
    this.game.setNotificationEnabled(enabled)
    this.onNotificationChanged(enabled)
    this.closeNotificationDialog()
    if (undo) {
      this.showUndo(previous, enabled)
    }
  }

  private openNotificationDialog(): void {
    this.getUIContext().getPromptAction().openCustomDialog({
      builder: () => { this.notificationContent() },
      width: '85%', backgroundColor: wikiTheme.paper, cornerRadius: 4,
      backgroundBlurStyle: BlurStyle.NONE
    }).then((id: number) => { this.notificationDialogId = id }).catch(() => {})
  }

  @Builder
  private undoContent(enabled: boolean) {
    Row() {
      Text(enabled ? $r('app.string.on_this_day_game_notification_turned_on_snackbar_message') :
        $r('app.string.on_this_day_game_notification_turned_off_snackbar_message'))
        .fontColor(wikiTheme.primary).layoutWeight(1)
      Text($r('app.string.reading_list_item_delete_undo')).fontColor(wikiTheme.progressive)
        .onClick(() => {
          const restored = this.undoState === 'ENABLED'
          this.game.restoreNotificationState(this.undoState)
          this.onNotificationChanged(restored)
          this.closeUndoDialog()
        })
    }.padding(16).width('100%')
  }

  @Builder
  private notificationContent() {
    Column() {
      Image(this.game.notificationState === 'ENABLED' ?
        $r('app.media.outline_notifications_off_24') : $r('app.media.outline_notifications_active_24'))
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive)).width(24).height(24)
      Text(this.game.notificationState === 'ENABLED' ?
        $r('app.string.on_this_day_game_turn_off_notification_dialog_title') :
        $r('app.string.on_this_day_game_turn_on_notification_dialog_title'))
        .fontSize(20).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary).margin({ top: 16 })
      Text(this.game.notificationState === 'ENABLED' ?
        $r('app.string.on_this_day_game_turn_off_notification_dialog_subtitle') :
        $r('app.string.on_this_day_game_turn_on_notification_dialog_subtitle'))
        .fontSize(16).fontColor(wikiTheme.secondary).margin({ top: 16, bottom: 24 })
      Row() {
        Text(this.game.notificationState === 'ENABLED' ?
          $r('app.string.on_this_day_game_turn_off_notification_dialog_negative_btn_label') :
          $r('app.string.on_this_day_game_turn_on_notification_dialog_negative_btn_label'))
          .fontColor(wikiTheme.progressive).onClick(() => {
            if (this.game.notificationState !== 'ENABLED') {
              this.game.setNotificationEnabled(false)
            }
            this.closeNotificationDialog()
          })
        Blank()
        Text(this.game.notificationState === 'ENABLED' ?
          $r('app.string.on_this_day_game_turn_off_notification_dialog_positive_btn_label') :
          $r('app.string.on_this_day_game_turn_on_notification_dialog_positive_btn_label'))
          .fontColor(wikiTheme.progressive).onClick(() => this.changeNotification(true, this.game.notificationState !== 'ENABLED'))
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start).padding(24)
  }

  @Builder
  private moreMenu() {
    Menu() {
      MenuItem() {
        Row() {
          Image(this.game.soundOn ? $r('app.media.volume_off_24dp') : $r('app.media.volume_up_24dp'))
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary)).width(24).height(24)
          Text(this.game.soundOn ? $r('app.string.on_this_day_game_sound_off') :
            $r('app.string.on_this_day_game_sound_on')).fontColor(wikiTheme.primary)
        }
      }.onClick(() => this.game.toggleSound())
      MenuItem() {
        Row() {
          Image($r('app.media.baseline_info_24')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.secondary)).width(24).height(24)
          Text($r('app.string.on_this_day_game_menu_info')).fontColor(wikiTheme.primary)
        }
      }.onClick(() => this.openExternal($r('app.string.on_this_day_game_wiki_url')))
      MenuItem() {
        Row() {
          Image($r('app.media.ic_report_flag')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.secondary)).width(24).height(24)
          Text($r('app.string.on_this_day_game_menu_feedback')).fontColor(wikiTheme.primary)
        }
      }.onClick(() => this.reportFeature())
    }
  }

  build() {
    Row() {
      Image($r('app.media.ic_close_black_24dp')).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.paper)).width(48).height(48).padding(12)
        .accessibilityDescription($r('app.string.table_close')).onClick(() => this.onClose())
      Blank()
      if (this.showDate) {
        Text(this.dateText).fontColor(wikiTheme.primary).fontSize(14)
          .padding({ left: 8, right: 8, top: 2, bottom: 3 })
          .backgroundColor(wikiTheme.background).border({ width: 1, color: wikiTheme.border, radius: 12 })
      }
      Blank()
      if (this.gameEnded) {
        Image(this.notificationIcon()).supportSvg2(true).colorFilter(tintFilter(wikiTheme.paper))
          .width(48).height(48).padding(12)
          .accessibilityDescription($r('app.string.on_this_day_game_menu_notifications'))
          .onClick(() => this.openNotificationDialog())
      }
      Image($r('app.media.ic_more_vert_white_24dp')).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.paper)).width(48).height(48).padding(12)
        .accessibilityDescription($r('app.string.nav_item_more')).bindMenu(this.moreMenu())
    }.width('100%').height(56).backgroundColor(wikiTheme.progressive)
  }
}
