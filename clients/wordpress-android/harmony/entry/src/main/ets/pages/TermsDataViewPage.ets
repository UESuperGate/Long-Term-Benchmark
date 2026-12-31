interface TermsPageParams {
  taxonomy_slug?: string;
  taxonomy_name?: string;
  is_hierarchical?: boolean;
}

@Builder
export function TermsDataViewPageBuilder() { TermsDataViewPage() }

@ComponentV2
export struct TermsDataViewPage {
  private pathStack: NavPathStack = new NavPathStack();
  private started: boolean = false;
  @Local title: string = '';

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => { this.pathStack.pop() })
          Text(this.title).fontSize(22).margin({ left: 24 }).layoutWeight(1)
          Text('+').fontSize(30).onClick(() => { this.pathStack.pushPathByName('TermsCreatePage', null) })
        }.height(64).width('100%').padding({ left: 16, right: 16 })
      }.height('100%').width('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const args = ctx.pathInfo.param as TermsPageParams;
        if (!args || args.taxonomy_slug === undefined || args.taxonomy_slug === null) {
          this.pathStack.pop();
        } else if (!this.started) {
          this.started = true;
          this.title = args.taxonomy_name ?? args.taxonomy_slug;
          this.pathStack.pushPathByName('TermsListPage', args);
        }
      })
  }
}
