import { CommentItem } from '../model/UnifiedCommentsPage/CommentItem';
import { CommentFilter, pageSizeForFilter } from '../model/CommentFilter';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { commentsRepository } from '../data/CommentsRepository';
import { commentBrowseSession } from '../data/CommentBrowseSession';
import { WpNetworkReachability } from '../../connectivity/WpNetworkReachability';
import { WpApiRootResolver, WpApiClientKind } from '../../connectivity/WpApiRootResolver';

function toListItem(record: import('../../persistence/model/CommentRecord').CommentRecord): CommentItem {
  return {
    id: record.remoteCommentId,
    author: record.authorName.length > 0 ? record.authorName : 'Anonymous',
    content: record.content,
    postTitle: record.postTitle,
    date: record.datePublished,
    status: record.status
  };
}

@ObservedV2
export class UnifiedCommentsPageViewModel {
  @Trace filter: number = 0;
  @Trace state: string = 'loading';
  @Trace comments: CommentItem[] = [];
  @Trace selectedIds: number[] = [];
  @Trace confirmation: boolean = false;
  @Trace pendingAction: string = '';
  @Trace snackbar: string = '';
  @Trace hasMore: boolean = false;
  @Trace refreshing: boolean = false;
  private site?: SiteRecord;
  private listOffset: number = 0;
  private loading: boolean = false;

  attachSite(site: SiteRecord | null): void {
    if (site === null) {
      this.state = 'error';
      return;
    }
    this.site = site;
  }

  filterEnum(): CommentFilter {
    return this.filter as CommentFilter;
  }

  async refresh(): Promise<void> {
    if (this.site === undefined || this.loading) {
      return;
    }
    this.loading = true;
    this.refreshing = true;
    this.selectedIds = [];
    this.listOffset = 0;
    const hasNet = await WpNetworkReachability.hasInternet();
    if (!hasNet && this.comments.length === 0) {
      this.state = 'error';
      this.loading = false;
      this.refreshing = false;
      return;
    }
    const page = await commentsRepository.fetchUnifiedListPage(this.site, this.filterEnum(), 0);
    this.comments = page.comments.map(toListItem);
    this.listOffset = page.comments.length;
    this.hasMore = page.hasMore && this.filterEnum() !== CommentFilter.UNREPLIED;
    this.state = this.comments.length > 0 ? 'loaded' : (page.errorMessage !== undefined ? 'error' : 'empty');
    commentBrowseSession.reset(this.comments.map((c: CommentItem) => c.id), this.filterEnum());
    this.loading = false;
    this.refreshing = false;
  }

  async loadMore(): Promise<void> {
    if (this.site === undefined || !this.hasMore || this.loading || this.filterEnum() === CommentFilter.UNREPLIED) {
      return;
    }
    this.loading = true;
    const page = await commentsRepository.fetchUnifiedListPage(this.site, this.filterEnum(), this.listOffset);
    if (page.comments.length === 0) {
      this.hasMore = false;
      this.loading = false;
      return;
    }
    this.listOffset += page.comments.length;
    this.hasMore = page.hasMore;
    const merged = [...this.comments];
    for (let i = 0; i < page.comments.length; i++) {
      merged.push(toListItem(page.comments[i]));
    }
    this.comments = merged;
    commentBrowseSession.append(page.comments.map((c) => c.remoteCommentId));
    this.loading = false;
  }

  select(id: number): void {
    this.selectedIds = this.selectedIds.includes(id) ?
      this.selectedIds.filter((v: number) => v !== id) : [...this.selectedIds, id];
    if (this.selectedIds.length === 0) {
      this.pendingAction = '';
    }
  }

  async moderate(action: string): Promise<void> {
    if (this.site === undefined || this.selectedIds.length === 0) {
      return;
    }
    if (action === 'trash' || action === 'delete') {
      this.pendingAction = action;
      this.confirmation = true;
      return;
    }
    await this.executeBatch(action);
  }

  async confirmPending(): Promise<void> {
    const action = this.pendingAction;
    this.confirmation = false;
    this.pendingAction = '';
    await this.executeBatch(action);
  }

  private statusForBatchAction(action: string): string | undefined {
    switch (action) {
      case 'approve':
        return 'approved';
      case 'unapprove':
        return 'hold';
      case 'spam':
        return 'spam';
      case 'trash':
        return 'trash';
      case 'delete':
        return 'deleted';
      default:
        return undefined;
    }
  }

  private async executeBatch(action: string): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    if (!(await WpNetworkReachability.hasInternet())) {
      this.snackbar = 'no_network_message';
      return;
    }
    const ids = this.selectedIds.slice();
    this.selectedIds = [];
    const status = this.statusForBatchAction(action);
    const kind = WpApiRootResolver.resolveClientKind(this.site);
    let failures = 0;
    for (let i = 0; i < ids.length; i++) {
      const record = await commentsRepository.getCommentCached(this.site, ids[i]);
      if (record === null || status === undefined) {
        failures++;
        continue;
      }
      try {
        if (action === 'delete') {
          if (kind === WpApiClientKind.WPCOM_REST) {
            await commentsRepository.deletePermanentV11(this.site, record.remoteCommentId);
          } else {
            await commentsRepository.deletePermanentV2(this.site, record.remoteCommentId);
          }
        } else if (kind === WpApiClientKind.WPCOM_REST) {
          await commentsRepository.updateStatusV11(this.site, record, status);
        } else {
          await commentsRepository.updateStatusV2(this.site, record.remoteCommentId, status);
        }
      } catch (_e) {
        failures++;
      }
    }
    if (failures > 0) {
      this.snackbar = 'comment_batch_moderation_error';
    }
    await this.refresh();
  }
}