import { NotificationsDetailPageViewModel, NotificationDetailItem } from './viewmodel/NotificationsDetailPageViewModel';
import { CommentDetailContent } from './components/NotificationsDetailPage/CommentDetailContent';
import { EngagedPeopleContent, EngagedLikedItem } from './components/NotificationsDetailPage/EngagedPeopleContent';
import {
  PostBlogRouteParams,
  ReaderCommentListRouteParams,
  ReaderPagerIdsRouteParams,
  ReaderSiteListRouteParams,
  UrlRouteParams
} from '../navigation/CommonRouteParams';

interface NotificationDetailParams { noteId?: string; filter?: string; fromPush?: boolean; }
@Builder
export function NotificationsDetailPageBuilder() { NotificationsDetailPage() }

@ComponentV2
export struct NotificationsDetailPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: NotificationsDetailPageViewModel = new NotificationsDetailPageViewModel();

  private back(): void {
    if (this.vm.replyExpanded) {
      this.vm.replyExpanded = false;
      // TODO(integration): collapse the shared full-screen reply dialog preserving selection.
    } else { this.pathStack.pop(); }
  }
  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => this.pathStack.pop())
          if (this.vm.items.length > this.vm.currentIndex) {
            Text(this.vm.items[this.vm.currentIndex].title).layoutWeight(1)
          }
        }.width('100%')
        Stack({ alignContent: Alignment.Center }) {
          Swiper() {
            // FOREACH-KEY: note id keys stable notification detail rows
            ForEach(this.vm.items, (item: NotificationDetailItem) => {
              if (item.kind === 'comment') {
                CommentDetailContent({
                  author: item.author, postTitle: item.postTitle, date: item.date,
                  status: item.status, content: item.content, avatar: item.avatar,
                  replyText: this.vm.reply,
                  onReplyChange: (text: string) => { this.vm.reply = text; },
                  showActions: true,
                  canReply: true,
                  canModerate: true,
                  canSpam: true,
                  canLike: true,
                  onAction: (action: string) => { void this.vm.action(action); }
                })
              } else if (item.kind === 'engagement') {
                EngagedPeopleContent({
                  header: item.engagedHeader,
                  people: item.engagedPeople ?? [],
                  loading: item.engagedLoading ?? false,
                  showEmpty: (item.engagedError ?? '').length > 0,
                  emptyTitle: item.engagedError ?? '',
                  hasMore: item.engagedHasMore ?? false,
                  loadingMore: item.engagedLoadingMore ?? false,
                  onRetry: () => { this.vm.action('refreshEngagement'); },
                  onLoadMore: () => { this.vm.action('loadMoreEngagement'); },
                  onHeader: (header: EngagedLikedItem) => {
                    if (header.commentPostId > 0) {
                      const commentList: ReaderCommentListRouteParams = {
                        siteId: header.siteId,
                        postId: header.commentPostId,
                        commentId: header.itemId
                      };
                      this.pathStack.pushPathByName('ReaderCommentListPage', commentList);
                    } else {
                      const pager: ReaderPagerIdsRouteParams = { siteId: header.siteId, postId: header.itemId };
                      this.pathStack.pushPathByName('ReaderPostPagerPage', pager);
                    }
                  },
                  onSite: (siteId: number, siteUrl: string) => {
                    if (siteId > 0) {
                      const listParams: ReaderSiteListRouteParams = { siteId: siteId };
                      this.pathStack.pushPathByName('ReaderPostListPage', listParams);
                    } else if (siteUrl.length > 0) {
                      const webParams: UrlRouteParams = { url: siteUrl };
                      this.pathStack.pushPathByName('WPWebViewPage', webParams);
                    }
                  }
                })
              } else {
                Scroll() {
                  Text(item.blocksHtml ?? item.content).width('100%').padding(16)
                }.width('100%').height('100%')
              }
            }, (item: NotificationDetailItem) => item.id)
          }.index(this.vm.currentIndex).indicator(false).loop(false)
            .onChange((index: number) => { void this.vm.select(index); })
            .width('100%').height('100%')
          if (this.vm.loading) { LoadingProgress().width(40).height(40) }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.placeholder'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as NotificationDetailParams;
      const noteId = params?.noteId ?? '';
      const filter = params?.filter ?? 'ALL';
      const fromPush = params?.fromPush === true;
      if (noteId.length > 0) {
        void this.vm.bootstrap(noteId, filter, fromPush).then(() => {
          if (this.vm.shouldClose) {
            this.pathStack.pop();
          }
        });
      }
    })
    .onBackPressed(() => { this.back(); return true; })
  }
}
