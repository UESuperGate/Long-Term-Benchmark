import { ReaderPostListPageViewModel, ReaderPostListParams } from './viewmodel/ReaderPostListPageViewModel'
import { ReaderPostListContent } from '../reader/ReaderDiscoverTabsPage'
import { ReaderDiscoverPost } from '../reader/viewmodel/ReaderDiscoverTabsPageViewModel'
import { PostBlogRouteParams, ReaderPostListRouteParams } from '../navigation/CommonRouteParams'

@Builder
export function ReaderPostListPageBuilder() { ReaderPostListPage() }

@ComponentV2
export struct ReaderPostListPage {
  @Local private vm: ReaderPostListPageViewModel = new ReaderPostListPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private shareSite(): void {
    // TODO(data-layer): Resolve ReaderBlogTable by siteId and invoke a system share chooser.
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.reader_toast_err_share_intent') })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.abc_ic_ab_back_material')).width(48).height(48).padding(12)
            .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
            .onClick(() => this.pathStack.pop())
          if (this.vm.title.length > 0) {
            Text(this.vm.title).fontSize(20).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          } else {
            Blank().layoutWeight(1)
          }
          if (this.vm.listType === 'BLOG_PREVIEW') {
            Image($r('app.media.ic_share_white_24dp')).width(48).height(48).padding(12)
              .accessibilityText($r('app.string.share_link')).accessibilityDescription($r('app.string.share_link'))
              .onClick(() => this.shareSite())
          }
        }.width('100%').height(56)
        ReaderPostListContent({
          posts: this.vm.posts,
          state: this.vm.state,
          onOpenPost: (post: ReaderDiscoverPost) => {
            const pagerParams: PostBlogRouteParams = { postId: post.id, blogId: post.blogId };
            this.pathStack.pushPathByName('ReaderPostPagerPage', pagerParams);
          },
          onOpenBlog: (post: ReaderDiscoverPost) => {
            const listParams: ReaderPostListRouteParams = { post_list_type: 'BLOG_PREVIEW', blog_id: post.blogId };
            this.pathStack.pushPathByName('ReaderPostListPage', listParams);
          },
          onComment: (post: ReaderDiscoverPost) => {
            const commentParams: PostBlogRouteParams = { postId: post.id, blogId: post.blogId };
            this.pathStack.pushPathByName('ReaderCommentListPage', commentParams);
          },
          onRefresh: () => { this.vm.state = 'loading' }
        }).layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as ReaderPostListParams
      if (params) { this.vm.initialize(params) }
    })
  }
}
