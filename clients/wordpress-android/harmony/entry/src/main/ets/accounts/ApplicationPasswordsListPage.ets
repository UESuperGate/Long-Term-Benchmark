@Builder
export function ApplicationPasswordsListPageBuilder() { ApplicationPasswordsListPage() }

@ComponentV2
export struct ApplicationPasswordsListPage {
  private pathStack: NavPathStack = new NavPathStack();
  private started: boolean = false;

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => { this.pathStack.pop() })
          Text($r('app.string.application_password_info_title')).fontSize(22).margin({ left: 24 })
        }.height(64).width('100%').padding({ left: 16, right: 16 })
        // The list route is opened automatically below; its owner renders data and states.
      }.height('100%').width('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true)
      .backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        if (!this.started) {
          this.started = true;
          this.pathStack.pushPathByName('ApplicationPasswordsListPage2', null);
        }
      })
  }
}
