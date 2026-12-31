import { CptFlatPostListPageViewModel } from './viewmodel/CptFlatPostListPageViewModel';
import { CptPostListItem, CptFlatPostListParams } from './model/CptFlatPostListPage/CptPostListItem';

@Builder
export function CptFlatPostListPageBuilder() {
  CptFlatPostListPage()
}

@ComponentV2
export struct CptFlatPostListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: CptFlatPostListPageViewModel = new CptFlatPostListPageViewModel();

  build() {
    NavDestination() {
      Column() {
        // CptFlatPostListScreen.kt:36-49 TopAppBar with back arrow and dynamic type label.
        Row() {
          Button($r('app.string.cpt_back'))
            .onClick(() => this.pathStack.pop())
          Text(this.vm.postTypeLabel)
            .fontSize(20)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .alignItems(VerticalAlign.Center)

        List() {
          ForEach(this.vm.posts, (post: CptPostListItem) => {
            ListItem() {
              Column() {
                Text(post.title)
                  .fontSize(16)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(post.excerpt)
                  .fontSize(14)
                  .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 4 })
                Text(post.status)
                  .fontSize(11)
                  .fontColor($r('app.color.cpt_primary'))
                  .margin({ top: 4 })
                Divider()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .onClick(() => this.vm.onPostClick(post))
            }
          }, (post: CptPostListItem) => `${post.id}:${post.title}:${post.excerpt}:${post.status}`)
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.cpt_surface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as CptFlatPostListParams;
      this.vm.configure(params ?? {});
    })
  }
}
