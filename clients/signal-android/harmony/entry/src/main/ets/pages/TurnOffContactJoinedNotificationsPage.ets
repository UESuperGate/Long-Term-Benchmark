interface TurnOffContactJoinedNotificationsParams {
  thread_id?: number;
}

@Builder
export function TurnOffContactJoinedNotificationsPageBuilder() {
  TurnOffContactJoinedNotificationsPage()
}

@ComponentV2
export struct TurnOffContactJoinedNotificationsPage {
  private pathStack: NavPathStack = new NavPathStack();
  private threadId: number = -1;

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Column() {
          Text($r('app.string.TurnOffContactJoinedNotificationsActivity__turn_off_contact_joined_signal'))
            .width('100%')
          Row() {
            Blank()
            Button($r('app.string.AddUsernameScreen__cancel'))
              .onClick(() => { this.pathStack.pop(); })
            Button($r('app.string.LinkDeviceFragment__ok'))
              .onClick(() => {
                // TODO(data-layer): mark threadId read, disable joined-contact notifications,
                // and refresh notifications before dismissing the dialog.
                this.pathStack.pop();
              })
          }.width('100%')
        }
        .width('90%')
        .padding(24)
        .backgroundColor($r('app.color.signal_background_primary'))
        .alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(Color.Transparent)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as TurnOffContactJoinedNotificationsParams;
      if (params) this.threadId = params.thread_id ?? -1;
    })
    .onBackPressed(() => { this.pathStack.pop(); return true; })
  }
}
