import { RouteArgs } from './model/RouteArgs'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementRedIndicatorAtom } from '../components/RedIndicatorAtom/RedIndicatorAtom'
import { ElementDisplayNameWithStatus } from '../components/DisplayNameWithStatus/DisplayNameWithStatus'
import { ElementUnreadIndicatorAtom } from '../components/UnreadIndicatorAtom/UnreadIndicatorAtom'
import { ElementInviteButtonsRowMolecule } from '../components/InviteButtonsRowMolecule/InviteButtonsRowMolecule'
import { ElementPlaceholderAtom } from '../components/PlaceholderAtom/PlaceholderAtom'
import { ElementAnnouncement } from '../components/Announcement/Announcement'
import { ElementButton } from '../components/Button/Button'
import { ElementSpaceRoomItemView } from '../components/SpaceRoomItemView/SpaceRoomItemView'
import { ElementSearchBar } from '../components/SearchBar/SearchBar'
import { ElementHorizontalDivider } from '../components/HorizontalDivider/HorizontalDivider'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementAlertDialogContent } from '../components/AlertDialogContent/AlertDialogContent'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementHomeShell, HomeTabs } from '../components/HomeShell/HomeShell'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { HomePageViewModel } from './viewmodel/HomePageViewModel'
import { HomeRoom } from './model/HomePage/HomeRoom'
import { SpaceRoom } from '../components/SpaceRoomItemView/SpaceRoomItemViewModels'
import { ElementLeaveRoomConfirmationDialog } from './components/LeaveRoomConfirmationDialog/LeaveRoomConfirmationDialog'
import { ConfirmationDialog4 } from './components/ConfirmationDialog4/ConfirmationDialog4'

interface HomeSnapshot {
  account?: string
  rooms?: HomeRoom[]
  spaces?: SpaceRoom[]
}

@Builder
export function HomePageBuilder() {
  HomePage()
}

@ComponentV2
export struct HomePage {
  private pathStack: NavPathStack = new NavPathStack()
  private tabs: HomeTabs = new HomeTabs()
  private vm: HomePageViewModel = new HomePageViewModel()
  private chatsScroller: Scroller = new Scroller()
  private spacesScroller: Scroller = new Scroller()
  private resultsScroller: Scroller = new Scroller()
  private lastOpen: number = 0
  @Local sheet: string = ''
  @Local spaceQuery: string = ''
  // OVERLAY: LeaveRoomConfirmationDialog
  @Local leaveVisible: boolean = false
  // OVERLAY: ConfirmationDialog4
  @Local networkVisible: boolean = false

  private label(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private open(name: string, param?: Object): void {
    if (Date.now() - this.lastOpen < 300) return
    this.lastOpen = Date.now()
    this.pathStack.pushPathByName(name, param)
  }

  private roomClick(room: HomeRoom): void {
    if (this.vm.search && this.vm.globalSearch) {
      this.vm.history = [room].concat(this.vm.history.filter((item: HomeRoom) => item.id !== room.id))
    }
    if (room.type === 'Invite' || room.type === 'Knocked') {
      this.open('JoinRoomPage', { roomId: room.id } as RouteArgs)
    } else {
      this.open('LoadingRoomPage', { roomId: room.id, eventId: this.vm.messages ? room.eventId : undefined } as RouteArgs)
    }
  }

  @LocalBuilder
  account() {
    Stack({ alignContent: Alignment.TopEnd }) {
      ElementAvatar({ avatarData: { id: this.vm.account, size: 32 }, contentDescription: this.label($r('app.string.common_settings')) })
      if (this.vm.showIndicator) { ElementRedIndicatorAtom() }
    }.padding(8).onClick(() => this.open('SettingsPage'))
  }

  @LocalBuilder
  actions() {
    if (this.tabs.selected === 0) {
      Image($r('app.media.ic_compound_search')).width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
        .accessibilityText($r('app.string.action_search')).accessibilityDescription($r('app.string.action_search')).onClick(() => { this.vm.search = true })
      if (this.vm.spaces.length) {
        Image($r('app.media.ic_compound_filter')).width(48).height(48).padding(12).supportSvg2(true)
          .backgroundColor(this.vm.selectedSpace ? $r('app.color.compound_bg_action_primary_rest') : Color.Transparent).borderRadius(24)
          .colorFilter(tintFilter(this.vm.selectedSpace ? $r('app.color.compound_icon_on_solid_primary') : $r('app.color.compound_icon_primary')))
          .accessibilityText($r('app.string.screen_roomlist_your_spaces')).accessibilityDescription($r('app.string.screen_roomlist_your_spaces')).onClick(() => {
            if (this.vm.selectedSpace) { this.vm.selectedSpace = '' } else {
              // OVERLAY: ModalBottomSheet
              this.spaceQuery = ''
              this.sheet = 'spaces'
            }
          })
      }
    }
  }

  @LocalBuilder
  filters() {
    Scroll() {
      Row({ space: 8 }) {
        if (this.vm.selected.length) {
          Image($r('app.media.ic_compound_close')).width(32).height(32).padding(4).borderRadius(16).supportSvg2(true)
            .backgroundColor($r('app.color.compound_bg_action_primary_rest')).colorFilter(tintFilter($r('app.color.compound_icon_on_solid_primary')))
            .accessibilityText($r('app.string.screen_roomlist_clear_filters')).accessibilityDescription($r('app.string.screen_roomlist_clear_filters')).onClick(() => { this.vm.selected = [] })
        }
        ForEach(this.vm.filters(), (n: number) => {
          Text(this.vm.labels[n]).fontSize(14).height(32).borderRadius(16).padding({ left: 16, right: 16 })
            .border({ radius: 16, width: 1, color: $r('app.color.compound_border_interactive_secondary') })
            .backgroundColor(this.vm.selected.includes(n) ? $r('app.color.compound_bg_action_primary_rest') : $r('app.color.compound_bg_canvas_default'))
            .fontColor(this.vm.selected.includes(n) ? $r('app.color.compound_text_on_solid_primary') : $r('app.color.compound_text_primary'))
            .onClick(() => this.vm.toggle(n))
        }, (n: number) => n + ':' + this.vm.selected.includes(n))
      }.padding({ left: 16, right: 16 })
    }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).align(Alignment.Start).width('100%').margin({ bottom: 16 })
  }

  @LocalBuilder
  row(room: HomeRoom) {
    Row({ space: 16 }) {
      ElementAvatar({ avatarData: { id: room.id, name: room.name, size: 48, url: room.url }, hideImage: room.type === 'Invite' })
      Column({ space: 4 }) {
        Row() {
          ElementDisplayNameWithStatus({ name: room.name, style: { size: 16, weight: room.unread ? FontWeight.Bold : FontWeight.Medium } }).layoutWeight(1)
          if (room.time) { Text(room.time).fontSize(12).fontColor($r('app.color.compound_text_secondary')) }
        }.width('100%')
        Row({ space: 4 }) {
          Text(room.tombstoned ? $r('app.string.screen_roomlist_tombstoned_room_description') : room.message).fontColor($r('app.color.compound_text_secondary'))
            .fontSize(14).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          if (room.ongoing) { Image($r('app.media.ic_compound_video_call_solid')).width(16).height(16) }
          if (room.muted) { Image($r('app.media.ic_compound_notifications_off_solid')).width(16).height(16) }
          if (room.mentioned) { Image($r('app.media.ic_compound_mention')).width(16).height(16) }
          if (room.unread) { ElementUnreadIndicatorAtom({ count: room.unread, contentPadding: { left: 6, right: 6 } }) }
        }.width('100%')
        if (room.type === 'Invite') {
          if (room.sender && !room.direct) { Text(room.sender).fontSize(14).fontColor($r('app.color.compound_text_secondary')) }
          ElementInviteButtonsRowMolecule({
            onAcceptClick: () => {
              this.vm.current = room
              this.vm.update('accept')
              this.roomClick(room)
            },
            onDeclineClick: () => { this.vm.current = room; this.sheet = 'decline' }
          }).margin({ top: 12 })
        } else if (room.type === 'Knocked') {
          Text($r('app.string.screen_roomlist_knock_event_sent_description')).fontColor($r('app.color.compound_text_secondary')).fontSize(14)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').constraintSize({ minHeight: 84 }).padding({ left: 16, right: 16, top: 11, bottom: 11 })
    .gesture(GestureGroup(GestureMode.Exclusive,
      LongPressGesture().onAction(() => {
        if (room.type !== 'Invite' && room.type !== 'Knocked') { this.vm.current = room; this.sheet = 'context' }
      }),
      TapGesture().onAction(() => this.roomClick(room))))
  }

  @LocalBuilder
  skeleton() {
    Row({ space: 20 }) {
      ElementPlaceholderAtom({ uiWidth: 48, uiHeight: 48 })
      Column() {
        Row({ space: 7 }) {
          ElementPlaceholderAtom({ uiWidth: 40, uiHeight: 7 })
          ElementPlaceholderAtom({ uiWidth: 45, uiHeight: 7 })
          Blank()
          ElementPlaceholderAtom({ uiWidth: 22, uiHeight: 4 })
        }.height(22).width('100%')
        Row({ space: 6 }) {
          ElementPlaceholderAtom({ uiWidth: 70, uiHeight: 6 })
          ElementPlaceholderAtom({ uiWidth: 70, uiHeight: 6 })
        }.height(25)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.padding({ left: 16, right: 20 }).width('100%').height(84)
  }

  @LocalBuilder
  banner() {
    if (this.vm.banner >= 0) {
      ElementAnnouncement({ title: this.label(this.vm.titles[this.vm.banner]), description: this.label(this.vm.descriptions[this.vm.banner]),
        action: this.vm.banner === 0 ? $r('app.string.banner_set_up_recovery_submit') : this.vm.banner === 3 ? $r('app.string.banner_battery_optimization_submit_android') :
          this.vm.banner === 4 ? $r('app.string.action_ok') : $r('app.string.action_continue'),
        onDismiss: () => { this.vm.banner = -1 }, onAction: () => {
          if (this.vm.banner < 2) { this.open('SecureBackupPage', { mode: this.vm.banner === 0 ? 'SetUpRecovery' : 'EnterRecoveryKey' } as RouteArgs) }
          this.vm.banner = -1
        } }).margin(16)
    }
  }

  @LocalBuilder
  empty() {
    Column() {
      Text(this.vm.selected.length === 0 ? $r('app.string.screen_roomlist_empty_title') : this.vm.selected.length === 1 ?
        this.vm.empty[this.vm.selected[0]] : $r('app.string.screen_roomlist_filter_mixed_empty_state_title'))
        .fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary')).textAlign(TextAlign.Center)
      if (!this.vm.selected.length || this.vm.selected.length > 1 || this.vm.selected[0] === 3) {
        Text(!this.vm.selected.length ? $r('app.string.screen_roomlist_empty_message') : this.vm.selected.length > 1 ?
          $r('app.string.screen_roomlist_filter_mixed_empty_state_subtitle') : $r('app.string.screen_roomlist_filter_favourites_empty_state_subtitle'))
          .fontSize(16).fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center).margin({ top: 16 })
      }
      if (!this.vm.selected.length) {
        ElementButton({ text: $r('app.string.action_start_chat'), leadingIcon: $r('app.media.ic_compound_compose'), uiOnClick: () => this.open('StartChatPage') }).margin({ top: 32 })
      }
    }.padding({ left: 60, right: 60 }).justifyContent(FlexAlign.Center).width('100%').height('100%')
  }

  @LocalBuilder
  rooms() {
    List({ scroller: this.vm.search ? this.resultsScroller : this.chatsScroller }) {
      if (!this.vm.search && this.vm.banner >= 0) { ListItem() { this.banner() } }
      if (this.vm.loading) {
        ForEach([0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15], (index: number) => {
          ListItem() { this.skeleton() }
        })
      } else {
        ForEach(this.vm.visible(), (item: HomeRoom) => {
          ListItem() { this.row(item) }
        }, (item: HomeRoom) => JSON.stringify(item))
      }
    }.divider({ strokeWidth: 1, color: $r('app.color.compound_separator_secondary') }).contentEndOffset(96).width('100%').layoutWeight(1)
  }

  @LocalBuilder
  chats() {
    Column() {
      if (this.vm.rooms.length && !this.vm.loading) { this.filters() }
      if (this.vm.loading || this.vm.visible().length) {
        this.rooms()
      } else {
        Stack({ alignContent: Alignment.TopStart }) {
          this.empty()
          this.banner()
        }.layoutWeight(1).width('100%')
      }
    }.width('100%').height('100%')
  }

  @LocalBuilder
  spaces() {
    if (this.vm.spaces.length) {
      List({ scroller: this.spacesScroller }) {
        ListItem() { Text($r('app.string.screen_space_list_title')).fontWeight(FontWeight.Bold).fontSize(24).padding(24) }
        ForEach(this.vm.spaces, (space: SpaceRoom) => {
          ListItem() {
            ElementSpaceRoomItemView({ spaceRoom: space, showUnreadIndicator: space.state === 'INVITED',
              hideAvatars: space.state === 'INVITED', uiOnClick: () => this.open('LoadingRoomPage', { roomId: space.roomId } as RouteArgs) })
          }
        }, (space: SpaceRoom) => JSON.stringify(space))
      }.width('100%').height('100%').divider({ strokeWidth: 1, color: $r('app.color.compound_separator_secondary') }).contentEndOffset(96)
    } else {
      Column({ space: 16 }) {
        Image($r('app.media.ic_compound_space_solid')).width(40).height(40).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
        Text($r('app.string.screen_space_list_empty_state_title')).fontSize(24).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
          .fontColor($r('app.color.compound_text_primary')).padding({ left: 20, right: 20 })
        Blank()
        ElementButton({ text: $r('app.string.action_create_space'), fullWidth: true, uiOnClick: () => this.open('CreateSpacePage') })
        if (this.vm.canExplore) { ElementButton({ text: $r('app.string.action_explore_public_spaces'), variant: 'Text' }) }
      }.width('100%').height('100%').padding({ left: 20, right: 20, top: 32, bottom: 112 })
    }
  }

  @LocalBuilder
  search() {
    Column() {
      ElementSearchBar({ active: true, queryState: this.vm.query, onQueryChange: (s: string) => { this.vm.query = s },
        onActiveChange: () => this.vm.closeSearch() })
      ElementHorizontalDivider()
      if (this.vm.globalSearch) {
        Row() {
          ElementButton({ text: $r('app.string.search_section_chats'), variant: this.vm.messages ? 'Text' : 'Filled', uiOnClick: () => { this.vm.messages = false } })
          ElementButton({ text: $r('app.string.search_section_messages'), variant: this.vm.messages ? 'Filled' : 'Text', uiOnClick: () => { this.vm.messages = true } })
        }.padding(8)
        if (!this.vm.query && this.vm.history.length) { Text($r('app.string.screen_search_recent_searches_section_title')).fontColor($r('app.color.compound_text_primary')) }
        if (!this.vm.visible().length) {
          ElementIconTitleSubtitleMolecule({ iconStyle: $r('app.media.ic_compound_search'), title: this.label(this.vm.query ? $r('app.string.search_no_results_title') : $r('app.string.start_searching_title')),
            subTitle: this.label(this.vm.query ? $r('app.string.search_no_results_subtitle') : $r('app.string.start_searching_subtitle')) }).padding(40)
        }
      }
      this.rooms()
    }.width('100%').height('100%').backgroundColor(elementTheme.canvas())
  }

  @LocalBuilder
  sheetBody() {
    Column({ space: 8 }) {
      if (this.sheet === 'spaces') {
        Text($r('app.string.screen_roomlist_your_spaces')).fontSize(20).fontWeight(FontWeight.Bold)
        Search({ value: this.spaceQuery, placeholder: $r('app.string.action_search') }).onChange((s: string) => { this.spaceQuery = s })
        ForEach(this.vm.spaces.filter((s: SpaceRoom) => s.displayName.toLowerCase().includes(this.spaceQuery.toLowerCase())), (room: SpaceRoom) => {
          ElementSpaceRoomItemView({ spaceRoom: room, uiOnClick: () => {
            this.vm.selectSpace(room)
            this.sheet = ''
          } })
        }, (room: SpaceRoom) => JSON.stringify(room))
      } else if (this.sheet === 'decline') {
        Text($r('app.string.screen_invites_decline_chat_title')).fontSize(20).fontWeight(FontWeight.Bold)
        Text($r('app.string.screen_invites_decline_chat_message', this.vm.current?.name ?? '')).fontColor($r('app.color.compound_text_secondary'))
        ElementButton({ text: $r('app.string.action_decline'), destructive: true, fullWidth: true, uiOnClick: () => { this.vm.update('remove'); this.sheet = '' } })
        ElementButton({ text: $r('app.string.action_decline_and_block'), variant: 'Outlined', fullWidth: true, uiOnClick: () => {
          this.sheet = ''
          this.vm.dialog = 'block'
        } })
        ElementButton({ text: $r('app.string.action_cancel'), variant: 'Text', uiOnClick: () => { this.sheet = '' } })
      } else {
        Text(this.vm.current?.name ?? $r('app.string.common_no_room_name')).fontWeight(FontWeight.Bold)
        ElementListItem({ leadingContent: this.vm.current?.unread ? $r('app.media.ic_compound_mark_as_read') : $r('app.media.ic_compound_mark_as_unread'),
          uiOnClick: () => { this.vm.update('mark'); this.sheet = '' } }) {
          Text(this.vm.current?.unread ? $r('app.string.action_mark_as_read') : $r('app.string.screen_roomlist_mark_as_unread'))
        }
        ElementListItem({ leadingContent: this.vm.current?.favorite ? $r('app.media.ic_compound_favourite_solid') : $r('app.media.ic_compound_favourite'),
          uiOnClick: () => { this.vm.update('favorite'); this.sheet = '' } }) {
          Text(this.vm.current?.favorite ? $r('app.string.common_favourited') : $r('app.string.common_favourite'))
        }
        ElementListItem({ leadingContent: $r('app.media.ic_compound_settings'), uiOnClick: () => {
          this.sheet = ''
          this.open('RoomDetailsPage', { roomId: this.vm.current?.id } as RouteArgs)
        } }) { Text($r('app.string.common_settings')) }
        if (this.vm.canReport) {
          ElementListItem({ leadingContent: $r('app.media.ic_compound_chat_problem'), uiOnClick: () => {
            this.sheet = ''
            this.open('BugReportPage', { roomId: this.vm.current?.id } as RouteArgs)
          } }) { Text($r('app.string.action_report_room')) }
        }
        ElementListItem({ leadingContent: $r('app.media.ic_compound_leave'), uiOnClick: () => {
          this.sheet = ''
          this.leaveVisible = true
        } }) { Text($r('app.string.action_leave_room')).fontColor($r('app.color.compound_text_critical_primary')) }
      }
    }.padding(this.sheet === 'context' || this.sheet === 'spaces' ? 0 : 16).width('100%')
  }

  @LocalBuilder
  ignore() {
    Row() {
      Checkbox().select(this.vm.ignoredPusher).onChange((checked: boolean) => { this.vm.ignoredPusher = checked })
      Text($r('app.string.common_do_not_show_this_again')).fontSize(14)
    }
  }

  @LocalBuilder
  dialogs() {
    if (this.leaveVisible) {
      ElementLeaveRoomConfirmationDialog({ kind: 'generic', roomId: this.vm.current?.id ?? '',
        onLeaveRoom: (_roomId: string) => { this.vm.update('remove'); this.leaveVisible = false },
        onSelectNewOwners: (_roomId: string) => { this.leaveVisible = false },
        onDismiss: () => { this.leaveVisible = false } })
    } else if (this.networkVisible) {
      ConfirmationDialog4({ mode: 'rationale', applicationName: this.label($r('app.string.app_name')),
        onSubmit: () => { this.networkVisible = false }, onDismiss: () => { this.networkVisible = false } })
    } else if (this.vm.dialog === 'crash' || this.vm.dialog === 'shake') {
      ElementConfirmationDialog({ title: this.label($r('app.string.common_report_a_problem')),
        content: this.vm.dialog === 'shake' ? this.label($r('app.string.rageshake_detection_dialog_content')) :
          this.label($r('app.string.crash_detection_dialog_content')).replace('%1$s', this.label($r('app.string.app_name'))),
        submitText: this.label($r('app.string.action_yes')), cancelText: this.label($r('app.string.action_no')),
        thirdButtonText: this.vm.dialog === 'shake' ? this.label($r('app.string.action_disable')) : undefined,
        onSubmitClick: () => { this.vm.dialog = ''; this.open('BugReportPage') },
        onDismiss: () => { this.vm.dialog = '' }, onThirdButtonClick: () => { this.vm.dialog = '' } })
    } else if (this.vm.dialog === 'push') {
      Stack() {
        Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color')).onClick(() => { this.vm.dialog = '' })
        ElementAlertDialogContent({ content: this.label($r('app.string.common_error_registering_pusher_android')).replace('%1$s', this.label($r('app.string.error_unknown'))),
          subtitle: this.ignore, cancelText: this.label($r('app.string.common_settings')), onSubmitClick: () => { this.vm.dialog = '' },
          onCancelClick: () => { this.vm.dialog = ''; this.open('NotificationTroubleshootPage') } })
      }.width('100%').height('100%')
    } else if (this.vm.dialog === 'sync') {
      ElementErrorDialog({ content: this.label($r('app.string.banner_migrate_to_native_sliding_sync_app_force_logout_title')).replace('%1$s', this.label($r('app.string.app_name'))),
        submitText: this.label($r('app.string.banner_migrate_to_native_sliding_sync_action')), canDismiss: false,
        onSubmit: () => { this.vm.dialog = ''; this.pathStack.clear() } })
    } else if (this.vm.dialog === 'progress') {
      ElementProgressDialog({ dismissOutside: true, onDismissRequest: () => { this.vm.dialog = '' } })
    } else if (this.vm.dialog === 'block') {
      ElementConfirmationDialog({ content: this.vm.current?.name, submitText: this.label($r('app.string.action_decline_and_block')),
        onSubmitClick: () => { this.vm.update('remove'); this.vm.dialog = '' }, onDismiss: () => { this.vm.dialog = '' } })
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.vm.search) {
          this.search()
        } else {
          Column() {
            ElementTopAppBar({ titleStr: this.tabs.selected === 1 ? '' :
              this.vm.selectedSpaceName() || this.label($r('app.string.screen_home_tab_chats')), titleStyle: { size: this.vm.selectedSpace ? 18 : 28, weight: this.vm.selectedSpace ? FontWeight.Medium : FontWeight.Bold }, navigationIcon: this.account, actions: this.actions })
            ElementHomeShell({ tabs: this.tabs, chats: this.chats, spaces: this.spaces,
              onCreate: (index: number) => this.open(index === 0 ? 'StartChatPage' : 'CreateSpacePage'),
              onReselect: (index: number) => {
                if (index === 0 && (this.vm.loading || this.vm.visible().length)) this.chatsScroller.scrollEdge(Edge.Top)
                if (index === 1 && this.vm.spaces.length) this.spacesScroller.scrollEdge(Edge.Top)
              } }).layoutWeight(1)
          }.width('100%').height('100%')
        }
        this.dialogs()
      }.width('100%').height('100%')
      .bindSheet(this.sheet.length > 0, this.sheetBody, { showClose: false, backgroundColor: elementTheme.canvas(), height: SheetSize.FIT_CONTENT, onDisappear: () => { this.sheet = '' } })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const snapshot = ctx.pathInfo.param as HomeSnapshot | undefined
      if (snapshot?.account) this.vm.account = snapshot.account
      this.vm.applyRooms(snapshot?.rooms ?? [])
      this.vm.applySpaces(snapshot?.spaces ?? [])
    })
    .onShown(() => {
      if (this.vm.incomingVerification) {
        this.vm.incomingVerification = false
        this.open('IncomingVerificationPage')
      }
      this.networkVisible = this.vm.localNetwork
    })
    .onBackPressed(() => {
      if (this.leaveVisible) { this.leaveVisible = false; return true }
      if (this.networkVisible) { this.networkVisible = false; return true }
      if (this.vm.dialog) {
        if (this.vm.dialog !== 'sync') this.vm.dialog = ''
        return true
      }
      if (this.vm.search) { this.vm.closeSearch(); return true }
      if (this.tabs.back()) return true
      if (this.vm.selectedSpace) { this.vm.selectedSpace = ''; return true }
      return false
    })
  }
}
