import { RouteArgs } from './model/RouteArgs'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementMatrixUserRow } from '../components/MatrixUserRow/MatrixUserRow'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementTextFieldDialog } from '../components/TextFieldDialog/TextFieldDialog'
import { ElementAsyncIndicator } from '../components/AsyncIndicator/AsyncIndicator'
import { ElementAsyncFailure } from '../components/AsyncFailure/AsyncFailure'
import { tintFilter } from '../components/IconTint'
import { elementTheme } from '../components/ElementTheme'
import { Member, MemberListInput } from './model/RoomMemberListPage/Member'
import { RoomMemberListPageViewModel } from './viewmodel/RoomMemberListPageViewModel'

@Builder
export function RoomMemberListPageBuilder() {
  RoomMemberListPage()
}

@ComponentV2
export struct RoomMemberListPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: RoomMemberListPageViewModel = new RoomMemberListPageViewModel()
  @Local focused: boolean = false

  private label(res: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(res.id)
  }

  private formatted(res: Resource, value: string): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(res.id, value)
  }

  @Builder
  back() {
    ElementBackButton({ uiOnClick: () => { this.pathStack.pop() } })
  }

  @Builder
  invite() {
    if (this.vm.input.canInvite) {
      Text($r('app.string.action_invite')).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.compound_text_action_accent')).padding(12)
        .onClick(() => { this.pathStack.pushPathByName('InvitePeoplePage', { roomId: this.vm.input.roomId } as RouteArgs) })
    }
  }

  @Builder
  searchField() {
    Row() {
      TextInput({ text: this.vm.query, placeholder: $r('app.string.common_search_for_someone') })
        .layoutWeight(1).height(48).padding({ left: 16, right: 16 }).backgroundColor(Color.Transparent)
        .fontSize(16).fontColor($r('app.color.compound_text_primary'))
        .placeholderColor($r('app.color.compound_text_secondary'))
        .caretColor($r('app.color.compound_text_action_accent'))
        .onFocus(() => { this.focused = true }).onBlur(() => { this.focused = false })
        .onChange((value: string) => { this.vm.query = value })
      Image(this.vm.query ? $r('app.media.ic_compound_close') : $r('app.media.ic_compound_search'))
        .width(48).height(48).padding(12).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
        .enabled(this.vm.query.length > 0).onClick(() => { this.vm.query = '' })
    }.width('calc(100% - 32vp)').backgroundColor($r('app.color.compound_bg_subtle_secondary'))
    .border({ width: 1, color: this.focused ? $r('app.color.compound_border_focused') :
      $r('app.color.compound_border_interactive_secondary') }).borderRadius(99).margin({ bottom: 16 })
  }

  @Builder
  segment(banned: boolean, title: Resource) {
    Text(title).fontSize(14).fontWeight(FontWeight.Medium).height(40).layoutWeight(1).textAlign(TextAlign.Center)
      .fontColor(this.vm.banned === banned ? $r('app.color.compound_text_on_solid_primary') :
        $r('app.color.compound_text_primary'))
      .backgroundColor(this.vm.banned === banned ? $r('app.color.compound_bg_action_primary_rest') :
        elementTheme.canvas()).onClick(() => { this.vm.banned = banned })
  }

  @Builder
  badges(member: Member) {
    Row({ space: 4 }) {
      if (member.identity === 'verified') {
        Image($r('app.media.ic_compound_verified')).width(20).height(20).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_success_primary')))
          .accessibilityText($r('app.string.common_verified'))
      } else if (member.identity === 'violation') {
        Image($r('app.media.ic_compound_error_solid')).width(20).height(20).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_critical_primary')))
          .accessibilityText($r('app.string.crypto_identity_change_profile_pin_violation', member.displayName ?? member.userId))
      }
      if (member.role) {
        Text(member.role).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }
      if (member.inCall) {
        Image($r('app.media.ic_compound_video_call_solid')).width(20).height(20).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_success_primary')))
          .accessibilityText($r('app.string.action_video_call'))
      }
    }
  }

  private groupTitle(section: string, count: number): Resource {
    if (section === 'banned') { return $r('app.plural.screen_room_member_list_banned_header_title', count, count) }
    if (section === 'invited') { return $r('app.plural.screen_room_member_list_pending_header_title', count, count) }
    return $r('app.plural.screen_room_member_list_header_title', count, count)
  }

  @Builder
  group(section: string) {
    if (this.vm.filter(section).length > 0) {
      ListItem() {
        Text(this.groupTitle(section, this.vm.filter(section).length)).width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .fontWeight(FontWeight.Medium).fontSize(16)
          .fontColor(section === 'banned' ? $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_primary'))
      }
      ForEach(this.vm.filter(section), (member: Member) => {
        ListItem() {
          ElementMatrixUserRow({ matrixUser: member, avatarSize: 36, trailingContent: () => { this.badges(member) } })
        }.padding({ left: 16, right: 16, top: 12, bottom: 12 }).onClick(() => { this.vm.select(member) })
      }, (member: Member) => JSON.stringify(member))
    }
  }

  @Builder
  memberList() {
    List() {
      if (this.vm.failure) {
        ListItem() {
          Text(this.label($r('app.string.error_unknown')) + '\n\n' + this.vm.failure)
            .fontColor($r('app.color.compound_text_critical_primary')).textAlign(TextAlign.Center).width('100%')
            .padding({ top: 32, bottom: 32, left: 16, right: 16 })
        }
      } else if (!this.vm.loading && this.vm.empty()) {
        ListItem() {
          ElementIconTitleSubtitleMolecule({
            title: this.formatted($r('app.string.screen_room_member_list_empty_search_title'), this.vm.query),
            subTitle: this.label($r('app.string.screen_room_member_list_empty_search_subtitle')),
            iconStyle: $r('app.media.ic_compound_search')
          })
        }.padding({ top: 32, bottom: 32, left: 16, right: 16 })
      } else if (this.vm.banned) {
        this.group('banned')
      } else {
        this.group('invited')
        this.group('joined')
      }
    }.width('100%').layoutWeight(1)
  }

  @Builder
  actionRow(action: string, title: Resource, icon: Resource) {
    ElementListItem({
      uiEnabled: action === 'profile' || this.vm.canModerate(),
      leadingContent: icon,
      style: action === 'profile' ? 'Default' : 'Destructive',
      uiOnClick: () => {
        if (action === 'profile') {
          this.vm.sheet = false
          this.pathStack.pushPathByName('UserProfilePage', { userId: this.vm.selected?.userId, roomId: this.vm.input.roomId } as RouteArgs)
        } else {
          this.vm.confirm(action)
        }
      }
    }) {
      Text(title).fontSize(16).fontColor(action === 'profile' ? $r('app.color.compound_text_primary') :
        $r('app.color.compound_text_critical_primary'))
    }
  }

  @Builder
  actions() {
    Scroll() {
      Column() {
        ElementAvatar({ avatarData: { id: this.vm.selected?.userId ?? '', name: this.vm.selected?.displayName,
          url: this.vm.selected?.avatarUrl, size: 96 } }).margin({ bottom: 24 })
          .enabled(!!this.vm.selected?.avatarUrl)
          .onClick(() => {
            this.vm.sheet = false
            this.pathStack.pushPathByName('MediaViewerPage', { url: this.vm.selected?.avatarUrl,
              name: this.vm.selected?.displayName ?? this.vm.selected?.userId } as RouteArgs)
          })
        Text(this.vm.selected?.displayName || this.vm.selected?.userId || '').fontSize(24).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.compound_text_primary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ left: 16, right: 16, bottom: 12 })
        if (this.vm.selected?.rawStatus) {
          Text((this.vm.selected?.rawStatus?.emoji ?? '') + ' ' + (this.vm.selected?.rawStatus?.text ?? ''))
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_secondary'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).padding({ left: 16, right: 16, bottom: 12 })
        }
        if (this.vm.selected?.displayName && this.vm.selected?.displayName !== this.vm.selected?.userId) {
          Text(this.vm.selected?.userId ?? '').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).padding({ left: 16, right: 16 })
        }
        Row().height(32)
        this.actionRow('profile', $r('app.string.screen_bottom_sheet_manage_room_member_member_user_info'),
          $r('app.media.ic_compound_user_profile'))
        if (this.vm.selected?.section === 'banned') {
          if (this.vm.input.canBan) {
            this.actionRow('unban', $r('app.string.screen_bottom_sheet_manage_room_member_unban'), $r('app.media.ic_compound_restart'))
          }
        } else {
          if (this.vm.input.canKick) {
            this.actionRow('kick', $r('app.string.screen_bottom_sheet_manage_room_member_remove'), $r('app.media.ic_compound_close'))
          }
          if (this.vm.input.canBan) {
            this.actionRow('ban', $r('app.string.screen_bottom_sheet_manage_room_member_ban'), $r('app.media.ic_compound_block'))
          }
        }
      }.width('100%').padding({ top: 16, bottom: 16 })
    }.align(Alignment.TopStart)
  }

  @Builder
  confirmation(title: Resource, content: Resource, submit: Resource) {
    ElementTextFieldDialog({
      title: this.label(title), content: this.label(content), submitText: this.label(submit),
      placeholder: this.label($r('app.string.common_reason')), destructiveSubmit: true, minLines: 2, value: '',
      onSubmit: (reason: string) => { this.vm.submit(reason) },
      onDismissRequest: () => { this.vm.action = '' }
    })
  }

  @Builder
  moderation() {
    if (this.vm.action === 'kick') {
      this.confirmation($r('app.string.screen_bottom_sheet_manage_room_member_kick_member_confirmation_title'),
        $r('app.string.screen_bottom_sheet_manage_room_member_kick_member_confirmation_description'),
        $r('app.string.screen_bottom_sheet_manage_room_member_kick_member_confirmation_action'))
    }
    if (this.vm.action === 'ban') {
      this.confirmation($r('app.string.screen_bottom_sheet_manage_room_member_ban_member_confirmation_title'),
        $r('app.string.screen_bottom_sheet_manage_room_member_ban_member_confirmation_description'),
        $r('app.string.screen_bottom_sheet_manage_room_member_ban_member_confirmation_action'))
    }
    if (this.vm.action === 'unban') {
      this.confirmation($r('app.string.screen_bottom_sheet_manage_room_member_unban_member_confirmation_title'),
        $r('app.string.screen_bottom_sheet_manage_room_member_unban_member_confirmation_description'),
        $r('app.string.screen_bottom_sheet_manage_room_member_unban_member_confirmation_action'))
    }
    if (this.vm.progress === 'failure') {
      ElementAsyncFailure({ throwable: new Error(this.label($r('app.string.common_failed'))) })
    } else if (this.vm.progress !== '') {
      ElementAsyncIndicator({ text: this.formatted(this.vm.progress === 'kick' ?
        $r('app.string.screen_bottom_sheet_manage_room_member_removing_user') : this.vm.progress === 'ban' ?
        $r('app.string.screen_bottom_sheet_manage_room_member_banning_user') :
        $r('app.string.screen_bottom_sheet_manage_room_member_unbanning_user'),
        this.vm.selected?.displayName ?? this.vm.selected?.userId ?? '') }).backgroundColor(elementTheme.canvas())
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Column() {
          ElementTopAppBar({ titleStr: this.label($r('app.string.common_people')),
            navigationIcon: () => { this.back() }, actions: () => { this.invite() } })
          this.searchField()
          if (this.vm.showSections()) {
            Row() {
              this.segment(false, $r('app.string.screen_room_member_list_mode_members'))
              this.segment(true, $r('app.string.screen_room_member_list_mode_banned'))
            }.width('calc(100% - 32vp)').border({ width: 1, color: $r('app.color.compound_bg_action_primary_rest') })
            .borderRadius(20).clip(true).margin({ bottom: 16 }).transition(TransitionEffect.OPACITY)
          }
          if (this.vm.loading) {
            Progress({ value: 35, total: 100, type: ProgressType.Linear }).width('100%').height(4)
              .style({ strokeWidth: 4, enableScanEffect: true }).color($r('app.color.compound_bg_action_primary_rest'))
          }
          this.memberList()
        }.width('100%').height('100%')
        this.moderation()
      }.width('100%').height('100%')
      .bindSheet(this.vm.sheet, this.actions(), {
        height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: elementTheme.canvas(),
        onDisappear: () => { this.vm.sheet = false }
      })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onBackPressed(() => {
      if (this.vm.action === '') { return false }
      this.vm.action = ''
      return true
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load(ctx.pathInfo.param as MemberListInput)
    })
  }
}
