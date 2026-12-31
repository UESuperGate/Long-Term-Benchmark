interface ContactShareParameters {
  recipient_id?: string;
  source?: string;
}

@Builder
export function ContactSharePageBuilder() {
  ContactSharePage()
}

@ComponentV2
export struct ContactSharePage {
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {}.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as ContactShareParameters;
      if (!params || !params.recipient_id) {
        this.pathStack.pop();
        return;
      }
      const target = params.source ? 'SharePage2' : 'SelectContactPage';
      this.pathStack.pushPathByName(target, params, (info: PopInfo) => {
        // The child supplies the shared contacts result when the user sends.
        if (info.result) {
          this.pathStack.pop(info.result);
        } else {
          this.pathStack.pop();
        }
      });
    })
  }
}
