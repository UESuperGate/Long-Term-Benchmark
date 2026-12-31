import { ChooseNewAdminMember, ChooseNewAdminPageViewModel } from './viewmodel/ChooseNewAdminPageViewModel';

@Builder
export function ChooseNewAdminPageBuilder() {
  ChooseNewAdminPage()
}

@ComponentV2
export struct ChooseNewAdminPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: ChooseNewAdminPageViewModel = new ChooseNewAdminPageViewModel();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
          Text($r('app.string.ChooseNewAdminActivity_choose_new_admin')).fontSize(20).layoutWeight(1)
        }.height(56).width('100%').padding({ left: 16, right: 16 })

        Stack({ alignContent: Alignment.BottomEnd }) {
          List() {
            ForEach(this.model.members, (member: ChooseNewAdminMember) => {
              ListItem() {
                Row() {
                  Text(member.name).layoutWeight(1)
                  Checkbox().select(this.model.selectedIds.includes(member.id))
                    .onChange(() => this.model.toggle(member.id))
                }.width('100%').padding(16)
              }
            }, (member: ChooseNewAdminMember) => `${member.id}:${member.name}:${this.model.selectedIds.includes(member.id)}`)
          }.width('100%').height('100%')

          if (this.model.selectedIds.length > 0) {
            // TODO(data-layer): Update selected administrators and leave the group, then process the result.
            Button($r('app.string.ChooseNewAdminActivity_done'))
              .enabled(!this.model.spinning)
              .margin({ right: 16, bottom: 16 })
              .onClick(() => { this.model.spinning = true; })
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
