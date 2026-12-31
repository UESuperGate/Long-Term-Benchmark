import { PostEditorSiteRouteParams } from '../navigation/CommonRouteParams';
import { PostListRow } from './repository/LocalPostsListRepository';
import { PostRsListPageViewModel } from './viewmodel/PostRsListPageViewModel';

@Builder
export function PostRsListPageBuilder() { PostRsListPage() }

@ComponentV2
export struct PostRsListPage {
  @Local private vm: PostRsListPageViewModel = new PostRsListPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder private tab(label: Resource, index: number) {
    Text(label).fontWeight(this.vm.selectedTab === index ? FontWeight.Bold : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 8, bottom: 8 }).onClick(() => { this.vm.selectTab(index); })
  }

  private async openCreate(): Promise<void> {
    const route = await this.vm.resolveCreateEditorRoute();
    const nav: PostEditorSiteRouteParams = { siteLocalId: this.vm.siteIdForNavigation() };
    this.pathStack.pushPathByName(route, nav);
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
                .onChange((value: string) => { this.vm.setSearchQuery(value); })
            } else {
              Text($r('app.string.my_site_btn_blog_posts')).layoutWeight(1).fontSize(20)
              Image($r('app.media.abc_ic_search_api_material')).width(48).height(48).padding(12)
                .onClick(() => { this.vm.startSearch(); })
            }
          }.width('100%').height(56)
          if (!this.vm.searching) {
            Scroll() {
              Row({ space: 8 }) {
                this.tab($r('app.string.post_list_tab_published_posts'), 0)
                this.tab($r('app.string.post_list_tab_drafts'), 1)
                this.tab($r('app.string.post_list_tab_scheduled_posts'), 2)
                this.tab($r('app.string.post_list_tab_trashed_posts'), 3)
              }
            }
            .align(Alignment.TopStart)
            .scrollable(ScrollDirection.Horizontal)
            .width('100%')
          }
          if (this.vm.loading) {
            LoadingProgress().layoutWeight(1)
          } else if (this.vm.rows.length > 0) {
            List() {
              ForEach(this.vm.rows, (row: PostListRow) => {
                ListItem() {
                  Text(row.title).padding(16)
                }
              }, (row: PostListRow) => `${row.localId}:${row.title}:${row.status}`)
            }.layoutWeight(1).width('100%')
          } else {
            Column({ space: 16 }) {
              if (this.vm.searching && this.vm.searchQuery.length >= 2) {
                Text($r('app.string.post_list_search_nothing_found'))
              } else if (!this.vm.searching) {
                if (this.vm.selectedTab === 0) { Text($r('app.string.posts_published_empty')) }
                else if (this.vm.selectedTab === 1) { Text($r('app.string.posts_draft_empty')) }
                else if (this.vm.selectedTab === 2) { Text($r('app.string.posts_scheduled_empty')) }
                else { Text($r('app.string.posts_trashed_empty')) }
              }
              Button($r('app.string.posts_empty_list_button'))
                .onClick(() => { void this.openCreate(); })
            }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        Button($r('app.string.content_list_fab_write')).margin(16)
          .onClick(() => { void this.openCreate(); })
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.white')).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as Record<string, Object>;
      const siteLocalId = typeof params?.siteLocalId === 'number' ? params.siteLocalId as number : 0;
      this.vm.setSiteLocalId(siteLocalId);
      this.vm.reload();
    })
  }
}