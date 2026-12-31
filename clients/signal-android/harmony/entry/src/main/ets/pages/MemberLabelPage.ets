interface MemberLabelPageParams {
  group_id?: Object;
}

@Builder
export function MemberLabelPageBuilder() {
  MemberLabelPage()
}

@ComponentV2
export struct MemberLabelPage {
  build() {
    NavDestination() {
      Column() {}
        .width('100%')
        .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorPrimary'))
    .onReady((context: NavDestinationContext) => {
      const params = context.pathInfo.param as MemberLabelPageParams | undefined;
      if (params === undefined || params.group_id === undefined || params.group_id === null) {
        context.pathStack.pop();
        return;
      }
      context.pathStack.replacePathByName('MemberLabelPage2', { group_id: params.group_id });
    })
  }
}
