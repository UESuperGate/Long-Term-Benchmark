import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { AddPeopleUser, AddPeoplePageParams } from './model/AddPeoplePage/InvitableUser'
import { AddPeoplePageViewModel } from './viewmodel/AddPeoplePageViewModel'
import { InvitePeopleConfirmModalDialog } from './components/InvitePeopleConfirmModalDialog/InvitePeopleConfirmModalDialog'

@Builder
export function AddPeoplePageBuilder() { AddPeoplePage() }

@ComponentV2
export struct AddPeoplePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: AddPeoplePageViewModel = new AddPeoplePageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private finishRoomFlow(): void {
    if (this.vm.roomId) this.pathStack.replacePathByName('MessagesPage', { roomId: this.vm.roomId })
    else this.pathStack.pop()
  }
  private async submit(confirmed: boolean = false): Promise<void> {
    await this.vm.finish(confirmed)
    if (this.vm.sendFinished && !this.vm.sendError) this.finishRoomFlow()
  }
  @Builder
  private skipAction() {
    Button($r('app.string.action_skip'), { type: ButtonType.Normal })
      .backgroundColor(Color.Transparent).fontColor($r('app.color.compound_text_action_primary'))
      .onClick(() => this.finishRoomFlow())
  }
  @Builder
  private selectedUsers() {
    if (this.vm.selected.length > 0) {
      Scroll() {
        Row({ space: 16 }) {
          ForEach(this.vm.selected, (user: AddPeopleUser) => {
            Column({ space: 4 }) {
              ElementAvatar({ avatarData: { id: user.userId, name: user.displayName ?? user.userId,
                url: user.avatarUrl, size: 40 } })
              Text(user.displayName ?? user.userId).fontSize(12).maxLines(1)
                .fontColor($r('app.color.compound_text_primary'))
            }.width(72).onClick(() => this.vm.toggle(user))
          }, (user: AddPeopleUser) => [user.userId, user.displayName ?? '', user.avatarUrl ?? ''].join(':'))
        }.padding(16)
      }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.TopStart)
    }
  }
  @Builder
  private personRow(user: AddPeopleUser) {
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
      Checkbox({ name: user.userId, group: 'add-people' })
        .select(this.vm.has(user.userId) || !!user.isAlreadyInvited || !!user.isAlreadyJoined)
        .enabled(!user.isAlreadyInvited && !user.isAlreadyJoined)
        .onChange(() => this.vm.toggle(user))
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .onClick(() => this.vm.toggle(user))
  }
  @Builder
  private content() {
    TextInput({ placeholder: this.str($r('app.string.common_search_for_someone')), text: this.vm.query })
      .width('100%').height(48).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
      .onFocus(() => { this.vm.searchActive = true })
      .onChange((value: string) => this.vm.setQuery(value))
    if (this.vm.query) Button('×').onClick(() => this.vm.setQuery(''))
    this.selectedUsers()
    if (this.vm.searchActive) {
      if (this.vm.searchLoading) {
        LoadingProgress().width(24).height(24).alignSelf(ItemAlign.Center)
      } else if (this.vm.query.length > 0) {
        Text($r('app.string.common_search_results')).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
          .padding({ left: 16, right: 16, top: 12, bottom: 8 })
        List() {
          ForEach(this.vm.searchResults, (user: AddPeopleUser) => {
            ListItem() { this.personRow(user) }
          }, (user: AddPeopleUser) => [user.userId, user.displayName ?? '', user.avatarUrl ?? '',
            String(user.isAlreadyJoined), String(user.isAlreadyInvited), String(this.vm.has(user.userId))].join(':'))
        }.width('100%').layoutWeight(1)
        if (!this.vm.searchLoading && this.vm.searchResults.length === 0) Text('No results').padding(16)
      }
    } else if (this.vm.suggestions.length > 0) {
      Text($r('app.string.common_suggestions')).fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.compound_text_primary'))
        .padding({ left: 16, right: 16, top: 12, bottom: 8 })
      List() {
        ForEach(this.vm.suggestions, (user: AddPeopleUser) => {
          ListItem() { this.personRow(user) }
        }, (user: AddPeopleUser) => [user.userId, user.displayName ?? '', user.avatarUrl ?? '',
          String(user.isAlreadyJoined), String(user.isAlreadyInvited), String(this.vm.has(user.userId))].join(':'))
      }.width('100%').layoutWeight(1)
    }
  }
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({
            titleStr: this.str($r('app.string.screen_create_room_add_people_title')),
            actions: () => { this.skipAction() }
          })
          Column({ space: 16 }) {
            this.content()
            if (this.vm.roomState === 'failure') Text('Room not found')
              .fontSize(16).fontColor($r('app.color.compound_text_secondary')).padding(16)
          }.width('100%').layoutWeight(1).alignItems(HorizontalAlign.Start)
          Button($r('app.string.action_finish')).width('100%').enabled(this.vm.canInvite())
            .margin({ bottom: 16 }).onClick(() => this.submit())
        }.width('100%').height('100%')
        if (this.vm.sending) {
          ElementProgressDialog({ text: this.str($r('app.string.screen_room_details_invite_people_preparing')) })
        }
        if (this.vm.showUnknownConfirm) {
          InvitePeopleConfirmModalDialog({ users: this.vm.unknownUsers(),
            onDismiss: () => { this.vm.showUnknownConfirm = false },
            onRemove: () => this.vm.removeUnknown(),
            onInvite: () => this.submit(true) })
        }
        if (this.vm.sendError) ElementErrorDialog({ content: this.vm.sendError,
          onSubmit: () => { this.vm.sendError = ''; if (this.vm.sendFinished) this.finishRoomFlow() },
          onDismiss: () => { this.vm.sendError = ''; if (this.vm.sendFinished) this.finishRoomFlow() } })
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as AddPeoplePageParams)
        this.vm.refresh()
      })
      .onBackPressed(() => { if (this.vm.showUnknownConfirm) { this.vm.showUnknownConfirm = false; return true }
        if (this.vm.searchActive) { this.vm.closeSearch(); return true }; return false })
      .onDisAppear(() => this.vm.stop())
  }
}
