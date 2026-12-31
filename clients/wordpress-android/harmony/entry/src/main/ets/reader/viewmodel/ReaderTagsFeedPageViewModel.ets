import { ReaderDiscoverPost } from './ReaderDiscoverTabsPageViewModel';
import { ReaderInterest } from './ReaderPageViewModel';
import { ReaderTagsFeedRepository } from '../model/ReaderTagsFeedPage/ReaderTagsFeedRepository';
import {
  TagFeedItem,
  TagsFeedMenuAction,
  TagsFeedMenuItem,
  TagsFeedNavigation,
  TagsFeedNavigationEvent,
  TagsFeedPost,
  TagsFeedPostItem,
  TagsFeedPostListState,
  TagsFeedSnackbar,
  TagsFeedTag,
  TagsFeedUiState
} from '../model/ReaderTagsFeedPage/ReaderTagsFeedModels';

const NO_CONNECTION_DELAY_MS: number = 500; // ReaderTagsFeedViewModel.kt:608

@ObservedV2
export class ReaderTagsFeedPageViewModel {
  @Trace uiState: TagsFeedUiState = TagsFeedUiState.INITIAL;
  @Trace items: TagFeedItem[] = [];
  @Trace isRefreshing: boolean = false;
  // Current sub-filter. The Reader top bar that hosts this feed can clear it through clearTagFilter().
  @Trace filterTag: TagsFeedTag | undefined = undefined;
  @Trace filteredPosts: ReaderDiscoverPost[] = [];
  @Trace filteredState: string = 'loading';
  @Trace showInterests: boolean = false;
  @Trace snackbar: TagsFeedSnackbar | undefined = undefined;
  onNavigate: (event: TagsFeedNavigationEvent) => void = () => {};

  // TODO(data-layer): inject the real repository.
  private readonly repository: ReaderTagsFeedRepository = new ReaderTagsFeedRepository();
  private readonly timers: Set<number> = new Set<number>();
  private hasInitialized: boolean = false;
  private bookmarkDialogShown: boolean = false;
  private nextSnackbarId: number = 0;

  onViewCreated(): void {
    if (this.hasInitialized) {
      return;
    }
    this.hasInitialized = true;
    this.repository.refreshFromStore().then(() => {
      this.refreshTags();
    });
    if (this.repository.networkAvailable) {
      this.uiState = TagsFeedUiState.LOADING;
    } else {
      this.uiState = TagsFeedUiState.NO_CONNECTION;
    }
  }

  dispose(): void {
    this.timers.forEach((timer: number) => clearTimeout(timer));
    this.timers.clear();
  }

  interests(): ReaderInterest[] {
    return this.repository.interests;
  }

  onTagsChanged(tags: TagsFeedTag[]): void {
    if (tags.length === 0) {
      this.items = [];
      this.isRefreshing = false;
      this.uiState = TagsFeedUiState.EMPTY;
      return;
    }
    if (this.uiState === TagsFeedUiState.LOADED && !this.isRefreshing) {
      const current: TagFeedItem[] = this.items;
      const unchanged: boolean = current.length === tags.length &&
        current.every((item: TagFeedItem, index: number) => item.tag.tagSlug === tags[index].tagSlug);
      if (!unchanged) {
        this.items = tags.map((tag: TagsFeedTag) =>
          current.find((item: TagFeedItem) => item.tag.tagSlug === tag.tagSlug) ?? new TagFeedItem(tag));
      }
      return;
    }
    this.items = tags.map((tag: TagsFeedTag) => new TagFeedItem(tag));
    this.isRefreshing = false;
    this.uiState = TagsFeedUiState.LOADED;
  }

  onNoConnectionRetry(): void {
    this.uiState = TagsFeedUiState.LOADING;
    if (this.repository.networkAvailable) {
      this.refreshTags();
    } else {
      this.schedule(NO_CONNECTION_DELAY_MS, () => { this.uiState = TagsFeedUiState.NO_CONNECTION; });
    }
  }

  // Returns false when the pull must be cancelled because no refresh starts.
  onRefresh(): boolean {
    if (!this.repository.networkAvailable) {
      this.showMessage($r('app.string.no_network_message'));
      return false;
    }
    this.isRefreshing = true;
    this.refreshTags();
    return true;
  }

  onBackFromTagDetails(): void {
    if (this.repository.networkAvailable) {
      this.refreshTags();
    }
  }

  onItemEnteredView(item: TagFeedItem): void {
    if (item.postListState === TagsFeedPostListState.INITIAL) {
      this.fetchTag(item);
    }
  }

  onTagRetry(item: TagFeedItem): void {
    this.fetchTag(item);
  }

  onOpenTagsList(): void {
    this.showInterests = true;
  }

  onInterestsDone(slugs: string[]): void {
    this.showInterests = false;
    this.repository.followTags(slugs);
    this.onTagsChanged(this.repository.tags);
  }

  onTagChip(tag: TagsFeedTag): void {
    this.filterTag = tag;
    this.filteredPosts = [];
    this.loadFilteredPosts();
  }

  clearTagFilter(): void {
    this.filterTag = undefined;
  }

  loadFilteredPosts(): void {
    const tag: TagsFeedTag | undefined = this.filterTag;
    if (!tag) {
      return;
    }
    this.filteredState = 'loading';
    this.request(() => {
      if (this.filterTag !== tag) {
        return;
      }
      if (!this.repository.networkAvailable) {
        this.filteredState = 'error';
        return;
      }
      this.filteredPosts = this.repository.postsForTag(tag).map((post: TagsFeedPost): ReaderDiscoverPost => {
        return {
          id: post.postId.toString(),
          blogId: post.blogId.toString(),
          blogName: post.blogName,
          published: post.dateLine,
          title: post.title,
          excerpt: post.excerpt,
          image: post.featuredImage,
          likeCount: post.numLikes.toString(),
          commentCount: post.numReplies.toString(),
          liked: post.isLiked,
          following: post.isFollowed
        };
      });
      this.filteredState = 'content';
    });
  }

  onMoreFromTag(tag: TagsFeedTag): void {
    this.onNavigate({ type: TagsFeedNavigation.TAG_PREVIEW, tag: tag });
  }

  onSite(item: TagsFeedPostItem): void {
    const post: TagsFeedPost | undefined = this.repository.findPost(item.postId, item.blogId);
    if (post) {
      this.openBlog(post);
    }
  }

  onPostCard(item: TagsFeedPostItem): void {
    const post: TagsFeedPost | undefined = this.repository.findPost(item.postId, item.blogId);
    if (post) {
      this.onNavigate({ type: TagsFeedNavigation.POST_DETAIL, post: post });
    }
  }

  onPostLike(item: TagsFeedPostItem): void {
    const post: TagsFeedPost | undefined = this.repository.findPost(item.postId, item.blogId);
    if (!post) {
      return;
    }
    const liked: boolean = !item.isLiked;
    item.isLiked = liked;
    item.isLikeEnabled = false;
    this.request(() => {
      item.isLikeEnabled = true;
      if (this.repository.networkAvailable && this.repository.likeRequestSucceeds) {
        post.isLiked = liked;
        return;
      }
      item.isLiked = !liked;
      this.showMessage(this.repository.networkAvailable ?
        $r('app.string.reader_error_request_failed_title') : $r('app.string.no_network_message'));
    });
  }

  // ReaderPostMoreButtonUiStateBuilder.kt:49-76, includeBookmark = true, includeReadingPreferences = false.
  menuItems(item: TagsFeedPostItem): TagsFeedMenuItem[] {
    const post: TagsFeedPost | undefined = this.repository.findPost(item.postId, item.blogId);
    if (!post) {
      return [];
    }
    const normal: Resource = $r('app.color.reader_button_primary_background');
    const medium: Resource = $r('app.color.reader_improvements_recommended_section_text');
    const accent: Resource = $r('app.color.colorSecondary');
    const error: Resource = $r('app.color.error');
    const result: TagsFeedMenuItem[] = [];
    result.push(this.menuItem(TagsFeedMenuAction.VISIT_SITE, $r('app.string.reader_label_visit'), normal,
      $r('app.media.ic_globe_white_24dp'), medium));
    if (post.isFollowed && !this.isExternalFeed(post)) {
      result.push(post.isNotificationsEnabled ?
        this.menuItem(TagsFeedMenuAction.SITE_NOTIFICATIONS, $r('app.string.reader_btn_blog_notifications_off'),
          medium, $r('app.media.ic_reader_bell_24dp'), medium) :
        this.menuItem(TagsFeedMenuAction.SITE_NOTIFICATIONS, $r('app.string.reader_btn_blog_notifications_on'),
          normal, $r('app.media.ic_reader_bell_24dp'), medium));
    }
    if (post.isSeenSupported) {
      result.push(post.isSeen ?
        this.menuItem(TagsFeedMenuAction.TOGGLE_SEEN_STATUS, $r('app.string.reader_menu_mark_as_unseen'), normal,
          $r('app.media.ic_not_visible_white_24dp'), medium) :
        this.menuItem(TagsFeedMenuAction.TOGGLE_SEEN_STATUS, $r('app.string.reader_menu_mark_as_seen'), normal,
          $r('app.media.ic_visible_white_24dp'), medium));
    }
    result.push(post.isBookmarked ?
      this.menuItem(TagsFeedMenuAction.BOOKMARK, $r('app.string.reader_secondary_bookmarked'), medium,
        $r('app.media.ic_bookmark_fill_new_24dp'), medium) :
      this.menuItem(TagsFeedMenuAction.BOOKMARK, $r('app.string.reader_secondary_bookmark'), accent,
        $r('app.media.ic_bookmark_outline_new_24dp'), accent));
    result.push(this.menuItem(TagsFeedMenuAction.SHARE, $r('app.string.reader_btn_share'), normal,
      $r('app.media.ic_share_white_24dp'), medium));
    result.push(post.isFollowed ?
      this.menuItem(TagsFeedMenuAction.FOLLOW, $r('app.string.reader_btn_subscribed'), medium,
        $r('app.media.ic_reader_following_white_24dp'), medium) :
      this.menuItem(TagsFeedMenuAction.FOLLOW, $r('app.string.reader_btn_subscribe'), accent,
        $r('app.media.ic_reader_follow_white_24dp'), accent));
    // The spacer row renders no label or icon.
    result.push(this.menuItem(TagsFeedMenuAction.SPACER_NO_ACTION, $r('app.string.reader_btn_share'), normal,
      $r('app.media.ic_share_white_24dp'), medium));
    result.push(this.menuItem(TagsFeedMenuAction.BLOCK_SITE, $r('app.string.reader_menu_block_this_blog'), error,
      $r('app.media.ic_block_white_24dp'), error));
    result.push(this.menuItem(TagsFeedMenuAction.REPORT_POST, $r('app.string.reader_menu_report_post'), error,
      $r('app.media.ic_flag_white_24dp'), error));
    if (post.authorBlogId >= 1) {
      result.push(this.menuItem(TagsFeedMenuAction.REPORT_USER, $r('app.string.reader_menu_report_user'), error,
        $r('app.media.ic_flag_white_24dp'), error));
      result.push(this.menuItem(TagsFeedMenuAction.BLOCK_USER, $r('app.string.reader_menu_block_user'), error,
        $r('app.media.ic_block_white_24dp'), error));
    }
    return result;
  }

  // ReaderPostCardActionsHandler.kt:191-213
  onMenuAction(item: TagsFeedPostItem, action: TagsFeedMenuAction): void {
    const post: TagsFeedPost | undefined = this.repository.findPost(item.postId, item.blogId);
    if (!post) {
      return;
    }
    switch (action) {
      case TagsFeedMenuAction.VISIT_SITE:
        this.openBlog(post);
        break;
      case TagsFeedMenuAction.SITE_NOTIFICATIONS:
        if (this.requireConnection()) {
          post.isNotificationsEnabled = !post.isNotificationsEnabled;
        }
        break;
      case TagsFeedMenuAction.TOGGLE_SEEN_STATUS:
        if (this.requireConnection()) {
          post.isSeen = !post.isSeen;
          this.showMessage(post.isSeen ? $r('app.string.reader_marked_post_as_seen') :
            $r('app.string.reader_marked_post_as_unseen'));
        }
        break;
      case TagsFeedMenuAction.BOOKMARK:
        this.toggleBookmark(post);
        break;
      case TagsFeedMenuAction.SHARE:
        this.onNavigate({ type: TagsFeedNavigation.SHARE_POST, post: post });
        break;
      case TagsFeedMenuAction.FOLLOW:
        this.toggleFollow(post);
        break;
      case TagsFeedMenuAction.BLOCK_SITE:
        this.blockSite();
        break;
      case TagsFeedMenuAction.BLOCK_USER:
        this.showMessage($r('app.string.reader_toast_user_blocked'), $r('app.string.undo'), () => {
          // TODO(data-layer): BlockUserUseCase.undoBlockUser. Android shows no message after this undo.
        });
        break;
      case TagsFeedMenuAction.REPORT_POST:
        this.onNavigate({ type: TagsFeedNavigation.OPEN_URL, url: this.reportUrl(post) });
        break;
      case TagsFeedMenuAction.REPORT_USER:
        this.onNavigate({
          type: TagsFeedNavigation.OPEN_URL,
          url: `${this.reportUrl(post)}&report_user_id=${post.authorId}`
        });
        break;
      default:
        break;
    }
  }

  onBookmarkDialogConfirmed(): void {
    // TODO(data-layer): persist AppPrefs.setBookmarksSavedLocallyDialogShown.
    this.bookmarkDialogShown = true;
    this.showBookmarkSnackbar();
  }

  onShareFailed(): void {
    this.showMessage($r('app.string.reader_toast_err_share_intent'));
  }

  onSnackbarAction(): void {
    const action: (() => void) | undefined = this.snackbar?.onAction;
    this.snackbar = undefined;
    if (action) {
      action();
    }
  }

  dismissSnackbar(id: number): void {
    if (this.snackbar?.id === id) {
      this.snackbar = undefined;
    }
  }

  isExternalFeed(post: TagsFeedPost): boolean {
    return (post.blogId === 0 && post.feedId !== 0) || post.blogId === post.feedId;
  }

  private refreshTags(): void {
    this.request(() => this.onTagsChanged(this.repository.tags));
  }

  private fetchTag(item: TagFeedItem): void {
    item.postListState = TagsFeedPostListState.LOADING;
    this.request(() => {
      const outcome: TagsFeedPostListState =
        this.repository.outcomes.get(item.tag.tagSlug) ?? TagsFeedPostListState.LOADED;
      if (!this.repository.networkAvailable) {
        item.postListState = TagsFeedPostListState.ERROR_DEFAULT;
        return;
      }
      if (outcome === TagsFeedPostListState.LOADED) {
        item.posts = this.repository.postsForTag(item.tag).map((post: TagsFeedPost) => new TagsFeedPostItem(post));
      }
      item.postListState = outcome;
    });
  }

  private openBlog(post: TagsFeedPost): void {
    if (post.blogId !== 0 || post.feedId !== 0) {
      this.onNavigate({ type: TagsFeedNavigation.BLOG_PREVIEW, post: post });
    }
  }

  private toggleBookmark(post: TagsFeedPost): void {
    post.isBookmarked = !post.isBookmarked;
    if (!post.isBookmarked) {
      return;
    }
    if (this.bookmarkDialogShown) {
      this.showBookmarkSnackbar();
    } else {
      this.onNavigate({ type: TagsFeedNavigation.BOOKMARK_DIALOG });
    }
  }

  private showBookmarkSnackbar(): void {
    this.showMessage($r('app.string.reader_bookmark_snack_title'), $r('app.string.reader_bookmark_snack_btn'), () => {
      // ShowBookmarkedTab has no handler in this fragment (ReaderTagsFeedFragment.kt:280).
    });
  }

  private toggleFollow(post: TagsFeedPost): void {
    if (!this.requireConnection()) {
      return;
    }
    post.isFollowed = !post.isFollowed;
    if (!post.isFollowed) {
      post.isNotificationsEnabled = false;
      return;
    }
    if (!this.isExternalFeed(post)) {
      this.snackbar = {
        id: this.nextSnackbarId++,
        message: $r('app.string.reader_followed_blog_notifications'),
        boldArgument: post.blogName,
        usesThisSiteFallback: post.blogName.length === 0,
        actionLabel: $r('app.string.reader_followed_blog_notifications_action'),
        onAction: () => { post.isNotificationsEnabled = true; }
      };
    }
  }

  private blockSite(): void {
    if (!this.repository.networkAvailable) {
      this.showMessage($r('app.string.reader_toast_err_unable_to_block_blog'));
      return;
    }
    // TODO(data-layer): BlockBlogUseCase and UndoBlockBlogUseCase. This feed does not observe refreshPosts.
    this.showMessage($r('app.string.reader_toast_posts_from_this_blog_blocked'), $r('app.string.undo'),
      () => this.showMessage($r('app.string.reader_toast_success_undo')));
  }

  private requireConnection(): boolean {
    if (!this.repository.networkAvailable) {
      this.showMessage($r('app.string.error_network_connection'));
    }
    return this.repository.networkAvailable;
  }

  private reportUrl(post: TagsFeedPost): string {
    return `https://wordpress.com/abuse/?report_url=${post.blogUrl}`;
  }

  private showMessage(message: Resource, actionLabel?: Resource, onAction?: () => void): void {
    this.snackbar = {
      id: this.nextSnackbarId++,
      message: message,
      boldArgument: '',
      usesThisSiteFallback: false,
      actionLabel: actionLabel,
      onAction: onAction
    };
  }

  private menuItem(action: TagsFeedMenuAction, label: Resource, labelColor: Resource, icon: Resource,
    iconColor: Resource): TagsFeedMenuItem {
    return {
      key: action.toString(),
      action: action,
      label: label,
      labelColor: labelColor,
      icon: icon,
      iconColor: iconColor
    };
  }

  private request(onResult: () => void): void {
    const timer: number = this.repository.request(() => {
      this.timers.delete(timer);
      onResult();
    });
    this.timers.add(timer);
  }

  private schedule(delay: number, action: () => void): void {
    const timer: number = setTimeout(() => {
      this.timers.delete(timer);
      action();
    }, delay);
    this.timers.add(timer);
  }
}
