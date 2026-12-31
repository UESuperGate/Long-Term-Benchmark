import { CommentsDetailPageViewModel, DetailComment } from './viewmodel/CommentsDetailPageViewModel';
import { CommentDetailContent } from './components/CommentDetail/CommentDetailContent';
import { selectedSiteStore } from '../sites/SelectedSiteStore';
import { SiteRecord } from '../persistence/model/SiteRecord';
import { UnifiedCommentsEditSiteRouteParams } from '../navigation/CommonRouteParams';

interface CommentsDetailParams {
  commentId?: number;
  commentStatusFilter?: string;
  siteId?: number;
  // TODO(data-layer): temporary integration input until the comment store is available.
  comments?: DetailComment[];
}

@Builder
export function CommentsDetailPageBuilder() { CommentsDetailPage() }

@ComponentV2
export struct CommentsDetailPage {
  private pathStack: NavPathStack = new NavPathStack();
  private siteId: number = 0;
  private site?: SiteRecord;
  @Local vm: CommentsDetailPageViewModel = new CommentsDetailPageViewModel();

  private back(): void {
    if (this.vm.replyExpanded) {
      // OVERLAY: CollapseFullScreenDialog — integration must preserve reply text and selection.
      this.vm.replyExpanded = false;
    } else { this.pathStack.pop(); }
  }

  private action(action: string, comment: DetailComment): void {
    if (action === 'expandReply') {
      // OVERLAY: CollapseFullScreenDialog
      this.vm.replyExpanded = true;
    } else if (action === 'edit') {
      const editParams: UnifiedCommentsEditSiteRouteParams = {
        siteId: this.siteId,
        commentId: comment.remoteCommentId
      };
      this.pathStack.pushPathByName('UnifiedCommentsEditPage', editParams);
    } else if (action === 'post') {
      // UNWIRED: CommentDetailFragment.java:982 — post identifier must be supplied by comment data.
    } else {
      void this.vm.performAction(action);
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => { this.pathStack.pop(); })
          Text($r('app.string.comments')).layoutWeight(1)
        }.width('100%')
        Stack({ alignContent: Alignment.Center }) {
          Swiper() {
            ForEach(this.vm.comments, (comment: DetailComment) => {
              CommentDetailContent({
                author: comment.author, postTitle: comment.postTitle, date: comment.date,
                status: comment.status, content: comment.content, avatar: comment.avatar,
                showActions: true, canModerate: comment.canModerate, canSpam: comment.canSpam,
                canLike: comment.canLike, canEdit: comment.canEdit, canTrash: comment.canTrash,
                canReply: comment.canReply, isApproved: comment.status === 'approved',
                isSpam: comment.status === 'spam', isTrash: comment.status === 'trash',
                replyText: this.vm.reply,
                onReplyChange: (text: string) => { this.vm.reply = text; },
                onAction: (action: string) => this.action(action, comment)
              })
            }, (comment: DetailComment) => comment.remoteCommentId.toString() + comment.status +
              comment.author + comment.postTitle + comment.date + comment.content + comment.avatar +
              comment.canModerate + comment.canSpam + comment.canLike + comment.canEdit + comment.canTrash + comment.canReply)
          }.index(this.vm.currentIndex).indicator(false).loop(false)
            .onChange((index: number) => this.vm.select(index))
            .width('100%').height('100%')
          if (this.vm.loading || this.vm.updating) {
            LoadingProgress().width(40).height(40)
          }
        }.width('100%').layoutWeight(1)
      }.height('100%').width('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      void (async () => {
        const params = ctx.pathInfo.param as CommentsDetailParams;
        if (params === undefined) {
          return;
        }
        if (params.commentId !== undefined) {
          this.vm.commentId = params.commentId;
        }
        let site: SiteRecord | null = null;
        if (params.siteId !== undefined) {
          this.siteId = params.siteId;
        }
        site = await selectedSiteStore.getSelectedSite();
        if (site !== null) {
          this.site = site;
          this.siteId = site.localId;
        }
        if (params.comments !== undefined && params.comments.length > 0) {
          if (!this.vm.receiveComments(params.comments)) {
            this.pathStack.pop();
          }
          return;
        }
        if (site !== null && params.commentId !== undefined) {
          const filter = this.vm.filterFromString(params.commentStatusFilter);
          const ok = await this.vm.bootstrap(site, params.commentId, filter);
          if (!ok) {
            this.pathStack.pop();
          }
        }
      })();
    })
    .onBackPressed(() => { this.back(); return true; })
  }
}
