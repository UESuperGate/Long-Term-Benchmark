import { TermsListItem, TermsListPageViewModel, TermsListParams } from './viewmodel/TermsListPageViewModel';

interface TermsDetailNavArgs {
  term_id: number;
  taxonomy_slug: string;
  taxonomy_name: string;
  is_hierarchical: boolean;
}

@Builder
export function TermsListPageBuilder() { TermsListPage() }

@ComponentV2
export struct TermsListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: TermsListPageViewModel = new TermsListPageViewModel();

  private termCountLabel(count: number): string {
    const host = this.getUIContext().getHostContext();
    if (host === undefined) {
      return `Count: ${count}`;
    }
    return host.resourceManager.getStringSync($r('app.string.term_count').id, count);
  }

  private openDetail(item: TermsListItem): void {
    const args: TermsDetailNavArgs = {
      term_id: item.id,
      taxonomy_slug: this.vm.taxonomySlug,
      taxonomy_name: this.vm.taxonomyName,
      is_hierarchical: this.vm.isHierarchical
    };
    this.pathStack.pushPathByName('TermsDetailPage', args);
  }

  @Builder
  sortMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.term_sort_by_name') }).onClick(() => { this.vm.setSortByName(); })
      MenuItem({ content: $r('app.string.term_sort_by_count') }).onClick(() => { this.vm.setSortByCount(); })
      MenuItem({ content: $r('app.string.ascending') }).onClick(() => { this.vm.setAscending(); })
      MenuItem({ content: $r('app.string.descending') }).onClick(() => { this.vm.setDescending(); })
    }
  }

  @Builder
  refreshIndicator() {
    Row() {
      LoadingProgress().width(24).height(24)
    }.width('100%').height(48).justifyContent(FlexAlign.Center)
  }

  @Builder
  listBody() {
    Column() {
      Row({ space: 8 }) {
        TextInput({ placeholder: $r('app.string.search'), text: this.vm.query })
          .layoutWeight(1)
          .onChange((value: string) => { this.vm.onSearchChange(value); })
        if (this.vm.supportsSortMenu()) {
          Text('⇅').fontSize(24).width(48).height(48).textAlign(TextAlign.Center)
            .bindMenu(this.sortMenu)
        }
      }.width('100%').margin({ bottom: 16 })
      if (this.vm.state === 'loading') {
        Column() { LoadingProgress().width(48).height(48) }
          .layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
      } else if (this.vm.state === 'error' || this.vm.state === 'offline' || this.vm.state === 'empty' ||
        this.vm.state === 'emptySearch') {
        Column() {
          if (this.vm.state === 'empty') {
            Image($r('app.media.img_jetpack_empty_state')).margin({ bottom: 16 })
            Text($r('app.string.dataview_default_empty_message')).fontSize(20).textAlign(TextAlign.Center)
          } else if (this.vm.state === 'emptySearch') {
            Image($r('app.media.img_illustration_empty_results_216dp')).margin({ bottom: 16 })
            Text($r('app.string.subscribers_empty_search')).fontSize(20).textAlign(TextAlign.Center)
          } else if (this.vm.state === 'offline') {
            Text($r('app.string.no_network_title')).fontSize(20)
            Text($r('app.string.no_network_message')).fontSize(16).margin({ top: 8 }).textAlign(TextAlign.Center)
          } else {
            Text($r('app.string.subscribers_error_title')).fontSize(20)
            Text($r('app.string.error_generic_network')).fontSize(16).margin({ top: 8 }).textAlign(TextAlign.Center)
          }
        }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center).padding(16)
      } else {
        List({ space: 4 }) {
          ForEach(this.vm.displayItems(), (item: TermsListItem) => {
            ListItem() {
              Column() {
                Text(item.name).fontSize(16).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.termCountLabel(item.count)).fontSize(14).fontColor($r('app.color.gray_50')).margin({ top: 4 })
              }
              .width('100%')
              .padding({
                left: 16 + item.level * 10,
                right: 16,
                top: 12,
                bottom: 12
              })
              .alignItems(HorizontalAlign.Start)
              .onClick(() => { this.openDetail(item); })
            }
          }, (item: TermsListItem) => `${item.id}-${item.name}-${item.count}-${item.level}-${this.vm.query}`)
        }.layoutWeight(1).width('100%').divider({ strokeWidth: 1, color: $r('app.color.gray_10') })
      }
    }.padding(16).layoutWeight(1).width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        Refresh({ refreshing: this.vm.isRefreshing, builder: this.refreshIndicator() }) {
          this.listBody()
        }
        .layoutWeight(1)
        .width('100%')
        .onRefreshing(() => { this.vm.pullToRefresh(); })
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        this.vm.load(ctx.pathInfo.param as TermsListParams);
      })
  }
}