import { ReaderPagerParams, ReaderPagerPost, ReaderPostPagerPageViewModel } from './viewmodel/ReaderPostPagerPageViewModel'

interface ReaderPostListRouteParams {
  post_list_type: string;
  blog_id: number;
}

interface ReaderPhotoRouteParams {
  url: string;
}

interface WebViewRouteParams {
  url_to_load: string;
}

interface PostBlogRouteParams {
  postId: string;
  blogId: string;
}

@Builder
export function ReaderPostPagerPageBuilder() { ReaderPostPagerPage() }

@ComponentV2
export struct ReaderPostPagerPage {
  @Local private vm: ReaderPostPagerPageViewModel = new ReaderPostPagerPageViewModel()
  @Local private showPreferences: boolean = false
  @Local private showAuthor: boolean = false
  @Local private showNotifications: boolean = false
  private pathStack: NavPathStack = new NavPathStack()

  private openPostList(): void {
    const listParams: ReaderPostListRouteParams = { post_list_type: 'BLOG_PREVIEW', blog_id: this.vm.blogId };
    this.pathStack.pushPathByName('ReaderPostListPage', listParams)
  }

  @Builder
  private postContent(post: ReaderPagerPost) {
    Scroll() {
      Column({ space: 16 }) {
        Text(post.blogName).fontWeight(FontWeight.Medium).onClick(() => this.openPostList())
        Text(post.title).fontSize(26).fontWeight(FontWeight.Bold).width('100%')
        Row() {
          Column() {
            Text(post.author).fontWeight(FontWeight.Medium)
            Text(post.date).fontSize(12)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1).onClick(() => { this.showAuthor = true })
          Button($r('app.string.reader_btn_follow')).onClick(() => {
            // TODO(data-layer): Persist follow changes and display source follow state.
            this.vm.following = !this.vm.following
          }).enabled(!this.vm.following)
        }.width('100%')
        if (post.featuredImage.length > 0) {
          Image(post.featuredImage).width('100%').objectFit(ImageFit.Contain)
            .onClick(() => {
              const photoParams: ReaderPhotoRouteParams = { url: post.featuredImage };
              this.pathStack.pushPathByName('ReaderPhotoViewerPage', photoParams);
            })
        }
        if (post.excerpt.length > 0) { Text(post.excerpt).maxLines(5).width('100%') }
        if (post.body.length > 0) { Text(post.body).width('100%') }
        if (post.url.length > 0) {
          Text($r('app.string.reader_open_in_browser')).onClick(() => {
            const webParams: WebViewRouteParams = { url_to_load: post.url };
            this.pathStack.pushPathByName('WPWebViewPage', webParams);
          })
        }
        if (post.likes > 0) {
          Text(`${post.likes}`).onClick(() => {
            const engagedParams: PostBlogRouteParams = { postId: String(post.postId), blogId: String(post.blogId) };
            this.pathStack.pushPathByName('EngagedPeopleListPage', engagedParams);
          })
        }
        if (post.comments.length > 0) {
          Row() {
            Text($r('app.string.comments')).layoutWeight(1).onClick(() => {
              const commentParams: PostBlogRouteParams = { postId: String(post.postId), blogId: String(post.blogId) };
              this.pathStack.pushPathByName('ReaderCommentListPage', commentParams);
            })
            Text($r('app.string.reader_comments_follow_conversation')).onClick(() => { this.showNotifications = true })
          }.width('100%')
          ForEach(post.comments, (comment: string, index: number) => {
            Text(comment).width('100%').onClick(() => {
              const commentParams: PostBlogRouteParams = { postId: String(post.postId), blogId: String(post.blogId) };
              this.pathStack.pushPathByName('ReaderCommentListPage', commentParams);
            })
          }, (comment: string, index: number) => `${index}-${comment}`)
        }
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.abc_ic_ab_back_material')).width(48).height(48).padding(12)
            .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back')).onClick(() => this.pathStack.pop())
          if (this.vm.related) { Text($r('app.string.reader_title_related_post_detail')).layoutWeight(1) }
          else { Blank().layoutWeight(1) }
          Text('⋮').fontSize(24).width(48).onClick(() => { this.showPreferences = true })
        }.width('100%').height(56)
        if (this.showPreferences) {
          Row() {
            Text($r('app.string.reader_open_in_browser')).layoutWeight(1).onClick(() => {
              this.showPreferences = false
              if (this.vm.posts.length > this.vm.index) {
                const webParams: WebViewRouteParams = { url_to_load: this.vm.posts[this.vm.index].url };
                this.pathStack.pushPathByName('WPWebViewPage', webParams)
              }
            })
            Text($r('app.string.cancel')).onClick(() => { this.showPreferences = false })
          }.padding(16).width('100%')
        }
        if (this.showAuthor && this.vm.posts.length > this.vm.index) {
          Row() {
            Text(this.vm.posts[this.vm.index].author).layoutWeight(1).onClick(() => this.openPostList())
            Text($r('app.string.cancel')).onClick(() => { this.showAuthor = false })
          }.padding(16).width('100%')
        }
        if (this.showNotifications) {
          Row() {
            Text($r('app.string.reader_comments_follow_conversation')).layoutWeight(1).onClick(() => {
              this.vm.followConversation = !this.vm.followConversation
              this.showNotifications = false
            })
            Text($r('app.string.cancel')).onClick(() => { this.showNotifications = false })
          }.padding(16).width('100%')
        }
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(32).height(32) }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            Text($r('app.string.reader_err_get_post_generic'))
            Button($r('app.string.retry')).onClick(() => {
              // TODO(data-layer): Retry resolving and fetching the post.
              this.vm.state = 'error'
            })
            if (this.vm.fallbackUrl.length > 0) {
              Button($r('app.string.reader_open_in_browser')).onClick(() => {
                const fallbackParams: WebViewRouteParams = { url_to_load: this.vm.fallbackUrl };
                this.pathStack.pushPathByName('WPWebViewPage', fallbackParams);
              })
            }
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Swiper() {
            ForEach(this.vm.posts, (post: ReaderPagerPost) => {
              Column() { this.postContent(post) }.width('100%').height('100%')
            }, (post: ReaderPagerPost) => `${post.blogId}-${post.postId}`)
          }.index(this.vm.index).indicator(false).loop(false).layoutWeight(1).onChange((index: number) => this.vm.select(index))
          Row() {
            Button($r('app.string.save')).layoutWeight(1).onClick(() => { this.vm.saved = !this.vm.saved })
            Button($r('app.string.reader_view_reblog')).layoutWeight(1).onClick(() => {
              const chooseParams: PostBlogRouteParams = { postId: String(this.vm.postId), blogId: String(this.vm.blogId) };
              this.pathStack.pushPathByName('ChooseSitePage', chooseParams);
            })
            Button($r('app.string.comment')).layoutWeight(1).onClick(() => {
              const commentParams: PostBlogRouteParams = { postId: String(this.vm.postId), blogId: String(this.vm.blogId) };
              this.pathStack.pushPathByName('ReaderCommentListPage', commentParams);
            })
            Button($r('app.string.like')).layoutWeight(1).onClick(() => { this.vm.liked = !this.vm.liked })
          }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const raw = ctx.pathInfo.param as ReaderPagerParams | PostBlogRouteParams | undefined
      if (raw === undefined || raw === null) {
        this.vm.state = 'error'
        return
      }
      const maybePager = raw as ReaderPagerParams
      if (maybePager.posts !== undefined || maybePager.post !== undefined || maybePager.url !== undefined) {
        this.vm.initialize(maybePager)
        return
      }
      const pager: ReaderPagerParams = {
        postId: Number(String((raw as PostBlogRouteParams).postId)),
        blogId: Number(String((raw as PostBlogRouteParams).blogId))
      }
      this.vm.initialize(pager)
    })
  }
}
