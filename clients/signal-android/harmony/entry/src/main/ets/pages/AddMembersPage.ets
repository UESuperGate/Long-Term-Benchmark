import { AddMembersPageViewModel } from './viewmodel/AddMembersPageViewModel';
import { FindByNavParams } from './NavigationParams';

@Builder
export function AddMembersPageBuilder() {
  AddMembersPage()
}

@ComponentV2
export struct AddMembersPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: AddMembersPageViewModel = new AddMembersPageViewModel();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
            Text($r('app.string.AddMembersActivity__add_members')).fontSize(20).layoutWeight(1)
          }.height(56).width('100%').padding({ left: 16, right: 16 })

          TextInput({ text: this.model.query, placeholder: $r('app.string.RecipientSearchBar__search_name_or_number') })
            .margin({ left: 16, right: 16 })
            .onChange((value: string) => this.model.setQuery(value))

          // TODO(data-layer): The shared RecipientPicker supplies contacts, selection limits and existing members.
          Text($r('app.string.FindByActivity__find_by_username'))
            .width('100%').padding(16)
            .onClick(() => {
              const p: FindByNavParams = { mode: 'USERNAME' };
              this.pathStack.pushPathByName('FindByPage', p);
            })
          Text($r('app.string.FindByActivity__find_by_phone_number'))
            .width('100%').padding(16)
            .onClick(() => {
              const p: FindByNavParams = { mode: 'PHONE_NUMBER' };
              this.pathStack.pushPathByName('FindByPage', p);
            })
          Blank()
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)

        // TODO(data-layer): Enable after the shared picker and confirmation dialog are integrated.
        Button($r('app.string.AddMembersActivity__done'))
          .enabled(false)
          .margin({ right: 16, bottom: 16 })
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
