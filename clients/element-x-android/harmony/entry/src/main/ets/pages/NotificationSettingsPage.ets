import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { ElementAnnouncement } from '../components/Announcement/Announcement'
import { ElementButton } from '../components/Button/Button'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { elementTheme } from '../components/ElementTheme'
import { NotificationSettingsPageViewModel } from './viewmodel/NotificationSettingsPageViewModel'
import { NotificationSettingsData, PushDistributorOption } from './model/NotificationSettingsPage/NotificationSettingsData'

@Builder
export function NotificationSettingsPageBuilder() { NotificationSettingsPage() }

@ComponentV2
export struct NotificationSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: NotificationSettingsPageViewModel = new NotificationSettingsPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private formatted(id: Resource, argument: string): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id, argument) ?? ''
  }
  private modeName(mode: string): ResourceStr {
    if (mode === 'ALL_MESSAGES') return $r('app.string.screen_notification_settings_edit_mode_all_messages')
    if (mode === 'MENTIONS_AND_KEYWORDS_ONLY') return $r('app.string.screen_notification_settings_edit_mode_mentions_and_keywords')
    if (mode === 'MUTE') return $r('app.string.common_mute')
    return ''
  }
  private soundName(sound: string): ResourceStr {
    if (sound === 'ElementDefault') return $r('app.string.screen_notification_settings_sound_element_default')
    if (sound === 'ElementFade') return $r('app.string.screen_notification_settings_sound_element_fade')
    if (sound === 'SystemDefault') return $r('app.string.screen_notification_settings_sound_system_default')
    if (sound === 'Silent') return $r('app.string.screen_notification_settings_sound_silent')
    return sound || $r('app.string.screen_notification_settings_sound_custom_fallback')
  }
  private chooseMode(mode: string): void {
    this.vm.chooseMode(this.vm.dialog, mode)
  }
  private chosenMode(): string {
    return this.vm.dialog === 'groupMode' ? this.vm.groupMode : this.vm.directMode
  }
  private distributorTitle(item: PushDistributorOption): string {
    return this.vm.availablePushDistributors.filter((candidate: PushDistributorOption) =>
      candidate.name === item.name).length > 1 ? item.fullName : item.name
  }

  @Builder
  private heading(label: Resource) {
    Text(label).fontSize(14).fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.compound_text_secondary'))
      .padding({ left: 16, right: 16, top: 24, bottom: 8 })
  }

  @Builder
  private content() {
    Column() {
      if (this.vm.matrixStatus === 'invalid') {
        ElementAnnouncement({ title: this.str($r('app.string.screen_notification_settings_configuration_mismatch')),
          description: this.str($r('app.string.screen_notification_settings_configuration_mismatch_description')),
          action: $r('app.string.action_continue'), onAction: () => this.vm.fixConfiguration() })
          .margin({ left: 16, right: 16, top: 8, bottom: 8 })
      } else if (this.vm.matrixStatus === 'valid') {
        if (this.vm.appNotificationsEnabled && !this.vm.systemNotificationsEnabled) {
          NotificationSettingRow({ label: $r('app.string.screen_notification_settings_system_notifications_turned_off'),
            subtitle: this.formatted($r('app.string.screen_notification_settings_system_notifications_action_required'),
              this.str($r('app.string.screen_notification_settings_system_notifications_action_required_content_link'))),
            uiOnClick: () => this.vm.openDialog('systemInfo') })
        }
        NotificationSwitchRow({ label: $r('app.string.screen_notification_settings_enable_notifications'),
          checked: this.vm.appNotificationsEnabled, onChange: (value: boolean) => this.vm.toggleNotifications(value) })
        if (this.vm.appNotificationsEnabled) {
          if (!this.vm.fullScreenIntentGranted) {
            NotificationSettingRow({ label: $r('app.string.full_screen_intent_banner_title'),
              subtitle: $r('app.string.full_screen_intent_banner_message'),
              uiOnClick: () => this.vm.openDialog('permissionInfo') })
          }
          this.heading($r('app.string.screen_notification_settings_notification_section_title'))
          NotificationSettingRow({ label: $r('app.string.screen_notification_settings_group_chats'),
            subtitle: this.modeName(this.vm.groupMode), uiOnClick: () => this.vm.openDialog('groupMode') })
          NotificationSettingRow({ label: $r('app.string.screen_notification_settings_direct_chats'),
            subtitle: this.modeName(this.vm.directMode), uiOnClick: () => this.vm.openDialog('directMode') })
          this.heading($r('app.string.screen_notification_settings_mode_mentions'))
          NotificationSwitchRow({ label: $r('app.string.screen_notification_settings_room_mention_label'),
            checked: this.vm.atRoomNotificationsEnabled, onChange: (value: boolean) => this.vm.toggleAtRoom(value) })
          this.heading($r('app.string.screen_notification_settings_sound_section_title'))
          NotificationSettingRow({ label: $r('app.string.screen_notification_settings_message_sound_label'),
            subtitle: this.soundName(this.vm.messageSound), uiOnClick: () => this.vm.openDialog('messageSound') })
          if (this.vm.messageSoundCopyError) NotificationSoundCopyErrorRow({ onDismiss: () => this.vm.dismissMessageSoundError() })
          NotificationSettingRow({ label: $r('app.string.screen_notification_settings_call_ringtone_label'),
            subtitle: this.soundName(this.vm.callRingtone), uiOnClick: () => this.vm.openDialog('callRingtone') })
          if (this.vm.callRingtoneCopyError) NotificationSoundCopyErrorRow({ onDismiss: () => this.vm.dismissCallRingtoneError() })
          this.heading($r('app.string.screen_notification_settings_additional_settings_section_title'))
          NotificationSwitchRow({ label: $r('app.string.screen_notification_settings_invite_for_me_label'),
            checked: this.vm.inviteForMeNotificationsEnabled, onChange: (value: boolean) => this.vm.toggleInvites(value) })
          this.heading($r('app.string.troubleshoot_notifications_entry_point_section'))
          NotificationSettingRow({ label: $r('app.string.troubleshoot_notifications_entry_point_title'), subtitle: '',
            uiOnClick: () => this.pathStack.pushPathByName('NotificationTroubleshootPage', null) })
          if (this.vm.showAdvancedSettings()) {
            this.heading($r('app.string.common_advanced_settings'))
            NotificationSettingRow({ label: $r('app.string.screen_advanced_settings_push_provider_android'),
              subtitle: this.vm.currentPushStatus === 'failure' ? $r('app.string.common_error') :
                this.vm.currentPushDistributor, uiOnClick: () => {
                if (this.vm.currentPushStatus === 'success') this.vm.openDialog('provider')
              } })
          }
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private settingsDialog() {
    if (this.vm.dialog) {
      Stack() {
        Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
          .onClick(() => this.vm.dismissDialog())
        Column() {
          if (this.vm.dialog === 'messageSound') {
            Text($r('app.string.screen_notification_settings_message_sound_dialog_title'))
              .fontSize(20).fontWeight(FontWeight.Bold).padding(20)
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_sound_element_default'),
              selected: this.vm.messageSound === 'ElementDefault', onPick: () => this.vm.selectMessageSound('ElementDefault') })
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_sound_element_fade'),
              selected: this.vm.messageSound === 'ElementFade', onPick: () => this.vm.selectMessageSound('ElementFade') })
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_sound_system_default'),
              selected: this.vm.messageSound === 'SystemDefault', onPick: () => this.vm.selectMessageSound('SystemDefault') })
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_message_sound_dialog_choose_other'),
              selected: false, onPick: () => this.vm.selectMessageSound('Other') })
          } else if (this.vm.dialog === 'callRingtone') {
            Text($r('app.string.screen_notification_settings_call_ringtone_label'))
              .fontSize(20).fontWeight(FontWeight.Bold).padding(20)
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_sound_system_default'),
              selected: this.vm.callRingtone === 'SystemDefault', onPick: () => this.vm.selectCallRingtone('SystemDefault') })
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_message_sound_dialog_choose_other'),
              selected: false, onPick: () => this.vm.selectCallRingtone('Other') })
          } else if (this.vm.dialog === 'provider') {
            Text($r('app.string.screen_advanced_settings_choose_distributor_dialog_title_android'))
              .fontSize(20).fontWeight(FontWeight.Bold).padding(20)
            ForEach(this.vm.availablePushDistributors, (item: PushDistributorOption, index: number) => {
              NotificationDialogOption({ label: this.distributorTitle(item),
                selected: item.name === this.vm.currentPushDistributor,
                onPick: () => this.vm.selectDistributor(index) })
            }, (item: PushDistributorOption, index: number) => [item.name, item.fullName,
              String(item.name === this.vm.currentPushDistributor), String(index)].join(':'))
          } else if (this.vm.dialog === 'groupMode' || this.vm.dialog === 'directMode') {
            Text(this.vm.dialog === 'groupMode' ? $r('app.string.screen_notification_settings_group_chats') :
              $r('app.string.screen_notification_settings_direct_chats'))
              .fontSize(20).fontWeight(FontWeight.Bold).padding(20)
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_edit_mode_all_messages'),
              selected: this.chosenMode() === 'ALL_MESSAGES', onPick: () => this.chooseMode('ALL_MESSAGES') })
            NotificationDialogOption({ label: $r('app.string.screen_notification_settings_edit_mode_mentions_and_keywords'),
              selected: this.chosenMode() === 'MENTIONS_AND_KEYWORDS_ONLY',
              onPick: () => this.chooseMode('MENTIONS_AND_KEYWORDS_ONLY') })
            NotificationDialogOption({ label: $r('app.string.common_mute'), selected: this.chosenMode() === 'MUTE',
              onPick: () => this.chooseMode('MUTE') })
          } else {
            Text(this.vm.dialog === 'systemInfo' ?
              $r('app.string.screen_notification_settings_system_notifications_turned_off') :
              $r('app.string.full_screen_intent_banner_title')).fontSize(20).padding(20)
          }
        }.width('88%').padding({ top: 8, bottom: 8 }).borderRadius(12)
          .backgroundColor($r('app.color.compound_bg_canvas_default'))
      }.width('100%').height('100%')
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementPreferencePage({ title: this.str($r('app.string.screen_notification_settings_title')),
          onBackClick: () => this.pathStack.pop(), content: () => { this.content() } })
        this.settingsDialog()
        if (this.vm.fixFailed || this.vm.changeAction === 'error') {
          ElementErrorDialog({ content: this.str(this.vm.fixFailed ?
            $r('app.string.screen_notification_settings_failed_fixing_configuration') :
            $r('app.string.screen_notification_settings_edit_failed_updating_default_mode')),
            onDismiss: () => this.vm.clearChangeError() })
        }
        if (this.vm.changeAction === 'loading') {
          ElementProgressDialog()
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const data = ctx.pathInfo.param as NotificationSettingsData
        if (data) this.vm.load(data)
        this.vm.refreshSystemNotifications()
        this.vm.refresh()
      })
  }
}

@ComponentV2
struct NotificationSettingRow {
  @Param label: ResourceStr = ''
  @Param subtitle: ResourceStr = ''
  @Event uiOnClick: () => void = () => {}
  build() {
    Column({ space: 4 }) {
      Text(this.label).fontSize(16).fontColor($r('app.color.compound_text_primary'))
      if (this.subtitle) Text(this.subtitle).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
    }.width('100%').alignItems(HorizontalAlign.Start)
      .constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .onClick(() => this.uiOnClick())
  }
}

@ComponentV2
struct NotificationSwitchRow {
  @Param label: ResourceStr = ''
  @Param checked: boolean = false
  @Event onChange: (checked: boolean) => void = () => {}
  build() {
    Row() {
      Text(this.label).fontSize(16).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.checked }).onChange((value: boolean) => {
        if (value === this.checked) return
        this.onChange(value)
      })
    }.width('100%').constraintSize({ minHeight: 56 })
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }
}

@ComponentV2
struct NotificationSoundCopyErrorRow {
  @Event onDismiss: () => void = () => {}
  build() {
    Row() {
      Text($r('app.string.screen_notification_settings_sound_set_sound_error_title'))
        .fontSize(14).fontColor($r('app.color.compound_text_secondary')).layoutWeight(1)
      Image($r('app.media.ic_compound_close')).width(24).height(24).supportSvg2(true)
        .accessibilityText($r('app.string.screen_notification_settings_sound_set_sound_error_dismiss_a11y'))
        .accessibilityDescription($r('app.string.screen_notification_settings_sound_set_sound_error_dismiss_a11y'))
        .onClick(() => this.onDismiss())
    }.width('100%').padding(16).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
  }
}

@ComponentV2
struct NotificationDialogOption {
  @Param label: ResourceStr = ''
  @Param selected: boolean = false
  @Event onPick: () => void = () => {}
  build() {
    Row() {
      Text(this.label).fontSize(16).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
      Radio({ value: this.selected ? 'selected' : 'unselected', group: 'notification-option' })
        .checked(this.selected).hitTestBehavior(HitTestMode.None)
    }.width('100%').constraintSize({ minHeight: 48 })
      .padding({ left: 20, right: 20, top: 8, bottom: 8 }).onClick(() => this.onPick())
  }
}
