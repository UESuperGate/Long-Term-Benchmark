@Builder
export function UnifiedCommentsEditPageBuilder() { UnifiedCommentsEditPage() }

@ComponentV2
export struct UnifiedCommentsEditPage {
  private pathStack: NavPathStack = new NavPathStack();
  private opened: boolean = false;

  build() {
    NavDestination() {
      // Android activity is a full-size fragment container.
      Column().width('100%').height('100%')
    }.hideTitleBar(true)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        if (!this.opened) {
          this.opened = true;
          const routeParam = ctx.pathInfo.param as Object;
          this.pathStack.pushPathByName('UnifiedCommentsEditPage2', routeParam, (info: PopInfo) => {
            this.pathStack.pop(info.result);
          });
        }
      })
  }
}
