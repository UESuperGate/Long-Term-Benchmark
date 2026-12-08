/*
 * ArkTS port of the legacy FluxC-backed posts list (PostsListViewModel) for WordPress Android 27.0.
 */
import { Cancellable, FluxCPostStatus, FluxCResult, LegacyPostsPage, PostModel, PostStore, SiteModel } from '../../sdk/Sdk';

export enum LegacyPostListType {
  PUBLISHED = 'PUBLISHED',
  DRAFTS = 'DRAFTS',
  SCHEDULED = 'SCHEDULED',
  TRASHED = 'TRASHED'
}

export function legacyStatusesFor(tab: LegacyPostListType): FluxCPostStatus[] {
  switch (tab) {
    case LegacyPostListType.PUBLISHED:
      return [FluxCPostStatus.PUBLISHED, FluxCPostStatus.PRIVATE];
    case LegacyPostListType.DRAFTS:
      return [FluxCPostStatus.DRAFT, FluxCPostStatus.PENDING];
    case LegacyPostListType.SCHEDULED:
      return [FluxCPostStatus.SCHEDULED];
    default:
      return [FluxCPostStatus.TRASHED];
  }
}

export class LegacyPostsUiState {
  posts: PostModel[] = [];
  isLoading: boolean = false;
  hasMore: boolean = false;
  error: string | null = null;
}

export class PostsListViewModel {
  static readonly PAGE_SIZE: number = 20;
  currentTab: LegacyPostListType = LegacyPostListType.PUBLISHED;
  uiState: LegacyPostsUiState = new LegacyPostsUiState();
  private site: SiteModel;
  private postStore: PostStore;
  private pagingRequest: Cancellable | null = null;

  constructor(site: SiteModel, postStore: PostStore) {
    this.site = site;
    this.postStore = postStore;
  }

  start(tab: LegacyPostListType): void {
    this.currentTab = tab;
    this.uiState.isLoading = true;
    this.uiState.error = null;
    this.requestPage(0);
  }

  requestNextPage(): void {
    if (this.uiState.isLoading || !this.uiState.hasMore) {
      return;
    }
    this.uiState.isLoading = true;
    this.requestPage(this.uiState.posts.length);
  }

  reload(): void {
    this.uiState.isLoading = true;
    this.uiState.error = null;
    this.requestPage(0);
  }

  private requestPage(offset: number): void {
    if (this.pagingRequest !== null) {
      this.pagingRequest.cancel();
    }
    this.pagingRequest = this.postStore.fetchPosts(this.site, legacyStatusesFor(this.currentTab), offset,
      PostsListViewModel.PAGE_SIZE, (result: FluxCResult<LegacyPostsPage>) => {
        const next = new LegacyPostsUiState();
        if (result.data !== null) {
          next.posts = offset === 0 ? result.data.posts : this.uiState.posts.concat(result.data.posts);
          next.isLoading = false;
          next.hasMore = result.data.hasMore;
          next.error = null;
        } else {
          next.posts = this.uiState.posts;
          next.isLoading = false;
          next.hasMore = this.uiState.hasMore;
          next.error = result.error !== null ? result.error : 'error_generic';
        }
        this.uiState = next;
      });
  }
}
