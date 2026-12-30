import { RouteArgs } from './model/RouteArgs'
import { ElementEmojiPickerRenderer } from '../components/EmojiPickerRenderer/EmojiPickerRenderer'
import { common } from '@kit.AbilityKit'
import { pasteboard } from '@kit.BasicServicesKit'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { MatrixUser } from '../components/MatrixUserRow/MatrixUserRowModels'
import { SettingsPageViewModel } from './viewmodel/SettingsPageViewModel'
import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementAvatarPickerView } from '../components/AvatarPickerView/AvatarPickerView'
import { ElementMatrixUserRow } from '../components/MatrixUserRow/MatrixUserRow'
import { ElementHorizontalDivider } from '../components/HorizontalDivider/HorizontalDivider'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementRedIndicatorAtom } from '../components/RedIndicatorAtom/RedIndicatorAtom'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementAsyncIndicator } from '../components/AsyncIndicator/AsyncIndicator'
import { ElementSaveChangesDialog } from './components/SaveChangesDialog/SaveChangesDialog'
import { ElementAsyncActionErrorDialog } from './components/ErrorDialog8/ErrorDialog8'
import { ElementProgressDialog as ElementAsyncProgressDialog } from './components/ProgressDialog/ProgressDialog'
import { VideoQualitySelectorDialog, VideoQualityPreset } from './components/VideoQualitySelectorDialog/VideoQualitySelectorDialog'
import { AvatarActionBottomSheet, AvatarActionType } from './components/AvatarActionBottomSheet/AvatarActionBottomSheet'

@Builder
export function SettingsPageBuilder() {
  SettingsPage()
}

@ComponentV2
export struct SettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SettingsPageViewModel = new SettingsPageViewModel()
  @Local section: string = 'root'
  @Local expanded: boolean = false
  @Local picker: boolean = false
  @Local customInput: boolean = false
  @Local emojiSheet: boolean = false
  @Local confirmLogout: boolean = false
  @Local unblockId: string = ''
  @Local showVideo: boolean = false
  @Local showAvatar: boolean = false
  @Local showProgress: boolean = false
  @Local showError: boolean = false
  @Local showSave: boolean = false

  private str(key: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(key.id) ?? ''
  }

  private back(): void {
    if (this.showProgress) { return }
    if (this.showVideo || this.showAvatar || this.showSave || this.showError) {
      this.showVideo = false
      this.showAvatar = false
      this.showSave = false
      this.showError = false
      this.vm.action = ''
      return
    }
    if (this.vm.action.length > 0) {
      if (this.vm.action.endsWith('Failed')) { this.vm.action = '' }
      return
    }
    if (this.confirmLogout) { this.confirmLogout = false }
    else if (this.unblockId) { this.unblockId = '' }
    else if (this.customInput) { this.customInput = false }
    else if (this.section === 'edit' && this.vm.dirty()) {
      // OVERLAY: SaveChangesDialog
      this.showSave = true
    } else if (this.section === 'labs' && this.vm.labsChanged) {
      this.vm.run('labs', () => {
        this.vm.labsChanged = false
        this.section = 'root'
      }, true, { labs: this.vm.labs })
    } else if (this.section === 'blocked') { this.section = 'moderation' }
    else if (this.section !== 'root') { this.section = 'root' }
    else { this.pathStack.pop() }
  }

  private save(): void {
    // OVERLAY: ProgressDialog
    this.showProgress = true
    this.vm.run('save', () => {
      this.vm.name = this.vm.draft
      this.vm.avatarUrl = this.vm.draftAvatar
      this.section = 'root'
    }, false, { name: this.vm.draft, avatarUrl: this.vm.draftAvatar })
  }

  @Monitor('vm.action')
  actionChanged(): void {
    if (this.vm.action !== 'save') { this.showProgress = false }
    // OVERLAY: ErrorDialog8
    this.showError = this.vm.action === 'saveFailed'
  }

  private logout(force: boolean): void {
    this.confirmLogout = false
    this.vm.run('logout', () => {
      this.pathStack.clear()
      this.pathStack.pushPathByName('OnboardingPage', undefined)
    }, force, { force: force })
  }

  private updateStatus(emoji: string, label: string): void {
    this.customInput = false
    this.picker = false
    this.vm.run('status', () => {
      this.vm.emoji = emoji
      this.vm.status = label
    }, false, { emoji: emoji, text: label })
  }

  private openUrl(url: string): void {
    if (url) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      context.openLink(url).catch(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }))
    }
  }

  @Builder
  heading(label: Resource) {
    Text(label).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_secondary'))
      .padding({ left: 16, right: 16, top: 16, bottom: 8 })
  }

  @Builder
  item(label: Resource, icon: Resource, click: () => void, destructive: boolean = false) {
    ElementListItem({ leadingContent: icon, uiOnClick: click }) {
      Text(label).fontSize(16).fontColor(destructive ? $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_primary'))
    }
  }

  @Builder
  toggle(label: Resource, detail: Resource | undefined, checked: () => boolean, change: () => void) {
    Row({ space: 16 }) {
      Column({ space: 4 }) {
        Text(label).fontSize(16).fontColor($r('app.color.compound_text_primary'))
        if (detail) { Text(detail).fontSize(14).fontColor($r('app.color.compound_text_secondary')) }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: checked() }).onChange((value: boolean) => {
        if (value === checked()) return
        change()
      })
    }.constraintSize({ minHeight: 56 }).width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 }).onClick(change)
  }

  @Builder
  statusChoice(emoji: string, label: Resource) {
    Row({ space: 16 }) {
      Text(emoji).fontSize(16).width(24)
      Text(label).fontSize(16).layoutWeight(1).fontColor($r('app.color.compound_text_primary'))
      if (this.vm.status === this.str(label) && this.vm.emoji === emoji) {
        Image($r('app.media.ic_compound_check')).width(24).height(24)
      }
    }.height(56).width('100%').padding({ left: 16, right: 16 }).onClick(() => this.updateStatus(emoji, this.str(label)))
  }

  @Builder
  statusSheet() {
    Column() {
      this.statusChoice('💬', $r('app.string.screen_settings_user_status_in_a_meeting'))
      this.statusChoice('💡', $r('app.string.screen_settings_user_status_focus_time'))
      this.statusChoice('🚙', $r('app.string.screen_settings_user_status_on_the_road'))
      this.statusChoice('☕', $r('app.string.screen_settings_user_status_be_right_back'))
      this.statusChoice('🌴', $r('app.string.screen_settings_user_status_away'))
      ElementListItem({ uiOnClick: () => {
        this.picker = false
        this.vm.custom = this.vm.status
        this.vm.customEmoji = this.vm.emoji || '😀'
        this.customInput = true
      } }) {
        Text($r('app.string.screen_settings_user_status_custom')).fontColor($r('app.color.compound_text_primary'))
      }
    }.width('100%').padding({ bottom: 16 })
  }

  @Builder
  emojis() {
    // TODO(data-layer) EmojiPickerState
    ElementEmojiPickerRenderer({
      state: ['💬','💡','🚙','☕','🌴','😊','😀','😂','❤️','👍','🎉','🎧','🚀','🏠','💻','😴','📚','🏃','🏝️','✈️','📞','🎵','📝','🥳'],
      onSelectEmoji: (emoji: Object) => { this.vm.customEmoji = emoji as string; this.emojiSheet = false }
    }).padding(16)
  }

  @Builder
  statusRow() {
    ElementHorizontalDivider({ color: $r('app.color.compound_bg_subtle_secondary') })
    if (this.customInput) {
      Row({ space: 8 }) {
        Text(this.vm.customEmoji).width(50).height(50).textAlign(TextAlign.Center)
          .border({ radius: 25, width: 1, color: $r('app.color.compound_bg_subtle_secondary') }).onClick(() => { this.emojiSheet = true })
          .bindSheet($$this.emojiSheet, this.emojis(), { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: elementTheme.canvas() })
        TextInput({ text: this.vm.custom, placeholder: $r('app.string.screen_settings_user_status_custom_hint') })
          .layoutWeight(1).onChange((v: string) => { this.vm.custom = v })
        if (this.vm.custom.trim() && (this.vm.custom !== this.vm.status || this.vm.customEmoji !== this.vm.emoji)) {
          Text($r('app.string.action_save')).onClick(() => this.updateStatus(this.vm.customEmoji, this.vm.custom.trim()))
        } else {
          Text($r('app.string.action_cancel')).onClick(() => { this.customInput = false })
        }
      }.padding(16).width('100%')
    } else {
      Row({ space: 16 }) {
        if (this.vm.status || this.vm.inCall) {
          Text(this.vm.inCall ? '🎧' : this.vm.emoji).width(24).fontSize(16)
          Text(this.vm.inCall ? $r('app.string.common_on_a_call') : this.vm.status).layoutWeight(1)
          Image($r('app.media.ic_compound_close')).width(24).height(24).accessibilityText($r('app.string.action_clear')).accessibilityDescription($r('app.string.action_clear'))
            .onClick(() => this.updateStatus('', ''))
        } else {
          Image($r('app.media.ic_compound_reaction')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
          Text($r('app.string.screen_settings_user_status_placeholder')).fontColor($r('app.color.compound_text_secondary'))
        }
      }.width('100%').height(56).padding({ left: 16, right: 16 }).onClick(() => { this.picker = true })
        .bindSheet($$this.picker, this.statusSheet(), { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: elementTheme.canvas() })
    }
  }

  @Builder
  accountHeader() {
    Row({ space: 13 }) {
      ElementAvatar({ avatarData: this.vm.avatar() }).margin({ top: 7, bottom: 7 })
      Column({ space: 2 }) {
        if (this.vm.name) {
          Text(this.vm.name).fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary')).maxLines(1)
        }
        Text(this.vm.userId).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').padding({ left: 16, right: 16, top: 6, bottom: 6 }).onClick(() => { this.vm.edit(); this.section = 'edit' })
    if (this.vm.showStatus) { this.statusRow() }
    if (this.vm.multiAccount) {
      ElementHorizontalDivider({ thickness: 8, color: $r('app.color.compound_bg_subtle_secondary') })
      if (this.vm.otherSessions.length > 0) {
        Row() {
          Text($r('app.string.common_switch_account')).layoutWeight(1)
          if (!this.expanded) {
            ForEach(this.vm.otherSessions.slice(0, 3), (user: MatrixUser) => {
              ElementAvatar({ avatarData: { id: user.userId, name: user.displayName, url: user.avatarUrl, size: 20 } })
            })
          }
          Image($r('app.media.ic_compound_chevron_down')).width(24).height(24).margin({ left: 8 })
            .rotate({ angle: this.expanded ? -180 : 0 }).animation({ duration: 300 })
        }.height(56).width('100%').padding({ left: 16, right: 16 }).onClick(() => {
          this.getUIContext().animateTo({ duration: 300 }, () => { this.expanded = !this.expanded })
        })
        if (this.expanded) {
          ElementHorizontalDivider()
          ForEach(this.vm.otherSessions, (user: MatrixUser) => {
            ElementMatrixUserRow({ matrixUser: user, avatarSize: 32, verticalSpaceWidth: 16 })
              .padding({ left: 16, top: 2, bottom: 2, right: 8 }).onClick(() => { this.vm.switchSession(user); this.expanded = false })
          })
        }
      }
      if (!this.vm.otherSessions.length || this.expanded) {
        this.item($r('app.string.common_add_another_account'), $r('app.media.ic_compound_plus'), () => this.pathStack.pushPathByName('OnboardingPage', undefined))
      }
    }
  }

  @Builder
  themeMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.theme_system') }).selected(elementTheme.mode === 'System')
        .onClick(() => elementTheme.select(this.getUIContext().getHostContext() as common.UIAbilityContext, 'System'))
      MenuItem({ content: $r('app.string.theme_light') }).selected(elementTheme.mode === 'Light')
        .onClick(() => elementTheme.select(this.getUIContext().getHostContext() as common.UIAbilityContext, 'Light'))
      MenuItem({ content: $r('app.string.theme_dark') }).selected(elementTheme.mode === 'Dark')
        .onClick(() => elementTheme.select(this.getUIContext().getHostContext() as common.UIAbilityContext, 'Dark'))
      if (this.vm.allowBlack) {
        MenuItem({ content: $r('app.string.theme_black') }).selected(elementTheme.mode === 'Black')
          .onClick(() => elementTheme.select(this.getUIContext().getHostContext() as common.UIAbilityContext, 'Black'))
      }
    }
  }

  @Builder
  root() {
    this.accountHeader()
    ElementHorizontalDivider({ thickness: 8, color: $r('app.color.compound_bg_subtle_secondary') })
    this.heading($r('app.string.common_account_settings'))
    if (this.vm.accountUrl) {
      ElementListItem({ leadingContent: $r('app.media.ic_compound_user_profile'), trailingContent: $r('app.media.ic_compound_pop_out'),
        uiOnClick: () => this.openUrl(this.vm.accountUrl) }) {
        Text($r('app.string.action_manage_account_and_devices'))
      }
    }
    if (this.vm.linkDevice) {
      this.item($r('app.string.common_link_new_device'), $r('app.media.ic_compound_devices'), () => this.pathStack.pushPathByName('OnboardingPage', undefined))
    }
    this.item($r('app.string.screen_notification_settings_title'), $r('app.media.ic_compound_notifications'), () => this.pathStack.pushPathByName('NotificationSettingsPage', undefined))
    if (this.vm.backup) {
      Stack({ alignContent: Alignment.End }) {
        this.item($r('app.string.common_encryption'), $r('app.media.ic_compound_key'), () => this.pathStack.pushPathByName('SecureBackupPage', undefined))
        if (this.vm.badge) { ElementRedIndicatorAtom().margin({ right: 16 }) }
      }
    }
    ElementHorizontalDivider()
    this.item($r('app.string.common_moderation_and_safety'), $r('app.media.ic_compound_admin'), () => { this.section = 'moderation' })
    if (this.vm.report) {
      this.item($r('app.string.common_report_a_problem'), $r('app.media.ic_compound_chat_problem'), () => this.pathStack.pushPathByName('BugReportPage', undefined))
    }
    ElementHorizontalDivider()
    this.item($r('app.string.action_signout'), $r('app.media.ic_compound_close'), () => { this.confirmLogout = true }, true)
    if (this.vm.deactivate) {
      this.item($r('app.string.action_delete_account'), $r('app.media.ic_compound_delete'), () => this.pathStack.pushPathByName('DeactivateAccountPage', undefined), true)
    }
    ElementHorizontalDivider({ thickness: 8, color: $r('app.color.compound_bg_subtle_secondary') })
    this.heading($r('app.string.common_app_settings'))
    Row({ space: 16 }) {
      Image($r('app.media.ic_compound_dark_mode')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      Text($r('app.string.common_appearance')).layoutWeight(1).fontColor($r('app.color.compound_text_primary'))
      Text(elementTheme.mode === 'Light' ? $r('app.string.theme_light') : elementTheme.mode === 'Dark' ? $r('app.string.theme_dark') :
        elementTheme.mode === 'Black' ? $r('app.string.theme_black') : $r('app.string.theme_system')).fontColor($r('app.color.compound_text_secondary'))
      Image($r('app.media.ic_compound_chevron_up_down')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
    }.width('100%').height(56).padding({ left: 16, right: 16 }).bindMenu(this.themeMenu)
    this.item($r('app.string.common_media_upload_quality'), $r('app.media.ic_compound_image'), () => { this.section = 'media' })
    this.item($r('app.string.common_screen_lock'), $r('app.media.ic_compound_lock'), () => this.pathStack.pushPathByName('LockScreenSettingsPage', undefined))
    this.item($r('app.string.common_location_sharing'), $r('app.media.ic_compound_location_pin'), () => this.pathStack.pushPathByName('LocationSettingsPage', undefined))
    ElementHorizontalDivider({ color: $r('app.color.compound_bg_subtle_secondary') })
    if (this.vm.showAnalytics) {
      this.item($r('app.string.common_analytics'), $r('app.media.ic_compound_chart'), () => { this.section = 'analytics' })
    }
    if (this.vm.showLabs) {
      this.item($r('app.string.screen_labs_title'), $r('app.media.ic_compound_labs'), () => { this.section = 'labs' })
    }
    this.item($r('app.string.common_about'), $r('app.media.ic_compound_info'), () => { this.section = 'about' })
    if (this.vm.developer) {
      this.item($r('app.string.common_developer_options'), $r('app.media.ic_compound_code'), () => this.pathStack.pushPathByName('DeveloperSettingsPage', undefined))
    }
    Text(this.vm.version).width('100%').textAlign(TextAlign.Center).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      .padding({ left: 16, right: 16, top: 16, bottom: 24 }).onClick(() => { if (!this.vm.developer) { this.vm.unlock() } })
  }

  @Builder
  media() {
    if (this.vm.mediaLoaded && this.vm.legacyCompression) {
      this.toggle($r('app.string.screen_advanced_settings_media_compression_title'), $r('app.string.screen_advanced_settings_media_compression_description'),
        () => this.vm.compressImage, () => { this.vm.compressImage = !this.vm.compressImage })
    } else if (this.vm.mediaLoaded) {
      this.toggle($r('app.string.screen_advanced_settings_optimise_image_upload_quality_title'),
        $r('app.string.screen_advanced_settings_optimise_image_upload_quality_description'), () => this.vm.compressImage, () => { this.vm.compressImage = !this.vm.compressImage })
      ElementListItem({ uiOnClick: () => {
        // OVERLAY: VideoQualitySelectorDialog
        this.showVideo = true
      } }) {
        Text($r('app.string.screen_advanced_settings_optimise_video_upload_quality_title')).fontColor($r('app.color.compound_text_primary'))
        Text($r('app.string.screen_advanced_settings_optimise_video_upload_quality_description',
          this.str(this.vm.videoQuality === 'HIGH' ? $r('app.string.screen_advanced_settings_optimise_video_upload_quality_high') :
            this.vm.videoQuality === 'LOW' ? $r('app.string.screen_advanced_settings_optimise_video_upload_quality_low') :
            $r('app.string.screen_advanced_settings_optimise_video_upload_quality_standard')))).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }
    }
  }

  @Builder
  moderation() {
    this.heading($r('app.string.screen_moderation_and_safety_share_presence_heading'))
    this.toggle($r('app.string.screen_advanced_settings_share_presence'), $r('app.string.screen_advanced_settings_share_presence_description'),
      () => this.vm.presence, () => { this.vm.presence = !this.vm.presence })
    ElementHorizontalDivider()
    this.heading($r('app.string.screen_moderation_and_safety_invites_heading'))
    this.toggle($r('app.string.screen_advanced_settings_hide_invite_avatars_toggle_title'), undefined, () => this.vm.hideInvite,
      () => { this.vm.hideInvite = !this.vm.hideInvite })
    ElementHorizontalDivider()
    this.heading($r('app.string.screen_advanced_settings_show_media_timeline_title'))
    Text($r('app.string.screen_advanced_settings_show_media_timeline_subtitle')).fontSize(14).padding({ left: 16, right: 16 })
    Row() {
      Text($r('app.string.screen_advanced_settings_show_media_timeline_always_show')).layoutWeight(1)
      Radio({ value: 'always_show', group: 'media' }).checked(this.vm.preview === 0).onChange((value: boolean) => { if (value) { this.vm.preview = 0 } })
    }.width('100%').height(56).padding({ left: 16, right: 16 }).onClick(() => { this.vm.preview = 0 })
    Row() {
      Text($r('app.string.screen_advanced_settings_show_media_timeline_private_rooms')).layoutWeight(1)
      Radio({ value: 'private_rooms', group: 'media' }).checked(this.vm.preview === 1).onChange((value: boolean) => { if (value) { this.vm.preview = 1 } })
    }.width('100%').height(56).padding({ left: 16, right: 16 }).onClick(() => { this.vm.preview = 1 })
    Row() {
      Text($r('app.string.screen_advanced_settings_show_media_timeline_always_hide')).layoutWeight(1)
      Radio({ value: 'always_hide', group: 'media' }).checked(this.vm.preview === 2).onChange((value: boolean) => { if (value) { this.vm.preview = 2 } })
    }.width('100%').height(56).padding({ left: 16, right: 16 }).onClick(() => { this.vm.preview = 2 })
    if (this.vm.blockedUsers.length > 0) {
      ElementHorizontalDivider()
      this.heading($r('app.string.screen_moderation_and_safety_other_users_heading'))
      this.item($r('app.string.common_blocked_users'), $r('app.media.ic_compound_block'), () => { this.section = 'blocked' })
    }
  }

  @Builder
  blocked() {
    ForEach(this.vm.blockedUsers, (user: MatrixUser) => {
      ElementMatrixUserRow({ matrixUser: user }).padding(16)
        .gesture(GestureGroup(GestureMode.Exclusive,
          LongPressGesture().onAction(() => {
            pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, user.userId))
              .then(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.common_copied_to_clipboard') }))
          }),
          TapGesture().onAction(() => { this.unblockId = user.userId })
        ))
    })
  }

  @Builder
  labs() {
    ElementIconTitleSubtitleMolecule({ title: this.str($r('app.string.screen_labs_header_title')),
      subTitle: this.str($r('app.string.screen_labs_header_description')), iconStyle: $r('app.media.ic_compound_labs') })
      .padding({ left: 24, right: 24, top: 24 })
    Column() {
      this.toggle($r('app.string.screen_labs_enable_threads'), $r('app.string.screen_labs_enable_threads_description'), () => this.vm.labs[0], () => this.vm.toggleLab(0))
      this.toggle($r('app.string.screen_labs_enable_gallery'), $r('app.string.screen_labs_enable_gallery_description'), () => this.vm.labs[1], () => this.vm.toggleLab(1))
      this.toggle($r('app.string.screen_labs_enable_knocking'), $r('app.string.screen_labs_enable_knocking_description'), () => this.vm.labs[2], () => this.vm.toggleLab(2))
    }.padding({ left: 10, right: 10, top: 20, bottom: 20 })
  }

  @Builder
  about() {
    ElementListItem({ uiOnClick: () => this.openUrl('https://element.io/copyright') }) {
      Text($r('app.string.common_copyright')).fontColor($r('app.color.compound_text_primary'))
    }
    ElementListItem({ uiOnClick: () => this.openUrl('https://element.io/acceptable-use-policy-terms') }) {
      Text($r('app.string.common_acceptable_use_policy')).fontColor($r('app.color.compound_text_primary'))
    }
    ElementListItem({ uiOnClick: () => this.openUrl('https://element.io/privacy') }) {
      Text($r('app.string.common_privacy_policy')).fontColor($r('app.color.compound_text_primary'))
    }
    ElementListItem({ uiOnClick: () => this.openUrl('https://github.com/element-hq/element-x-android/blob/develop/LICENSE') }) {
      Text($r('app.string.common_open_source_licenses')).fontColor($r('app.color.compound_text_primary'))
    }
  }

  @LocalBuilder
  editBack() {
    ElementBackButton({ uiOnClick: () => this.back() })
  }

  @LocalBuilder
  editSave() {
    Text($r('app.string.action_save')).fontColor(this.vm.dirty() ? $r('app.color.compound_text_action_accent') : $r('app.color.compound_text_disabled'))
      .padding(16).enabled(this.vm.dirty()).onClick(() => this.save())
  }

  @Builder
  edit() {
    Column() {
      ElementTopAppBar({ titleStr: this.str($r('app.string.screen_edit_profile_title')), navigationIcon: this.editBack, actions: this.editSave })
      Scroll() {
        Column() {
          ElementAvatarPickerView({ state: this.vm.avatar(true), uiEnabled: this.vm.canChangeAvatar, uiOnClick: () => {
            // OVERLAY: AvatarActionBottomSheet
            this.showAvatar = true
          } })
          Text(this.vm.userId).fontSize(18).margin({ top: 16, bottom: 32 })
          Text($r('app.string.screen_edit_profile_display_name')).width('100%').fontSize(14)
          TextInput({ text: this.vm.draft, placeholder: $r('app.string.common_room_name_placeholder') })
            .enabled(this.vm.canChangeName).onChange((value: string) => { this.vm.draft = value })
        }.width('100%').padding({ left: 16, right: 16, top: 24 })
      }.layoutWeight(1).align(Alignment.TopStart)
    }.width('100%').height('100%')
  }

  @Builder
  dialogs() {
    if (this.showSave) {
      ElementSaveChangesDialog({ onSaveClick: () => { this.showSave = false; this.save() },
        onDiscardClick: () => { this.showSave = false; this.vm.edit(); this.section = 'root' },
        onDismiss: () => { this.showSave = false } })
    } else if (this.showProgress) {
      ElementAsyncProgressDialog({})
    } else if (this.showError) {
      ElementAsyncActionErrorDialog({ title: this.str($r('app.string.common_something_went_wrong')),
        content: this.str($r('app.string.error_unknown')),
        onErrorDismiss: () => { this.showError = false } })
    } else if (this.showVideo) {
      VideoQualitySelectorDialog({ mode: 'settings', selectedPreset: this.vm.videoQuality as VideoQualityPreset,
        onSubmit: (preset: VideoQualityPreset) => { this.vm.videoQuality = preset; this.showVideo = false },
        onDismiss: () => { this.showVideo = false } })
    } else if (this.showAvatar) {
      AvatarActionBottomSheet({ actions: this.vm.draftAvatar ? ['takePhoto', 'choosePhoto', 'remove'] : ['takePhoto', 'choosePhoto'],
        onSelectAction: (action: AvatarActionType) => { if (action === 'remove') this.vm.draftAvatar = '' },
        onDismiss: () => { this.showAvatar = false } })
    } else if (this.confirmLogout) {
      ElementConfirmationDialog({ title: this.str($r('app.string.action_signout')),
        content: this.str($r('app.string.screen_signout_confirmation_dialog_content')),
        submitText: this.str($r('app.string.action_signout')), destructiveSubmit: true,
        onSubmitClick: () => this.logout(false), onDismiss: () => { this.confirmLogout = false } })
    } else if (this.vm.action === 'logout') {
      ElementProgressDialog({ text: this.str($r('app.string.screen_signout_in_progress_dialog_content')) })
    } else if (this.vm.action === 'logoutFailed') {
      ElementRetryDialog({ content: this.str($r('app.string.error_unknown')), retryText: this.str($r('app.string.action_signout_anyway')),
        onRetry: () => this.logout(true), onDismiss: () => { this.vm.action = '' } })
    } else if (this.vm.action === 'labs') {
      ElementProgressDialog()
    } else if (this.unblockId) {
      ElementConfirmationDialog({ title: this.str($r('app.string.screen_blocked_users_unblock_alert_title')),
        content: this.str($r('app.string.screen_blocked_users_unblock_alert_description')),
        submitText: this.str($r('app.string.screen_blocked_users_unblock_alert_action')),
        onDismiss: () => { this.unblockId = '' },
        onSubmitClick: () => {
          const id = this.unblockId
          this.unblockId = ''
          this.vm.run('unblock', () => { this.vm.blockedUsers = this.vm.blockedUsers.filter((user: MatrixUser) => user.userId !== id) }, false, { userId: id })
        } })
    } else if (this.vm.action === 'status' || this.vm.action === 'unblock') {
      ElementAsyncIndicator({ text: this.str(this.vm.action === 'status' ? $r('app.string.common_saving') : $r('app.string.screen_blocked_users_unblocking')) })
    } else if (this.vm.action === 'statusFailed' || this.vm.action === 'unblockFailed') {
      Text($r('app.string.common_failed')).fontColor($r('app.color.compound_text_critical_primary')).padding(10)
    }
  }

  // PushHistory callback in PreferencesFlowNode.
  navigateToEvent(roomId: string, eventId: string): void {
    this.pathStack.pushPathByName('LoadingRoomPage', { roomId: roomId, eventId: eventId } as RouteArgs)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        if (this.section === 'edit') {
          this.edit()
        } else if (this.section === 'blocked') {
          ElementPreferencePage({ title: this.str($r('app.string.common_blocked_users')), onBackClick: () => this.back() }) {
            this.blocked()
          }
        } else if (this.section === 'moderation') {
          ElementPreferencePage({ title: this.str($r('app.string.common_moderation_and_safety')), onBackClick: () => this.back() }) {
            this.moderation()
          }
        } else if (this.section === 'media') {
          ElementPreferencePage({ title: this.str($r('app.string.common_media_upload_quality')), onBackClick: () => this.back() }) {
            this.media()
          }
        } else if (this.section === 'labs') {
          ElementPreferencePage({ title: this.str($r('app.string.screen_labs_title')), onBackClick: () => this.back() }) {
            this.labs()
          }
        } else if (this.section === 'about') {
          ElementPreferencePage({ title: this.str($r('app.string.common_about')), onBackClick: () => this.back() }) {
            this.about()
          }
        } else if (this.section === 'analytics') {
          ElementPreferencePage({ title: this.str($r('app.string.common_analytics')), onBackClick: () => this.back() }) {
            this.toggle($r('app.string.screen_analytics_settings_share_data'), $r('app.string.screen_analytics_settings_help_us_improve'),
              () => this.vm.analytics, () => { this.vm.analytics = !this.vm.analytics })
            Text(this.str($r('app.string.screen_analytics_settings_read_terms')).replace('%1$s', this.str($r('app.string.screen_analytics_settings_read_terms_content_link'))))
              .fontSize(14).padding(16).onClick(() => this.openUrl('https://element.io/privacy'))
          }
        } else {
          ElementPreferencePage({ title: this.str($r('app.string.common_settings')), onBackClick: () => this.back() }) {
            this.root()
          }
        }
        this.dialogs()
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; this.vm.refresh() })
      .onBackPressed(() => { this.back(); return true })
  }
}
