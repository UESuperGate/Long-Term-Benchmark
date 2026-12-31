import { AddToGroupsPageViewModel } from './viewmodel/AddToGroupsPageViewModel';

interface AddToGroupsParams {
  recipient_id?: string;
  selection_limits?: Object;
  preselected_groups?: string[];
}

@Builder
export function AddToGroupsPageBuilder() {
  AddToGroupsPage()
}

@ComponentV2
export struct AddToGroupsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: AddToGroupsPageViewModel = new AddToGroupsPageViewModel();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
            if (this.model.multiSelect) {
              Text($r('app.string.AddToGroupActivity_add_to_groups')).fontSize(20).layoutWeight(1)
            } else {
              Text($r('app.string.AddToGroupActivity_add_to_a_group')).fontSize(20).layoutWeight(1)
            }
          }.height(56).width('100%').padding({ left: 16, right: 16 })

          TextInput({ text: this.model.query, placeholder: $r('app.string.AddToGroupActivity_search') })
            .margin({ left: 16, right: 16 })
            .onChange((value: string) => this.model.setQuery(value))

          // TODO(data-layer): RecipientPicker supplies active groups, existing memberships and selection.
          Blank()
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)

        if (this.model.multiSelect) {
          Button($r('app.string.AddMembersActivity__done'))
            .enabled(this.model.selectedCount > 0)
            .margin({ right: 16, bottom: 16 })
            .onClick(() => {
              // UNWIRED: AddToGroupsViewModel.kt:130 — Android multi-group addition is not yet supported.
            })
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as AddToGroupsParams | undefined;
      this.model.multiSelect = params?.selection_limits !== undefined && params?.selection_limits !== null;
    })
  }
}
