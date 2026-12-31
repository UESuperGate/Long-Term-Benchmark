import { CategoriesListItem, CategoriesListPageViewModel, CategoriesListParams } from './viewmodel/CategoriesListPageViewModel';
import { CategoryDetailRouteParams } from '../navigation/CommonRouteParams';

@Builder
export function CategoriesListPageBuilder() { CategoriesListPage() }

@ComponentV2
export struct CategoriesListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: CategoriesListPageViewModel = new CategoriesListPageViewModel();

  private openCategory(categoryId: number | null): void {
    const siteId = this.vm.site?.localId ?? 0;
    const detailParams: CategoryDetailRouteParams = { categoryDetailId: categoryId, siteId };
    this.pathStack.pushPathByName('CategoryDetailPage', detailParams);
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => this.pathStack.pop())
          Text($r('app.string.categories')).fontSize(20).margin({ left: 24 }).layoutWeight(1)
        }.height(56).width('100%').padding({ left: 16, right: 16 })
        Stack({ alignContent: Alignment.BottomEnd }) {
          if (this.vm.state === 'loading') {
            Column() { LoadingProgress().width(36).height(36) }
              .width('100%').height('100%').justifyContent(FlexAlign.Center)
          } else if (this.vm.state === 'offline' || this.vm.state === 'error') {
            Column({ space: 12 }) {
              Text(this.vm.state === 'offline' ? $r('app.string.site_settings_categories_no_network_title') : $r('app.string.site_settings_categories_request_failed_title'))
              Text(this.vm.state === 'offline' ? $r('app.string.site_settings_categories_no_network_subtitle') : $r('app.string.site_settings_categories_request_failed_subtitle'))
                .textAlign(TextAlign.Center)
              Button(this.vm.state === 'offline' ? $r('app.string.retry') : $r('app.string.button_retry')).onClick(() => this.vm.retry())
            }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding(16)
          } else {
            List() {
              ForEach(this.vm.items, (item: CategoriesListItem) => {
                ListItem() {
                  Text(item.name).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontSize(16).width('100%').padding({ left: 16 + 16 * item.level, right: 32, top: 12, bottom: 12 })
                    .onClick(() => this.openCategory(item.categoryId))
                }
              }, (item: CategoriesListItem) => `${item.categoryId}-${item.name}-${item.level}`)
            }.width('100%').height('100%').divider({ strokeWidth: 1, color: $r('app.color.gray_10') })
            Button() { Image($r('app.media.ic_plus_white_24dp')).width(24).height(24) }
              .width(56).height(56).borderRadius(28).backgroundColor($r('app.color.primary'))
              .margin({ right: 16, bottom: 16 }).accessibilityText($r('app.string.fab_add_category_desc'))
              .accessibilityDescription($r('app.string.fab_add_category_desc'))
              .onClick(() => this.openCategory(null))
          }
        }.layoutWeight(1).width('100%')
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        this.vm.start(ctx.pathInfo.param as CategoriesListParams);
      })
  }
}
