import { RouteArgs } from './model/RouteArgs'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { RoomDetailsPageViewModel } from './viewmodel/RoomDetailsPageViewModel'
import { RoomDetails } from './model/RoomDetailsPage/RoomDetails'
import { tintFilter } from '../components/IconTint'
import { elementTheme } from '../components/ElementTheme'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementHorizontalDivider } from '../components/HorizontalDivider/HorizontalDivider'
import { ElementClickableLinkText } from '../components/ClickableLinkText/ClickableLinkText'
import { ElementCounterAtom } from '../components/CounterAtom/CounterAtom'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementLeaveRoomConfirmationDialog, ElementLeaveRoomProgressDialog } from './components/LeaveRoomConfirmationDialog/LeaveRoomConfirmationDialog'

@Builder
export function RoomDetailsPageBuilder() {
  RoomDetailsPage()
}

@ComponentV2
export struct RoomDetailsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: RoomDetailsPageViewModel = new RoomDetailsPageViewModel()
  @Local demote: boolean = false
  @Local leave: boolean = false
  @Local leaveInProgress: boolean = false

  @Monitor('vm.dialog')
  private leaveFinished(): void {
    if (this.leaveInProgress && this.vm.dialog !== 'progress') this.leaveInProgress = false
  }

  private str(res: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(res.id) ?? ''
  }

  private copy(value: string): void {
    this.vm.copy(value).then((ok: boolean) => {
      this.getUIContext().getPromptAction().showToast({ message: ok ? $r('app.string.common_copied_to_clipboard') : $r('app.string.error_unknown') })
    })
  }

  private async share(): Promise<void> {
    const target = this.vm.room.roomAlias || this.vm.room.roomId
    if (!target) { return }
    try {
      const data = new systemShare.SharedData({
        utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
        content: 'https://matrix.to/#/' + encodeURIComponent(target)
      })
      const controller = new systemShare.ShareController(data)
      await controller.show(this.getUIContext().getHostContext() as common.UIAbilityContext, {
        selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DEFAULT
      })
    } catch {
      this.vm.dialog = 'error'
    }
  }

  private edit(topic: boolean): void {
    this.pathStack.pushPathByName('RoomDetailsEditPage', { roomId: this.vm.room.roomId,
      roomName: this.vm.room.roomName, topic: this.vm.room.topic, focusTopic: topic } as RouteArgs)
  }

  private invite(): void {
    this.pathStack.pushPathByName('InvitePeoplePage', { roomId: this.vm.room.roomId } as RouteArgs)
  }

  private call(intent: string): void {
    this.pathStack.pushPathByName('ElementCallPage', { roomId: this.vm.room.roomId, callIntent: intent } as RouteArgs)
  }

  @Builder
  backButton() {
    ElementBackButton({ uiOnClick: () => {
      if (!this.vm.back()) { this.pathStack.pop() }
    } })
  }

  @Builder
  actions() {
    if (this.vm.section === 'report') {
      Text($r('app.string.action_report_room')).fontColor($r('app.color.compound_text_critical_primary')).padding(12)
        .enabled(this.vm.report.trim().length > 0).onClick(() => this.vm.submit('report'))
    } else if (this.vm.section && this.vm.section !== 'roles') {
      Text($r('app.string.action_save')).fontColor($r('app.color.compound_text_action_accent')).padding(12)
        .onClick(() => {
          if (this.vm.selected && this.vm.section !== 'moderator') { this.vm.dialog = this.vm.section }
          else { this.vm.submit(this.vm.section) }
        })
    } else if (!this.vm.section && !this.vm.room.userId && this.vm.room.canEdit) {
      Image($r('app.media.ic_compound_overflow_vertical')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary'))).accessibilityText($r('app.string.a11y_user_menu'))
        .accessibilityDescription($r('app.string.a11y_user_menu'))
        .bindMenu([{ value: this.str($r('app.string.action_edit')), action: () => this.edit(false) }])
    }
  }

  @Builder
  badge(icon: Resource, label: Resource, positive: boolean = false) {
    Row({ space: 5 }) {
      Image(icon).width(16).height(16).supportSvg2(true)
        .colorFilter(tintFilter(positive ? $r('app.color.compound_icon_accent_primary') : $r('app.color.compound_icon_info_primary')))
      Text(label).fontSize(12).lineHeight(16).fontColor(positive ? $r('app.color.compound_text_badge_accent') : $r('app.color.compound_text_badge_info'))
    }.padding({ left: 8, right: 12, top: 4.5, bottom: 4.5 }).borderRadius(16)
    .backgroundColor(positive ? $r('app.color.compound_bg_badge_accent') : $r('app.color.compound_bg_badge_info')).margin(4)
  }

  @Builder
  header() {
    Column({ space: 12 }) {
      ElementAvatar({ avatarData: { id: this.vm.room.userId ?? this.vm.room.roomId ?? '',
        name: this.vm.room.roomName, url: this.vm.room.roomAvatarUrl, size: 96 },
        contentDescription: this.str($r('app.string.a11y_room_avatar')) })
        .margin({ bottom: 12 }).onClick(() => {
          if (this.vm.room.roomAvatarUrl) {
            this.pathStack.pushPathByName('MediaViewerPage', { url: this.vm.room.roomAvatarUrl, name: this.vm.room.roomName } as RouteArgs)
          }
        })
      Text(this.vm.room.roomName || $r('app.string.common_no_room_name')).fontWeight(FontWeight.Bold)
        .fontSize(24).lineHeight(32).textAlign(TextAlign.Center).fontColor($r('app.color.compound_text_primary'))
      if (this.vm.room.userId && this.vm.room.status) {
        Text(this.vm.room.status).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_secondary'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      if (this.vm.subtitle()) {
        Text(this.vm.subtitle()).fontColor($r('app.color.compound_text_secondary')).fontSize(16).textAlign(TextAlign.Center)
          .onClick(() => this.copy(this.vm.subtitle()))
      }
    }.width('100%').padding({ left: 16, right: 16, bottom: 8 })
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
      if (this.vm.room.isEncrypted) {
        this.badge($r('app.media.ic_compound_lock_solid'), $r('app.string.screen_room_details_badge_encrypted'), true)
      } else {
        this.badge($r('app.media.ic_compound_lock_off'), $r('app.string.screen_room_details_badge_not_encrypted'))
      }
      if (this.vm.room.isPublic) { this.badge($r('app.media.ic_compound_public'), $r('app.string.screen_room_details_badge_public')) }
      if (this.vm.room.isEncrypted) {
        if (this.vm.room.history === 'Shared') {
          this.badge($r('app.media.ic_compound_history'), $r('app.string.crypto_history_sharing_room_info_shared_badge_content'))
        } else if (this.vm.room.history === 'WorldReadable') {
          this.badge($r('app.media.ic_compound_user_profile_solid'), $r('app.string.crypto_history_sharing_room_info_world_readable_badge_content'))
        } else if (this.vm.room.history === 'Invited' || this.vm.room.history === 'Joined') {
          this.badge($r('app.media.ic_compound_visibility_off'), $r('app.string.crypto_history_sharing_room_info_hidden_badge_content'))
        }
      }
    }.width('100%').padding({ left: 12, right: 12, bottom: 28 })
    Row() {
      if (this.vm.room.notifications !== false) {
        if (this.vm.muted) {
          this.mainAction($r('app.media.ic_compound_notifications_off'),
            $r('app.string.common_unmute'), () => this.vm.toggleMute())
        } else {
          this.mainAction($r('app.media.ic_compound_notifications'),
            $r('app.string.common_mute'), () => this.vm.toggleMute())
        }
      }
      if (this.vm.room.canCall) {
        if (this.vm.room.userId) { this.mainAction($r('app.media.ic_compound_voice_call'), $r('app.string.action_call'), () => this.call('AUDIO')) }
        this.mainAction($r('app.media.ic_compound_video_call'), $r('app.string.common_video'), () => this.call('VIDEO'))
      }
      if (!this.vm.room.userId) {
        if (this.vm.room.canInvite) { this.mainAction($r('app.media.ic_compound_user_add'), $r('app.string.action_invite'), () => this.invite()) }
        this.mainAction($r('app.media.ic_compound_share_android'), $r('app.string.action_share'), () => this.share())
      }
    }.width('100%').padding({ left: 16, right: 16, bottom: 12 }).justifyContent(FlexAlign.SpaceEvenly)
  }

  @Builder
  mainAction(icon: Resource, label: Resource, action: () => void) {
    Column({ space: 14 }) {
      Image(icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      Text(label).fontSize(14).lineHeight(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary'))
        .textAlign(TextAlign.Center)
    }.constraintSize({ minWidth: 76, maxWidth: 96 }).onClick(action)
  }

  @Builder
  heading(label: Resource) {
    Text(label).width('100%').padding(16).fontWeight(FontWeight.Medium).fontSize(16).fontColor($r('app.color.compound_text_primary'))
  }

  @Builder
  item(icon: Resource, label: Resource, action: () => void, kind: string = '', note: ResourceStr = '') {
    ElementListItem({ uiOnClick: action }) {
      Row({ space: 16 }) {
        Image(icon).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(kind === 'danger' ? $r('app.color.compound_icon_critical_primary') : $r('app.color.compound_icon_primary')))
        Column({ space: 4 }) {
          Text(label).fontSize(16).lineHeight(24)
            .fontColor(kind === 'danger' ? $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_primary'))
          if (kind === 'notifications') {
            Text(this.vm.customMode ? $r('app.string.screen_room_details_notification_mode_custom') : $r('app.string.screen_room_details_notification_mode_default'))
              .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          } else if (kind === 'copy' || kind === 'version') {
            Text(kind === 'copy' ? (this.vm.room.roomId ?? '') : (this.vm.room.roomVersion || $r('app.string.room_details_unknown_version')))
              .fontSize(12).fontColor($r('app.color.compound_text_secondary'))
          } else if (note) { Text(note).fontSize(14).lineHeight(20).fontColor($r('app.color.compound_text_secondary')) }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        if (kind === 'unread') {
          Row().width(8).height(8).borderRadius(4).backgroundColor($r('app.color.compound_icon_accent_primary'))
        } else if (kind === 'pin') {
          if (this.vm.room.pinnedMessagesCount === null) {
            LoadingProgress().width(24).height(24).color($r('app.color.compound_icon_primary'))
          } else {
            Text(String(this.vm.room.pinnedMessagesCount ?? 0)).fontColor($r('app.color.compound_text_secondary'))
          }
        } else if (kind === 'knock' && this.vm.room.knockRequestsCount) {
          ElementCounterAtom({ count: this.vm.room.knockRequestsCount })
        } else if ((kind === 'people' && this.vm.room.verificationViolation) || (kind === 'profile' && this.vm.room.verification === 'error')) {
          Image($r('app.media.ic_compound_error_solid')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_critical_primary')))
        } else if (kind === 'profile' && this.vm.room.verification === 'verified') {
          Image($r('app.media.ic_compound_verified')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_success_primary')))
        } else if (kind === 'people') {
          Text(String(this.vm.room.memberCount ?? 0)).fontColor($r('app.color.compound_text_secondary'))
        } else if (kind === 'copy') {
          Image($r('app.media.ic_compound_copy')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
        } else if (kind === 'favorite') {
          Toggle({ type: ToggleType.Switch, isOn: this.vm.favorite }).selectedColor($r('app.color.compound_icon_accent_primary'))
            .onChange((value: boolean) => { this.vm.favorite = value })
        }
      }.width('100%')
    }
  }

  @Builder
  details() {
    this.header()
    if (this.vm.room.topic || (!this.vm.room.userId && this.vm.room.canEditTopic)) {
      this.heading($r('app.string.common_topic'))
      if (this.vm.room.topic) {
        ElementClickableLinkText({ text: this.vm.room.topic, style: { size: 14 }, color: $r('app.color.compound_text_secondary') })
          .padding({ left: 16, right: 16, top: 8, bottom: 12 })
      } else {
        this.item($r('app.media.ic_compound_plus'), $r('app.string.screen_room_details_add_topic_title'), () => this.edit(true))
      }
    }
    ElementHorizontalDivider()
    if (this.vm.unread) {
      this.item($r('app.media.ic_compound_mark_as_read'), $r('app.string.screen_roomlist_mark_as_read'), () => { this.vm.unread = false }, 'unread')
    } else {
      this.item($r('app.media.ic_compound_mark_as_unread'), $r('app.string.screen_roomlist_mark_as_unread'), () => { this.vm.unread = true })
    }
    ElementHorizontalDivider()
    this.item($r('app.media.ic_compound_image'), $r('app.string.screen_room_details_media_gallery_title'), () => {
      this.pathStack.pushPathByName('MediaGalleryPage', { roomId: this.vm.room.roomId } as RouteArgs)
    })
    this.item($r('app.media.ic_compound_pin'), $r('app.string.screen_room_details_pinned_events_row_title'), () => {
      this.pathStack.pushPathByName('PinnedMessagesPage', { roomId: this.vm.room.roomId } as RouteArgs)
    }, 'pin')
    this.item($r('app.media.ic_compound_polls'), $r('app.string.screen_polls_history_title'), () => {
      this.pathStack.pushPathByName('PollHistoryPage', { roomId: this.vm.room.roomId } as RouteArgs)
    })
    if (!this.vm.room.userId) {
      ElementHorizontalDivider()
      this.item($r('app.media.ic_compound_user'), $r('app.string.common_people'), () => {
        this.pathStack.pushPathByName('RoomMemberListPage', { roomId: this.vm.room.roomId } as RouteArgs)
      }, 'people')
      if (this.vm.room.knockRequestsCount !== undefined) {
        this.item($r('app.media.ic_compound_ask_to_join'), $r('app.string.screen_room_details_requests_to_join_title'), () => {
          this.pathStack.pushPathByName('KnockRequestsPage', { roomId: this.vm.room.roomId } as RouteArgs)
        }, 'knock')
      }
      if (this.vm.room.canManage && this.vm.role !== 'member') {
        this.item($r('app.media.ic_compound_admin'), $r('app.string.screen_room_details_roles_and_permissions'), () => this.vm.openSection('roles'))
      }
    } else {
      if (this.vm.room.canInvite) {
        ElementHorizontalDivider()
        this.item($r('app.media.ic_compound_user_add'), $r('app.string.screen_room_details_invite_title'), () => this.invite())
      }
      if (this.vm.room.profileLoaded !== false) {
        ElementHorizontalDivider()
        this.item($r('app.media.ic_compound_user_profile'), $r('app.string.screen_room_details_profile_row_title'), () => {
          this.pathStack.pushPathByName('UserProfilePage', { userId: this.vm.room.userId } as RouteArgs)
        }, 'profile')
      }
    }
    ElementHorizontalDivider()
    if (this.vm.room.notifications !== false) {
      this.item($r('app.media.ic_compound_notifications'), $r('app.string.screen_room_details_notification_title'), () => {
        this.pathStack.pushPathByName('NotificationSettingsPage', { roomId: this.vm.room.roomId } as RouteArgs)
      }, 'notifications')
    }
    if (this.vm.favorite) {
      this.item($r('app.media.ic_compound_favourite_solid'),
        $r('app.string.common_favourited'), () => { this.vm.favorite = !this.vm.favorite }, 'favorite')
    } else {
      this.item($r('app.media.ic_compound_favourite'),
        $r('app.string.common_favourite'), () => { this.vm.favorite = !this.vm.favorite }, 'favorite')
    }
    if (!this.vm.room.userId && this.vm.room.canShowSecurity) {
      this.item($r('app.media.ic_compound_lock'), $r('app.string.screen_room_details_security_and_privacy_title'), () => {
        this.pathStack.pushPathByName('SecurityAndPrivacyPage', { roomId: this.vm.room.roomId, isEncrypted: this.vm.room.isEncrypted } as RouteArgs)
      })
    }
    if (this.vm.room.isEncrypted) {
      ElementHorizontalDivider().margin({ top: 16 })
      this.heading($r('app.string.screen_room_details_security_title'))
      this.item($r('app.media.ic_compound_lock'), $r('app.string.screen_room_details_encryption_enabled_title'), () => {}, '', $r('app.string.screen_room_details_encryption_enabled_subtitle'))
    }
    ElementHorizontalDivider()
    if (this.vm.room.userId && this.vm.room.profileLoaded !== false) {
      if (this.vm.blocked) {
        this.item($r('app.media.ic_compound_block'), $r('app.string.screen_dm_details_unblock_user'),
          () => { this.vm.dialog = 'block' }, '')
      } else {
        this.item($r('app.media.ic_compound_block'), $r('app.string.screen_dm_details_block_user'),
          () => { this.vm.dialog = 'block' }, 'danger')
      }
    }
    if (this.vm.room.canReport) {
      this.item($r('app.media.ic_compound_chat_problem'), $r('app.string.action_report_room'), () => this.vm.openSection('report'), 'danger')
    }
    this.item($r('app.media.ic_compound_leave'), $r('app.string.action_leave_room'), () => {
      // OVERLAY: LeaveRoomConfirmationDialog
      this.leave = true
    }, 'danger')
    if (this.vm.room.showDebugInfo) {
      ElementHorizontalDivider()
      this.item($r('app.media.ic_compound_code'), $r('app.string.room_details_internal_id'), () => this.copy(this.vm.room.roomId ?? ''), 'copy')
      this.item($r('app.media.ic_compound_info'), $r('app.string.room_details_version'), () => {}, 'version')
    }
  }

  @Builder
  roleSheet() {
    Column() {
      Text($r('app.string.screen_room_roles_and_permissions_change_my_role')).padding(14).fontSize(16)
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary'))
      Text($r('app.string.screen_room_change_role_confirm_demote_self_description')).fontSize(16).fontColor($r('app.color.compound_text_primary'))
        .padding({ left: 14, right: 14, bottom: 16 })
      if (this.vm.role === 'admin') {
        ElementListItem({ uiOnClick: () => { this.demote = false; this.vm.submit('demote') } }) {
          Text($r('app.string.screen_room_roles_and_permissions_change_role_demote_to_moderator')).fontColor($r('app.color.compound_text_critical_primary'))
        }
      }
      ElementListItem({ uiOnClick: () => { this.demote = false; this.vm.submit('member') } }) {
        Text($r('app.string.screen_room_roles_and_permissions_change_role_demote_to_member')).fontColor($r('app.color.compound_text_critical_primary'))
      }
      ElementListItem({ uiOnClick: () => { this.demote = false } }) {
        Text($r('app.string.action_cancel')).fontColor($r('app.color.compound_text_primary'))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  private sectionTitle(): string {
    switch (this.vm.section) {
      case 'roles': return this.str($r('app.string.screen_room_roles_and_permissions_title'))
      case 'admin': return this.str($r('app.string.screen_room_change_role_administrators_title'))
      case 'owner': return this.str($r('app.string.screen_room_change_role_owners_title'))
      case 'moderator': return this.str($r('app.string.screen_room_change_role_moderators_title'))
      case 'report': return this.str($r('app.string.screen_report_room_title'))
      default: return ''
    }
  }

  @Builder
  subpage() {
    if (this.vm.section === 'roles') {
      this.heading($r('app.string.screen_room_roles_and_permissions_roles_header'))
      ElementListItem({ uiOnClick: () => this.vm.openSection('admin') }) {
        Text($r('app.string.screen_room_roles_and_permissions_admins')).fontColor($r('app.color.compound_text_primary'))
      }
      ElementListItem({ uiOnClick: () => this.vm.openSection('owner') }) {
        Text($r('app.string.screen_room_roles_and_permissions_owners')).fontColor($r('app.color.compound_text_primary'))
      }
      ElementListItem({ uiOnClick: () => this.vm.openSection('moderator') }) {
        Text($r('app.string.screen_room_roles_and_permissions_moderators')).fontColor($r('app.color.compound_text_primary'))
      }
      ElementListItem({ uiOnClick: () => { this.demote = true } }) {
        Text($r('app.string.screen_room_roles_and_permissions_change_my_role')).fontColor($r('app.color.compound_text_primary'))
      }
      ElementHorizontalDivider()
      ElementListItem({ uiOnClick: () => { this.vm.dialog = 'reset' } }) {
        Text($r('app.string.screen_room_roles_and_permissions_reset')).fontColor($r('app.color.compound_text_critical_primary'))
      }
    } else if (this.vm.section === 'report') {
      TextArea({ text: this.vm.report, placeholder: $r('app.string.screen_report_room_reason_placeholder') })
        .onChange((value: string) => { this.vm.report = value })
      Text($r('app.string.screen_report_room_reason_footer')).fontSize(14).fontColor($r('app.color.compound_text_secondary')).padding(16)
    } else {
      Search({ value: this.vm.query, placeholder: $r('app.string.common_search_for_someone') })
        .onChange((value: string) => { this.vm.query = value })
      this.heading($r('app.string.screen_room_member_list_mode_members'))
      if (this.vm.candidate.toLowerCase().includes(this.vm.query.toLowerCase())) {
        ElementListItem({ uiOnClick: () => { this.vm.selected = !this.vm.selected } }) {
          Row({ space: 12 }) {
            ElementAvatar({ avatarData: { id: this.vm.candidate, size: 36 } })
            Text(this.vm.candidate).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
            Checkbox().select(this.vm.selected).onChange((checked: boolean) => { this.vm.selected = checked })
          }.width('100%')
        }
      }
    }
  }

  @Builder
  inviteProgress() {
    Column({ space: 16 }) {
      Text($r('app.string.screen_room_details_invite_people_preparing')).fontColor($r('app.color.compound_text_primary')).margin({ top: 8 })
      Text($r('app.string.screen_room_details_invite_people_dont_close')).fontColor($r('app.color.compound_text_secondary'))
    }
  }

  @Builder
  confirm(title: Resource, description: Resource, submit: Resource, danger: boolean = false) {
    ElementConfirmationDialog({ title: this.str(title), content: this.str(description), submitText: this.str(submit),
      destructiveSubmit: danger, onDismiss: () => { this.vm.dialog = '' },
      onSubmitClick: () => this.vm.submit(this.vm.dialog) })
  }

  @Builder
  dialogs() {
    if (this.leave) {
      ElementLeaveRoomConfirmationDialog({ kind: 'generic', roomId: this.vm.room.roomId ?? '',
        onLeaveRoom: (_roomId: string) => { this.leave = false; this.leaveInProgress = true; this.vm.submit('leave') },
        onSelectNewOwners: (_roomId: string) => { this.leave = false },
        onDismiss: () => { this.leave = false } })
    } else if (this.vm.dialog === 'owner') {
      this.confirm($r('app.string.screen_room_change_role_confirm_change_owners_title'),
        $r('app.string.screen_room_change_role_confirm_change_owners_description'), $r('app.string.action_continue'))
    } else if (this.vm.dialog === 'admin') {
      this.confirm($r('app.string.screen_room_change_role_confirm_add_admin_title'),
        $r('app.string.screen_room_change_role_confirm_add_admin_description'), $r('app.string.action_ok'))
    } else if (this.vm.dialog === 'reset') {
      this.confirm($r('app.string.screen_room_roles_and_permissions_reset_confirm_title'),
        $r('app.string.screen_room_roles_and_permissions_reset_confirm_description'), $r('app.string.action_reset'), true)
    } else if (this.vm.dialog === 'block') {
      if (this.vm.blocked) {
        this.confirm($r('app.string.screen_dm_details_unblock_user'),
          $r('app.string.screen_dm_details_unblock_alert_description'),
          $r('app.string.screen_dm_details_unblock_alert_action'), false)
      } else {
        this.confirm($r('app.string.screen_dm_details_block_user'),
          $r('app.string.screen_dm_details_block_alert_description'),
          $r('app.string.screen_dm_details_block_alert_action'), true)
      }
    } else if (this.vm.dialog === 'progress') {
      if (this.leaveInProgress) ElementLeaveRoomProgressDialog()
      else ElementProgressDialog()
    } else if (this.vm.dialog === 'create') {
      ElementProgressDialog({ text: this.str($r('app.string.common_creating_room')) })
    } else if (this.vm.dialog === 'invite') {
      ElementProgressDialog({ content: this.inviteProgress })
    } else if (this.vm.dialog === 'error') {
      ElementErrorDialog({ content: this.str($r('app.string.error_unknown')), onSubmit: () => { this.vm.dialog = '' },
        onDismiss: () => { this.vm.dialog = '' } })
    }
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          ElementTopAppBar({ navigationIcon: () => { this.backButton() }, actions: () => { this.actions() }, titleStr: this.sectionTitle() })
          Scroll() {
            Column() {
              if (this.vm.section) { this.subpage() } else { this.details() }
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        }.width('100%').height('100%')
        this.dialogs()
      }.width('100%').height('100%').bindSheet($$this.demote, this.roleSheet(), { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: elementTheme.canvas() })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load(ctx.pathInfo.param as RoomDetails)
    })
    .onBackPressed(() => {
      if (this.leave) {
        this.leave = false
        return true
      }
      return this.vm.back()
    })
  }
}
