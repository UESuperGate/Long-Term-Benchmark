import { ReaderDiscoverPost } from './viewmodel/ReaderDiscoverTabsPageViewModel';

@ComponentV2
export struct ReaderPostListContent {
  @Param posts: ReaderDiscoverPost[] = [];
  @Param state: string = 'loading';
  @Event onOpenPost: (post: ReaderDiscoverPost) => void = () => {};
  @Event onOpenBlog: (post: ReaderDiscoverPost) => void = () => {};
  @Event onComment: (post: ReaderDiscoverPost) => void = () => {};
  @Event onLike: (post: ReaderDiscoverPost) => void = () => {};
  @Event onRefresh: () => void = () => {};

  build() {
    Column() {
      if (this.state === 'loading') {
        LoadingProgress().width(48).height(48);
      } else if (this.posts.length === 0) {
        Text($r('app.string.reader_no_posts_in_blog')).width('100%').textAlign(TextAlign.Center);
      } else {
        List() {
          ForEach(this.posts, (post: ReaderDiscoverPost) => {
            ListItem() {
              Column() {
                Text(post.title).fontWeight(FontWeight.Bold).width('100%');
                Text(post.excerpt).width('100%').maxLines(3);
                Row() {
                  Button($r('app.string.like')).onClick(() => this.onLike(post));
                  Button($r('app.string.comments')).onClick(() => this.onComment(post));
                }
              }
              .padding(12)
              .onClick(() => this.onOpenPost(post))
            }
          }, (post: ReaderDiscoverPost) => `${post.id}-${post.blogId}-${post.liked}-${post.likeCount}`)
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
  }
}

@ComponentV2
export struct ReaderDiscoverTabsPage {
  build() {
    Column() {
      Text('Discover')
    }
  }
}