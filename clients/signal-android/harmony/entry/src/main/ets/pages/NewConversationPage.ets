import { AppSettingsShellParams, FindByNavParams } from './NavigationParams';
import { NewConversationPageViewModel } from './viewmodel/NewConversationPageViewModel';

@Builder
export function NewConversationPageBuilder() {
  NewConversationPage();
}

@ComponentV2
export struct NewConversationPage {
  @Local private model: NewConversationPageViewModel = new NewConversationPageViewModel();
  @Local private showMenu: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
          Text($r('app.string.NewConversationActivity__new_message')).layoutWeight(1).fontSize(20)
          Text('⋮').fontSize(24).onClick(() => { this.showMenu = !this.showMenu; })
            .bindMenu([
              { value: $r('app.string.new_conversation_activity__refresh'), action: () => {
                // TODO(data-layer): refresh the contact list.
              } },
              { value: $r('app.string.text_secure_normal__menu_new_group'), action: () => {
                this.pathStack.pushPathByName('CreateGroupPage', null);
              } },
              { value: $r('app.string.text_secure_normal__invite_friends'), action: () => {
                const inviteShell: AppSettingsShellParams = { selected: 'InvitePage' }
                this.pathStack.pushPathByName('AppSettingsShell', inviteShell);
              } }
            ])
        }.width('100%').padding({ left: 16, right: 16 })

        // TODO(data-layer): replace this provisional search with the shared RecipientPicker.
        TextInput({ text: this.model.searchQuery, placeholder: $r('app.string.RecipientSearchBar__search_name_or_number') })
          .onChange((value: string) => this.model.setSearchQuery(value))
          .margin({ left: 16, right: 16 })
        if (this.model.searchQuery.length === 0) {
          Column() {
            Text($r('app.string.text_secure_normal__menu_new_group'))
              .width('100%').padding(16)
              .onClick(() => this.pathStack.pushPathByName('CreateGroupPage', null))
            Text($r('app.string.ContactSelectionListFragment__find_by_username'))
              .width('100%').padding(16)
              .onClick(() => {
                const p: FindByNavParams = { mode: 'USERNAME' }
                this.pathStack.pushPathByName('FindByPage', p)
              })
            Text($r('app.string.ContactSelectionListFragment__find_by_phone_number'))
              .width('100%').padding(16)
              .onClick(() => {
                const p: FindByNavParams = { mode: 'PHONE_NUMBER' }
                this.pathStack.pushPathByName('FindByPage', p)
              })
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
        // TODO(data-layer): contacts, groups, recent recipients, context actions and lookup states.
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
