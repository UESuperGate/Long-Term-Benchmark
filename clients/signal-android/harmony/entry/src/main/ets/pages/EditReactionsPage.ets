interface EditReactionsParams {
  arg_dark?: boolean;
}

@Builder
export function EditReactionsPageBuilder() {
  EditReactionsPage()
}

@ComponentV2
export struct EditReactionsPage {
  build() {
    NavDestination() {
      Column() {}
        .width('100%')
        .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorPrimary'))
    .onReady((context: NavDestinationContext) => {
      const params = context.pathInfo.param as EditReactionsParams | undefined;
      context.pathStack.replacePathByName('EditReactionsPage2', { arg_dark: params?.arg_dark === true });
    })
  }
}
