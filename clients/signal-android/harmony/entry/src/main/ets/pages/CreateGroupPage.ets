import { CreateGroupPageViewModel } from './viewmodel/CreateGroupPageViewModel';
import { AddGroupDetailsNavParams, FindByNavParams } from './NavigationParams';

@Builder
export function CreateGroupPageBuilder() {
  CreateGroupPage()
}

@ComponentV2
export struct CreateGroupPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: CreateGroupPageViewModel = new CreateGroupPageViewModel();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
            Text($r('app.string.CreateGroupActivity__select_members')).fontSize(20).layoutWeight(1)
          }.height(56).width('100%').padding({ left: 16, right: 16 })

          TextInput({ text: this.model.query, placeholder: $r('app.string.RecipientSearchBar__search_name_or_number') })
            .margin({ left: 16, right: 16 })
            .onChange((value: string) => this.model.setQuery(value))

          // TODO(data-layer): RecipientPicker must supply contacts and selection state.
          Column() {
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
          }.width('100%').alignItems(HorizontalAlign.Start)
          Blank()
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)

        // TODO(data-layer): Resolve selected recipients before advancing.
        Button($r('app.string.CreateGroupActivity__skip'))
          .margin({ right: 16, bottom: 16 })
          .onClick(() => {
            const p: AddGroupDetailsNavParams = { recipientIds: [] };
            this.pathStack.pushPathByName('AddGroupDetailsPage', p);
          })
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
