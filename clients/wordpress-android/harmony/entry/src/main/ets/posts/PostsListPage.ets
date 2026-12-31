import { PostsListPageViewModel } from './viewmodel/PostsListPageViewModel';
import { EmptyRouteParams } from '../navigation/CommonRouteParams';

@Builder
export function PostsListPageBuilder() { PostsListPage() }

@ComponentV2
export struct PostsListPage {
  @Local private vm: PostsListPageViewModel = new PostsListPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder private postTab(label: Resource, index: number) {
    Column() {
      Text(label).fontWeight(this.vm.selectedTab === index ? FontWeight.Bold : FontWeight.Normal)
        .layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.vm.selectTab(index))
      if (this.vm.selectedTab === index) { Divider().strokeWidth(2).color($r('app.color.colorPrimary')) }
    }.height(48).padding({ left: 12, right: 12 })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Image($r('app.media.abc_ic_ab_back_material')).width(48).height(48).padding(12)
              .onClick(() => { if (this.vm.searching) { this.vm.stopSearch(); } else { this.pathStack.pop(); } })
            if (this.vm.searching) {
              TextInput({ text: this.vm.searchQuery }).layoutWeight(1)
                .onChange((value: string) => this.vm.setSearchQuery(value))
            } else {
              Text($r('app.string.my_site_btn_blog_posts')).layoutWeight(1).fontSize(20)
              Image($r('app.media.abc_ic_search_api_material')).width(48).height(48).padding(12)
                .onClick(() => this.vm.startSearch())
            }
          }.width('100%').height(56)
          if (!this.vm.searching) {
            Scroll() {
              Row() {
                this.postTab($r('app.string.post_list_tab_published_posts'), 0)
                this.postTab($r('app.string.post_list_tab_drafts'), 1)
                this.postTab($r('app.string.post_list_tab_scheduled_posts'), 2)
                this.postTab($r('app.string.post_list_tab_trashed_posts'), 3)
              }
            }.scrollable(ScrollDirection.Horizontal).width('100%').height(48).align(Alignment.Start)
          }
          if (this.vm.loading) {
            Column() { LoadingProgress() }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else {
            // TODO(data-layer): Replace with shared ActionableEmptyView and source-specific empty states.
            Column({ space: 16 }) {
              Text($r('app.string.posts_empty_list')).textAlign(TextAlign.Center)
              Button($r('app.string.posts_empty_list_button')).onClick(() => {
                const editParams: EmptyRouteParams = {};
                this.pathStack.pushPathByName('EditPostPage', editParams);
              })
            }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        Button() {
          Image($r('app.media.ic_plus_white_24dp')).width(24).height(24)
        }.width(56).height(56).borderRadius(28).margin(16)
          .accessibilityText($r('app.string.fab_create_desc'))
          .accessibilityDescription($r('app.string.fab_create_desc'))
          .onClick(() => {
            const editParams: EmptyRouteParams = {};
            this.pathStack.pushPathByName('EditPostPage', editParams);
          })
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as Record<string, Object>;
      const siteLocalId = typeof params?.siteLocalId === 'number' ? params.siteLocalId as number : 0;
      this.vm.setSiteLocalId(siteLocalId);
      this.vm.reload();
    })
  }
}
