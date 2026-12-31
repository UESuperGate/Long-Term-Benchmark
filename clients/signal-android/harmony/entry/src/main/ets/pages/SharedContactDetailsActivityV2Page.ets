interface SharedContactDetailsActivityV2Params {
  contact?: Object;
}

@Builder
export function SharedContactDetailsActivityV2PageBuilder() {
  SharedContactDetailsActivityV2Page()
}

@ComponentV2
export struct SharedContactDetailsActivityV2Page {
  build() {
    NavDestination() {
      Column() {}
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorPrimary'))
    .onReady((context: NavDestinationContext) => {
      const params = context.pathInfo.param as SharedContactDetailsActivityV2Params | undefined;
      if (params === undefined || params.contact === undefined || params.contact === null) {
        context.pathStack.pop();
        return;
      }
      context.pathStack.replacePathByName('SharedContactDetailsPage', { contact: params.contact });
    })
  }
}
