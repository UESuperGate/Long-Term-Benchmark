import { SiteRecord } from '../../persistence/model/SiteRecord';
import { CommentFilter, cacheStatusesForFilter } from '../model/CommentFilter';
import { commentsRepository } from '../data/CommentsRepository';
import { recordToDetailComment, legacyCommentDetailActions } from '../logic/LegacyCommentDetailActions';
import { WpNetworkReachability } from '../../connectivity/WpNetworkReachability';

export interface DetailComment {
  remoteCommentId: number;
  author: string;
  postTitle: string;
  date: string;
  status: string;
  content: string;
  avatar: string;
  canModerate: boolean;
  canSpam: boolean;
  canLike: boolean;
  canEdit: boolean;
  canTrash: boolean;
  canReply: boolean;
}

const COMMENTS_PER_PAGE: number = 30;

@ObservedV2
export class CommentsDetailPageViewModel {
  @Trace loading: boolean = true;
  @Trace updating: boolean = false;
  @Trace comments: DetailComment[] = [];
  @Trace currentIndex: number = 0;
  @Trace commentId: number = -1;
  @Trace canLoadMore: boolean = true;
  @Trace replyExpanded: boolean = false;
  @Trace reply: string = '';
  @Trace errorMessage: string = '';
  private site?: SiteRecord;
  private statusFilter: CommentFilter = CommentFilter.ALL;
  private listOffset: number = 0;
  private fetchInFlight: boolean = false;

  async bootstrap(site: SiteRecord, commentId: number, statusFilter: CommentFilter): Promise<boolean> {
    this.site = site;
    this.commentId = commentId;
    this.statusFilter = statusFilter;
    this.loading = true;
    const cached = await commentsRepository.readCachedPage(site, statusFilter, 0, COMMENTS_PER_PAGE);
    this.listOffset = cached.length;
    if (cached.length === 0) {
      const page = await commentsRepository.fetchUnifiedListPage(site, statusFilter, 0);
      if (page.comments.length === 0 && page.errorMessage !== undefined && page.errorMessage.length > 0) {
        this.errorMessage = page.errorMessage;
        this.loading = false;
        return false;
      }
      this.listOffset = page.comments.length;
      this.canLoadMore = page.hasMore;
      return this.receiveFromRecords(page.comments, site);
    }
    this.canLoadMore = cached.length >= COMMENTS_PER_PAGE;
    return this.receiveFromRecords(cached, site);
  }

  private receiveFromRecords(records: import('../../persistence/model/CommentRecord').CommentRecord[],
    site: SiteRecord): boolean {
    const items = records.map((r) => recordToDetailComment(r, site));
    this.loading = false;
    if (items.length === 0) {
      this.comments = [];
      return true;
    }
    const index = items.findIndex((item: DetailComment) => item.remoteCommentId === this.commentId);
    if (index < 0) {
      return false;
    }
    this.comments = items;
    this.currentIndex = index;
    return true;
  }

  receiveComments(items: DetailComment[]): boolean {
    this.loading = false;
    if (items.length === 0) {
      this.comments = [];
      return true;
    }
    const index = items.findIndex((item: DetailComment) => item.remoteCommentId === this.commentId);
    if (index < 0) {
      return false;
    }
    this.comments = items;
    this.currentIndex = index;
    return true;
  }

  select(index: number): void {
    if (index >= 0 && index < this.comments.length) {
      this.currentIndex = index;
      this.commentId = this.comments[index].remoteCommentId;
      this.reply = '';
      if (index === this.comments.length - 1) {
        this.requestMore();
      }
    }
  }

  async requestMore(): Promise<void> {
    if (this.site === undefined || this.fetchInFlight || !this.canLoadMore) {
      return;
    }
    this.fetchInFlight = true;
    this.updating = true;
    try {
      const offline = !(await WpNetworkReachability.hasInternet());
      if (offline) {
        return;
      }
      const page = await commentsRepository.fetchUnifiedListPage(this.site, this.statusFilter, this.listOffset);
      if (page.comments.length === 0) {
        this.canLoadMore = false;
        return;
      }
      this.listOffset += page.comments.length;
      this.canLoadMore = page.hasMore;
      const existingIds = new Set(this.comments.map((c: DetailComment) => c.remoteCommentId));
      for (let i = 0; i < page.comments.length; i++) {
        const detail = recordToDetailComment(page.comments[i], this.site);
        if (!existingIds.has(detail.remoteCommentId)) {
          this.comments = [...this.comments, detail];
        }
      }
    } finally {
      this.fetchInFlight = false;
      this.updating = false;
    }
  }

  async performAction(action: string): Promise<void> {
    if (this.site === undefined || this.currentIndex < 0 || this.currentIndex >= this.comments.length) {
      return;
    }
    const detail = this.comments[this.currentIndex];
    const record = await commentsRepository.getCommentCached(this.site, detail.remoteCommentId);
    if (record === null) {
      return;
    }
    await legacyCommentDetailActions.handleAction(this.site, record, action, this.reply, {
      onCommentUpdated: (updated) => {
        const next = recordToDetailComment(updated, this.site!);
        const copy = this.comments.slice();
        copy[this.currentIndex] = next;
        this.comments = copy;
      },
      onReplyCleared: () => {
        this.reply = '';
      },
      onError: (message: string) => {
        this.errorMessage = message;
      },
      onSubmitting: (active: boolean) => {
        this.updating = active;
      }
    });
  }

  filterFromString(raw?: string): CommentFilter {
    if (raw === 'hold' || raw === 'unapproved') {
      return CommentFilter.PENDING;
    }
    if (raw === 'spam') {
      return CommentFilter.SPAM;
    }
    if (raw === 'trash') {
      return CommentFilter.TRASHED;
    }
    if (raw === 'approved') {
      return CommentFilter.APPROVED;
    }
    return CommentFilter.ALL;
  }

  cacheStatuses(): string[] {
    return cacheStatusesForFilter(this.statusFilter);
  }
}