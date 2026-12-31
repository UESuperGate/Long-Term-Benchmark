import { CptHierarchicalPostListPageViewModel } from './viewmodel/CptHierarchicalPostListPageViewModel';
import { CptHierarchicalPostItem, CptHierarchicalPostListParams } from './model/CptHierarchicalPostListPage/CptHierarchicalPostItem';

@Builder
export function CptHierarchicalPostListPageBuilder() {
  CptHierarchicalPostListPage()
}

@ComponentV2
export struct CptHierarchicalPostListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: CptHierarchicalPostListPageViewModel = new CptHierarchicalPostListPageViewModel();

  build() {
    NavDestination() {
      Column() {
        // CptHierarchicalPostListScreen.kt:42-55 TopAppBar with back icon and type label.
        Row() {
          Image($r('app.media.ic_arrow_back_filled'))
            .width(24)
            .height(24)
            .accessibilityText($r('app.string.cpt_back'))
            .accessibilityDescription($r('app.string.cpt_back'))
            .onClick(() => this.pathStack.pop())
          Text(this.vm.postTypeLabel)
            .fontSize(22)
            .fontColor($r('app.color.cpt_on_surface'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        List() {
          ForEach(this.vm.posts, (post: CptHierarchicalPostItem) => {
            ListItem() {
              Column() {
                Row() {
                  if (post.indent > 0) {
                    // CptHierarchicalPostListScreen.kt:33,84-85: 16dp per tree level.
                    Blank().width(16 * post.indent)
                  }
                  Column() {
                    Text(post.title)
                      .fontSize(16)
                      .fontColor($r('app.color.cpt_on_surface'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(post.status)
                      .fontSize(11)
                      .fontColor($r('app.color.cpt_primary'))
                      .margin({ top: 4 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .padding({ left: 16, right: 16, top: 12, bottom: 12 })
                .onClick(() => this.vm.onPostClick(post))
                Divider()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }, (post: CptHierarchicalPostItem) => `${post.id}:${post.title}:${post.status}:${post.indent}`)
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
      const params = ctx.pathInfo.param as CptHierarchicalPostListParams;
      this.vm.configure(params ?? {});
    })
  }
}
