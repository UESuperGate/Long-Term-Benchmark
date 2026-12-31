import { CommonGroup, GroupsInCommonPageViewModel } from './viewmodel/GroupsInCommonPageViewModel';

interface GroupsInCommonParams {
  recipient_id?: string;
}

@Builder
export function GroupsInCommonPageBuilder() {
  GroupsInCommonPage()
}

@ComponentV2
export struct GroupsInCommonPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: GroupsInCommonPageViewModel = new GroupsInCommonPageViewModel();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28)
            .accessibilityText($r('app.string.DefaultTopAppBar__navigate_up_content_description'))
            .accessibilityDescription($r('app.string.DefaultTopAppBar__navigate_up_content_description'))
            .onClick(() => this.pathStack.pop())
          Text($r('app.plural.GroupsInCommon__n_groups_in_common_title', this.model.groups.length, this.model.groups.length))
            .fontSize(22).layoutWeight(1)
        }.height(64).width('100%').padding({ left: 16, right: 16 })

        List() {
          ForEach(this.model.groups, (group: CommonGroup) => {
            ListItem() {
              Row() {
                // TODO(data-layer): Replace with the shared recipient AvatarImage once available.
                Circle().width(40).height(40).fill($r('app.color.signal_colorPrimary')).margin({ right: 16 })
                Text(group.name).fontSize(16).layoutWeight(1)
              }
              .width('100%').justifyContent(FlexAlign.Start).padding({ left: 24, right: 24, top: 12, bottom: 12 })
              .onClick(() => {
                if (this.model.selectGroup(group)) {
                  // UNWIRED: GroupsInCommonActivity.kt:76 — conversation host integration is pending.
                }
              })
            }
          }, (group: CommonGroup) => `${group.id}:${group.name}`)
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as GroupsInCommonParams;
      this.model.recipientId = params?.recipient_id ?? '';
    })
  }
}
