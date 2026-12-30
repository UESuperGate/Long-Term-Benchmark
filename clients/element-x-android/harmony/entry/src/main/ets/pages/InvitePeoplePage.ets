import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { InvitableUser, InvitePeoplePageParams } from './model/InvitePeoplePage/InvitableUser'
import { InvitePeoplePageViewModel } from './viewmodel/InvitePeoplePageViewModel'
import { InvitePeopleConfirmModalDialog } from './components/InvitePeopleConfirmModalDialog/InvitePeopleConfirmModalDialog'

@Builder
export function InvitePeoplePageBuilder() { InvitePeoplePage() }

@ComponentV2
export struct InvitePeoplePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: InvitePeoplePageViewModel = new InvitePeoplePageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private back(): void {
    if (this.vm.showUnknownConfirm) { this.vm.showUnknownConfirm = false; return }
    if (this.vm.isSearchActive) {
      this.vm.closeSearch()
    } else {
      this.pathStack.pop()
    }
  }
  private complete(): void {
    if (this.vm.createdRoomId) this.pathStack.replacePathByName('MessagesPage',
      { roomId: this.vm.createdRoomId, clearBackStack: true })
    else this.pathStack.pop()
  }
  private async submit(confirmed: boolean = false): Promise<void> {
    await this.vm.submit(confirmed)
    if (this.vm.sendFinished && !this.vm.sendError) this.complete()
  }
  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.back() }) }
  @Builder
  private inviteButton() {
    Button($r('app.string.action_invite'), { type: ButtonType.Normal })
      .enabled(this.vm.canInvite()).backgroundColor(Color.Transparent)
      .fontColor($r('app.color.compound_text_action_primary'))
      .onClick(() => this.submit())
  }
  @Builder
  private searchBar() {
    TextInput({ placeholder: this.str($r('app.string.common_search_for_someone')), text: this.vm.query })
      .width('100%').height(48).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
      .onChange((value: string) => this.vm.setQuery(value))
      .onFocus(() => { this.vm.isSearchActive = true })
    if (this.vm.query) Button('×').onClick(() => this.vm.setQuery(''))
  }
  @Builder
  private selectedUsers() {
    if (this.vm.selectedUsers.length > 0) {
      Scroll() {
        Row({ space: 16 }) {
          ForEach(this.vm.selectedUsers, (user: InvitableUser) => {
            Column({ space: 4 }) {
              ElementAvatar({ avatarData: { id: user.userId, name: user.displayName ?? user.userId,
                url: user.avatarUrl, size: 40 } })
              Text(user.displayName ?? user.userId).fontSize(12)
                .fontColor($r('app.color.compound_text_primary')).maxLines(1)
            }.width(72).onClick(() => this.vm.toggleUser(user))
          }, (user: InvitableUser) => [user.userId, user.displayName ?? '', user.avatarUrl ?? ''].join(':'))
        }.padding(16)
      }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.TopStart)
    }
  }
  @Builder
  private userRow(user: InvitableUser) {
    Row({ space: 12 }) {
      ElementAvatar({ avatarData: { id: user.userId, name: user.displayName ?? user.userId,
        url: user.avatarUrl, size: 40 } })
      Column({ space: 4 }) {
        Text(user.displayName ?? user.userId).fontSize(16)
          .fontColor($r('app.color.compound_text_primary')).maxLines(1)
        Text(user.isAlreadyJoined ? $r('app.string.screen_invite_users_already_a_member') :
          user.isAlreadyInvited ? $r('app.string.screen_invite_users_already_invited') : user.userId)
          .fontSize(14).fontColor($r('app.color.compound_text_secondary')).maxLines(1)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Checkbox({ name: user.userId, group: 'invite' })
        .select(this.vm.selected(user) || !!user.isAlreadyJoined || !!user.isAlreadyInvited)
        .enabled(!user.isAlreadyJoined && !user.isAlreadyInvited)
        .onChange(() => this.vm.toggleUser(user))
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .onClick(() => this.vm.toggleUser(user))
  }
  @Builder
  private userList() {
    if (this.vm.isSearchActive) {
      this.selectedUsers()
      if (this.vm.showSearchLoader) {
        LoadingProgress().width(24).height(24).alignSelf(ItemAlign.Center)
      } else if (this.vm.query.length > 0) {
        Text($r('app.string.common_search_results')).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
          .padding({ left: 16, right: 16, top: 12, bottom: 8 })
        List() {
          ForEach(this.vm.searchResults, (user: InvitableUser) => {
            ListItem() { this.userRow(user) }
          }, (user: InvitableUser) => [user.userId, user.displayName ?? '', user.avatarUrl ?? '',
            String(user.isAlreadyJoined), String(user.isAlreadyInvited), String(this.vm.selected(user))].join(':'))
        }.width('100%').layoutWeight(1)
        if (!this.vm.showSearchLoader && this.vm.searchResults.length === 0) Text('No results').padding(16)
      }
    } else {
      this.selectedUsers()
      if (this.vm.suggestions.length > 0) {
        Text($r('app.string.common_suggestions')).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
          .padding({ left: 16, right: 16, top: 12, bottom: 8 })
        List() {
          ForEach(this.vm.suggestions, (user: InvitableUser) => {
            ListItem() { this.userRow(user) }
          }, (user: InvitableUser) => [user.userId, user.displayName ?? '', user.avatarUrl ?? '',
            String(user.isAlreadyJoined), String(user.isAlreadyInvited), String(this.vm.selected(user))].join(':'))
        }.width('100%').layoutWeight(1)
      }
    }
  }
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column({ space: 16 }) {
          ElementTopAppBar({
            titleStr: this.str($r('app.string.screen_room_details_invite_people_title')),
            navigationIcon: () => { this.backButton() },
            actions: () => { this.inviteButton() }
          })
          this.searchBar()
          this.userList()
          if (this.vm.roomState === 'failure') Text('Room not found')
            .fontSize(16).fontColor($r('app.color.compound_text_secondary')).padding(16)
        }.width('100%').height('100%')
        if (this.vm.sending) {
          // HIT-TEST: blocks-input: Android InviteProgressDialog prevents interaction while invitations are sent.
          Stack({ alignContent: Alignment.Center }) {
            Column({ space: 16 }) {
              LoadingProgress().width(32).height(32)
              Text($r('app.string.screen_room_details_invite_people_preparing'))
                .fontSize(18).fontColor($r('app.color.compound_text_primary'))
              Text($r('app.string.screen_room_details_invite_people_dont_close'))
                .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }.padding(24).backgroundColor($r('app.color.compound_bg_canvas_default'))
          }.width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
        }
        if (this.vm.showUnknownConfirm) {
          InvitePeopleConfirmModalDialog({ users: this.vm.unknownUsers(),
            onDismiss: () => { this.vm.showUnknownConfirm = false },
            onRemove: () => this.vm.removeUnknown(),
            onInvite: () => this.submit(true) })
        }
        if (this.vm.sendError) ElementErrorDialog({ content: this.vm.sendError,
          onSubmit: () => { this.vm.sendError = ''; if (this.vm.sendFinished) this.complete() },
          onDismiss: () => { this.vm.sendError = ''; if (this.vm.sendFinished) this.complete() } })
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as InvitePeoplePageParams)
        this.vm.refresh()
      })
      .onBackPressed(() => { if (this.vm.showUnknownConfirm || this.vm.isSearchActive) { this.back(); return true }; return false })
      .onDisAppear(() => this.vm.stop())
  }
}
