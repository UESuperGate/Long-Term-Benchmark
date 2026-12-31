import { CptPostTypesPageViewModel } from './viewmodel/CptPostTypesPageViewModel';
import { CptPostTypeItem, CptPostTypesParams, CptPostListParams } from './model/CptPostTypesPage/CptPostTypeModels';

@Builder
export function CptPostTypesPageBuilder() {
  CptPostTypesPage()
}

@ComponentV2
export struct CptPostTypesPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: CptPostTypesPageViewModel = new CptPostTypesPageViewModel();

  private openPostType(item: CptPostTypeItem): void {
    const site = this.vm.navigationSite();
    // CptPostTypesViewModel.kt:54-65 ignores taps when SITE was not supplied.
    if (site === undefined) {
      return;
    }
    const params: CptPostListParams = {
      SITE: site,
      postTypeSlug: item.slug,
      postTypeLabel: item.slug === 'post' ? 'Posts' : 'Pages'
    };
    // CptPostTypesActivity.kt:46-65 branches on hierarchical before startActivity.
    this.pathStack.pushPathByName(item.hierarchical ? 'CptHierarchicalPostListPage' : 'CptFlatPostListPage', params);
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button($r('app.string.cpt_back'))
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.cpt_post_types_screen_title'))
            .fontSize(20)
            .fontColor($r('app.color.black'))
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        List() {
          // FOREACH-KEY: CPT slug stable for post type list
          ForEach(this.vm.postTypes, (item: CptPostTypeItem) => {
            ListItem() {
              Column() {
                Text(item.label)
                  .fontSize(16)
                  .fontColor($r('app.color.black'))
                Divider()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding({ left: 16, right: 16, top: 16, bottom: 16 })
              .onClick(() => this.openPostType(item))
            }
          }, (item: CptPostTypeItem) => item.slug)
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as CptPostTypesParams;
      this.vm.setSite(params?.SITE);
    })
  }
}
