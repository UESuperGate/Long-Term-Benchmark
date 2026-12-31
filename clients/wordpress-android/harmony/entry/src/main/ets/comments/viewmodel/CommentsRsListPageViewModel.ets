import { CommentItem } from '../model/CommentsRsListPage/CommentItem';
import { CommentFilter } from '../model/CommentFilter';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { commentsRepository } from '../data/CommentsRepository';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { WpNetworkReachability } from '../../connectivity/WpNetworkReachability';
import { WpApiRootResolver, WpApiClientKind } from '../../connectivity/WpApiRootResolver';

const PREF_CONTENT_LIST_CONDENSED: string = 'CONTENT_LIST_CONDENSED';
const TAB_TO_FILTER: CommentFilter[] = [
  CommentFilter.ALL,
  CommentFilter.PENDING,
  CommentFilter.UNREPLIED,
  CommentFilter.APPROVED,
  CommentFilter.SPAM,
  CommentFilter.TRASHED
];

function toRsItem(record: import('../../persistence/model/CommentRecord').CommentRecord): CommentItem {
  return {
    id: record.remoteCommentId,
    author: record.authorName.length > 0 ? record.authorName : 'Anonymous',
    avatarUrl: record.authorProfileImageUrl,
    snippet: record.content,
    date: record.datePublished,
    status: record.status,
    postId: record.remotePostId,
    postTitle: record.postTitle
  };
}

@ObservedV2
export class CommentsRsListPageViewModel {
  @Trace tab: number = 0;
  @Trace state: string = 'loading';
  @Trace items: CommentItem[] = [];
  @Trace selected: number[] = [];
  @Trace canModerate: boolean = false;
  @Trace searchOpen: boolean = false;
  @Trace query: string = '';
  @Trace compact: boolean = false;
  @Trace confirmation: boolean = false;
  @Trace pendingAction: string = '';
  @Trace hasMore: boolean = false;
  private site?: SiteRecord;
  private listOffset: number = 0;
  private searchTimer: number = -1;
  private loading: boolean = false;

  async init(site: SiteRecord): Promise<void> {
    this.site = site;
    this.canModerate = commentsRepository.canModerate(site);
    const condensed = await appPreferencesStore.getNumber(PREF_CONTENT_LIST_CONDENSED, 0);
    this.compact = condensed === 1;
    await this.reload();
  }

  async toggleDensity(): Promise<void> {
    this.compact = !this.compact;
    await appPreferencesStore.setNumber(PREF_CONTENT_LIST_CONDENSED, this.compact ? 1 : 0);
  }

  filter(): CommentFilter {
    return TAB_TO_FILTER[this.tab] ?? CommentFilter.ALL;
  }

  async reload(): Promise<void> {
    if (this.site === undefined) {
      this.state = 'error';
      return;
    }
    this.loading = true;
    this.selected = [];
    this.listOffset = 0;
    const search = this.searchOpen && this.query.trim().length >= 3 ? this.query : undefined;
    const page = await commentsRepository.fetchRsListPage(this.site, this.filter(), 0, search);
    this.items = page.comments.map(toRsItem);
    this.listOffset = page.comments.length;
    this.hasMore = page.hasMore;
    this.state = this.items.length > 0 ? 'loaded' : 'empty';
    this.loading = false;
  }

  onQueryChange(text: string): void {
    this.query = text;
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    this.searchTimer = setTimeout(() => {
      void this.reload();
    }, 250);
  }

  async loadMore(): Promise<void> {
    if (this.site === undefined || !this.hasMore || this.loading) {
      return;
    }
    this.loading = true;
    const search = this.searchOpen && this.query.trim().length >= 3 ? this.query : undefined;
    const page = await commentsRepository.fetchRsListPage(this.site, this.filter(), this.listOffset, search);
    this.listOffset += page.comments.length;
    this.hasMore = page.hasMore;
    this.items = [...this.items, ...page.comments.map(toRsItem)];
    this.loading = false;
  }

  select(id: number): void {
    this.selected = this.selected.includes(id) ? this.selected.filter((v: number) => v !== id) : [...this.selected, id];
  }

  async action(value: string): Promise<void> {
    if (!this.canModerate || this.site === undefined || this.selected.length === 0) {
      return;
    }
    if (!(await WpNetworkReachability.hasInternet())) {
      return;
    }
    if (value === 'trash' || value === 'delete') {
      this.pendingAction = value;
      this.confirmation = true;
      return;
    }
    await this.runBatch(value);
  }

  async confirmAction(): Promise<void> {
    const action = this.pendingAction;
    this.confirmation = false;
    this.pendingAction = '';
    await this.runBatch(action);
  }

  private async runBatch(action: string): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    const ids = this.selected.slice();
    this.selected = [];
    const kind = WpApiRootResolver.resolveClientKind(this.site);
    let status = 'approve';
    if (action === 'spam') {
      status = 'spam';
    }
    if (action === 'trash') {
      status = 'trash';
    }
    for (let i = 0; i < ids.length; i++) {
      try {
        if (action === 'delete') {
          await commentsRepository.deletePermanentV2(this.site, ids[i]);
        } else {
          await commentsRepository.updateStatusV2(this.site, ids[i], status);
        }
      } catch (_e) {
        // batch failures summarized in refresh
      }
    }
    await this.reload();
  }
}