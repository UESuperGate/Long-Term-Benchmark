/*
 * ArkTS port of ui/rs/{RsAuthorNames,RsFeaturedImages,RsViewCounts,RsCommentCountFetcher}.kt (27.7).
 */
import {
  Cancellable, CommentsBatchResponse, NoopCancellable, PostViewsDataResult, SiteModel, StatsDataSource,
  WpRequestResult, WpServiceProvider
} from '../../sdk/Sdk';
import { ContentItemUiModel, HERO_IMAGE_HEIGHT_DP, RsMenuAction, THUMBNAIL_SIZE_DP } from './contentlist/ContentList';
import { FeaturedImageUrls } from './data/MediaDisplayUrl';
import { RsSiteRestClient } from './data/RsSiteRestClient';
import { RsCollectionScope, RsVisibleRows } from './RsCore';

export type NamesResolvedCallback<TAB> = (tab: TAB, names: Map<number, string>) => void;
export type IsEnabledCheck = () => boolean;

export class RsAuthorNames<TAB> {
  private scope: RsCollectionScope;
  private restClient: RsSiteRestClient;
  private postType: string;
  private onNamesResolved: NamesResolvedCallback<TAB>;
  private isEnabled: IsEnabledCheck;
  private jobs: Map<TAB, Cancellable> = new Map<TAB, Cancellable>();
  private pendingIds: Map<TAB, number[]> = new Map<TAB, number[]>();
  private unresolvable: number[] = [];
  private cachedPublishedAuthors: number[] | null = null;
  private hasPublishedAuthorsResult: boolean = false;
  private hasPublishedAuthorsFailed: boolean = false;

  constructor(
    scope: RsCollectionScope,
    restClient: RsSiteRestClient,
    postType: string,
    onNamesResolved: NamesResolvedCallback<TAB>,
    isEnabled: IsEnabledCheck
  ) {
    this.scope = scope;
    this.restClient = restClient;
    this.postType = postType;
    this.onNamesResolved = onNamesResolved;
    this.isEnabled = isEnabled;
  }

  resolve<A extends RsMenuAction>(tab: TAB, site: SiteModel, items: ContentItemUiModel<A>[]): void {
    const unresolvedIds: number[] = [];
    if (this.isEnabled()) {
      for (let i = 0; i < items.length; i++) {
        const aid = items[i].authorId;
        if (aid !== 0 && items[i].authorDisplayName === null && !this.unresolvable.includes(aid) && !unresolvedIds.includes(aid)) {
          unresolvedIds.push(aid);
        }
      }
    }
    const existingPending = this.pendingIds.get(tab) ?? [];
    const alreadyPending = this.jobs.has(tab) && unresolvedIds.every((id: number) => existingPending.includes(id));
    if (unresolvedIds.length === 0 || alreadyPending) {
      return;
    }
    const loadedAuthorIds: number[] = [];
    for (let i = 0; i < items.length; i++) {
      const aid = items[i].authorId;
      if (aid !== 0 && !loadedAuthorIds.includes(aid)) {
        loadedAuthorIds.push(aid);
      }
    }
    const prev = this.jobs.get(tab);
    if (prev !== undefined) {
      prev.cancel();
    }
    this.pendingIds.set(tab, unresolvedIds.slice());
    const genAtStart = this.scope.generation;
    this.checkMultiAuthor(site, loadedAuthorIds, (multiAuthor: boolean) => {
      if (this.scope.generation !== genAtStart) {
        return;
      }
      if (!multiAuthor) {
        this.jobs.delete(tab);
        return;
      }
      let completed = false;
      let handle: Cancellable | null = null;
      const raw = this.restClient.fetchUserDisplayNames(site, unresolvedIds, (names: Map<number, string>) => {
        completed = true;
        if (handle !== null) {
          this.scope.untrack(handle);
          if (this.jobs.get(tab) === handle) {
            this.jobs.delete(tab);
          }
        }
        if (this.scope.generation !== genAtStart) {
          return;
        }
        for (let i = 0; i < unresolvedIds.length; i++) {
          const id = unresolvedIds[i];
          if (!names.has(id) && !this.unresolvable.includes(id)) {
            this.unresolvable.push(id);
          }
        }
        if (names.size > 0) {
          this.onNamesResolved(tab, names);
        }
      });
      if (!completed) {
        handle = this.scope.track(raw);
        this.jobs.set(tab, handle);
      }
    });
  }

  private checkMultiAuthor(site: SiteModel, loadedAuthorIds: number[], callback: (multi: boolean) => void): void {
    const singleUser: boolean | null = site.isSingleUserSite;
    if (loadedAuthorIds.length > 1) {
      callback(true);
      return;
    }
    if (singleUser !== null) {
      callback(!singleUser);
      return;
    }
    if (this.hasPublishedAuthorsResult) {
      if (this.cachedPublishedAuthors === null) {
        callback(false);
        return;
      }
      callback(this.distinctUnionSize(loadedAuthorIds, this.cachedPublishedAuthors) > 1);
      return;
    }
    let completed = false;
    let handle: Cancellable | null = null;
    const raw = this.restClient.fetchPublishedAuthorIds(site, this.postType, (ids: number[] | null) => {
      completed = true;
      if (handle !== null) {
        this.scope.untrack(handle);
      }
      if (ids === null) {
        this.hasPublishedAuthorsFailed = true;
        callback(false);
      } else {
        this.cachedPublishedAuthors = ids;
        this.hasPublishedAuthorsResult = true;
        callback(this.distinctUnionSize(loadedAuthorIds, ids) > 1);
      }
    });
    if (!completed) {
      handle = this.scope.track(raw);
    }
  }

  private distinctUnionSize(a: number[], b: number[]): number {
    const union: number[] = [];
    for (let i = 0; i < a.length; i++) {
      if (!union.includes(a[i])) {
        union.push(a[i]);
      }
    }
    for (let i = 0; i < b.length; i++) {
      if (!union.includes(b[i])) {
        union.push(b[i]);
      }
    }
    return union.length;
  }

  invalidateUnresolved(): void {
    this.unresolvable = [];
    if (this.hasPublishedAuthorsFailed) {
      this.cachedPublishedAuthors = null;
      this.hasPublishedAuthorsResult = false;
      this.hasPublishedAuthorsFailed = false;
    }
  }

  clear(): void {
    this.jobs.forEach((job: Cancellable) => job.cancel());
    this.jobs.clear();
    this.pendingIds.clear();
    this.unresolvable = [];
  }
}

export type ImagesResolvedCallback<TAB> = (tab: TAB, images: Map<number, FeaturedImageUrls>) => void;

export class RsFeaturedImages<TAB> {
  private scope: RsCollectionScope;
  private restClient: RsSiteRestClient;
  private onImagesResolved: ImagesResolvedCallback<TAB>;
  private jobs: Map<TAB, Cancellable> = new Map<TAB, Cancellable>();
  private pendingIds: Map<TAB, number[]> = new Map<TAB, number[]>();
  private unresolvable: number[] = [];

  constructor(scope: RsCollectionScope, restClient: RsSiteRestClient, onImagesResolved: ImagesResolvedCallback<TAB>) {
    this.scope = scope;
    this.restClient = restClient;
    this.onImagesResolved = onImagesResolved;
  }

  resolve<A extends RsMenuAction>(tab: TAB, site: SiteModel, items: ContentItemUiModel<A>[]): void {
    const unresolvedIds: number[] = [];
    for (let i = 0; i < items.length; i++) {
      const fid = items[i].featuredImageId;
      if (items[i].featuredImage === null && fid !== 0 && !this.unresolvable.includes(fid) && !unresolvedIds.includes(fid)) {
        unresolvedIds.push(fid);
      }
    }
    if (unresolvedIds.length === 0) {
      return;
    }
    const existingPending = this.pendingIds.get(tab) ?? [];
    if (this.jobs.has(tab) && unresolvedIds.every((id: number) => existingPending.includes(id))) {
      return;
    }
    const prev = this.jobs.get(tab);
    if (prev !== undefined) {
      prev.cancel();
    }
    this.pendingIds.set(tab, unresolvedIds.slice());
    const genAtStart = this.scope.generation;
    let completed = false;
    let handle: Cancellable | null = null;
    const raw = this.restClient.fetchFeaturedImageUrls(site, unresolvedIds, THUMBNAIL_SIZE_DP, HERO_IMAGE_HEIGHT_DP,
      (images: Map<number, FeaturedImageUrls>) => {
        completed = true;
        if (handle !== null) {
          this.scope.untrack(handle);
          if (this.jobs.get(tab) === handle) {
            this.jobs.delete(tab);
          }
        }
        if (this.scope.generation !== genAtStart) {
          return;
        }
        this.unresolvable = this.unresolvable.filter((id: number) => !images.has(id));
        for (let i = 0; i < unresolvedIds.length; i++) {
          const id = unresolvedIds[i];
          if (!images.has(id) && !this.unresolvable.includes(id)) {
            this.unresolvable.push(id);
          }
        }
        this.onImagesResolved(tab, images);
      });
    if (!completed) {
      handle = this.scope.track(raw);
      this.jobs.set(tab, handle);
    }
  }

  carryOver<A extends RsMenuAction>(model: ContentItemUiModel<A>, existing: ContentItemUiModel<A> | undefined): ContentItemUiModel<A> {
    const copy = model.copy();
    copy.featuredImage = (existing !== undefined && existing.featuredImage !== null &&
      model.featuredImageId !== 0 && model.featuredImageId === existing.featuredImageId)
      ? existing.featuredImage
      : null;
    copy.isFeaturedImageUnresolvable = this.unresolvable.includes(model.featuredImageId);
    return copy;
  }

  withImage<A extends RsMenuAction>(model: ContentItemUiModel<A>, images: Map<number, FeaturedImageUrls>): ContentItemUiModel<A> {
    const image = images.get(model.featuredImageId);
    if (image !== undefined) {
      const copy = model.copy();
      copy.featuredImage = image;
      copy.isFeaturedImageUnresolvable = false;
      return copy;
    }
    if (this.unresolvable.includes(model.featuredImageId)) {
      const copy = model.copy();
      copy.isFeaturedImageUnresolvable = true;
      return copy;
    }
    return model;
  }

  invalidateUnresolved(): void {
    this.unresolvable = [];
  }

  clear(): void {
    this.jobs.forEach((job: Cancellable) => job.cancel());
    this.jobs.clear();
    this.pendingIds.clear();
    this.unresolvable = [];
  }
}

class QueuedViewFetch<TAB> {
  tab: TAB;
  siteId: number;
  id: number;

  constructor(tab: TAB, siteId: number, id: number) {
    this.tab = tab;
    this.siteId = siteId;
    this.id = id;
  }
}

export type CountsChangedCallback<TAB> = (tab: TAB, ids: number[]) => void;

export class RsViewCounts<TAB> {
  private static readonly MAX_CONCURRENT_VIEW_FETCHES: number = 4;
  private scope: RsCollectionScope;
  private statsDataSource: StatsDataSource;
  private visibleRows: RsVisibleRows<TAB>;
  private onCountsChanged: CountsChangedCallback<TAB>;
  private cache: Map<number, number | null> = new Map<number, number | null>();
  private inFlight: number[] = [];
  private queue: QueuedViewFetch<TAB>[] = [];
  private queuedIds: number[] = [];

  constructor(
    scope: RsCollectionScope,
    statsDataSource: StatsDataSource,
    visibleRows: RsVisibleRows<TAB>,
    onCountsChanged: CountsChangedCallback<TAB>
  ) {
    this.scope = scope;
    this.statsDataSource = statsDataSource;
    this.visibleRows = visibleRows;
    this.onCountsChanged = onCountsChanged;
  }

  countFor(id: number): number | null {
    const v = this.cache.get(id);
    return v !== undefined ? v : null;
  }

  isOutstanding(id: number): boolean {
    return !this.cache.has(id);
  }

  fetch(tab: TAB, siteId: number, ids: number[]): void {
    let added = false;
    for (let i = 0; i < ids.length; i++) {
      const id = ids[i];
      if (!this.cache.has(id) && !this.inFlight.includes(id) && !this.queuedIds.includes(id)) {
        this.queuedIds.push(id);
        this.queue.push(new QueuedViewFetch<TAB>(tab, siteId, id));
        added = true;
      }
    }
    if (added) {
      this.drainQueue();
    }
  }

  private drainQueue(): void {
    while (this.inFlight.length < RsViewCounts.MAX_CONCURRENT_VIEW_FETCHES && this.queue.length > 0) {
      const entry = this.queue.shift() as QueuedViewFetch<TAB>;
      this.queuedIds = this.queuedIds.filter((id: number) => id !== entry.id);
      if (!this.visibleRows.visible(entry.tab).includes(entry.id)) {
        continue;
      }
      if (this.cache.has(entry.id) || this.inFlight.includes(entry.id)) {
        continue;
      }
      this.inFlight.push(entry.id);
      const genAtStart = this.scope.generation;
      let completed = false;
      let handle: Cancellable | null = null;
      const raw = this.statsDataSource.fetchPostViews(entry.siteId, entry.id, (result: PostViewsDataResult) => {
        completed = true;
        if (handle !== null) {
          this.scope.untrack(handle);
        }
        this.inFlight = this.inFlight.filter((id: number) => id !== entry.id);
        if (this.scope.generation !== genAtStart) {
          return;
        }
        this.cache.set(entry.id, result.isSuccess ? result.totalViews : null);
        this.onCountsChanged(entry.tab, [entry.id]);
        this.drainQueue();
      });
      if (!completed) {
        handle = this.scope.track(raw);
      }
    }
  }

  invalidateUnresolved(): void {
    const toRemove: number[] = [];
    this.cache.forEach((v: number | null, k: number) => {
      if (v === null) {
        toRemove.push(k);
      }
    });
    for (let i = 0; i < toRemove.length; i++) {
      this.cache.delete(toRemove[i]);
    }
  }

  clear(): void {
    this.cache.clear();
    this.inFlight = [];
    this.queue = [];
    this.queuedIds = [];
  }
}

export type CommentCountsCallback = (counts: Map<number, number>) => void;

class CommentFetchHandle implements Cancellable {
  cancelled: boolean = false;
  activeHandle: Cancellable | null = null;

  cancel(): void {
    this.cancelled = true;
    if (this.activeHandle !== null) {
      this.activeHandle.cancel();
    }
  }
}

export class RsCommentCountFetcher {
  private static readonly BATCH_PAGE_SIZE: number = 100;
  private static readonly SINGLE_PAGE_SIZE: number = 1;
  private serviceProvider: WpServiceProvider;

  constructor(serviceProvider: WpServiceProvider) {
    this.serviceProvider = serviceProvider;
  }

  fetchCommentCounts(site: SiteModel, postIds: number[], callback: CommentCountsCallback): Cancellable {
    if (postIds.length === 0) {
      callback(new Map<number, number>());
      return new NoopCancellable();
    }
    const rootHandle = new CommentFetchHandle();
    rootHandle.activeHandle = this.serviceProvider.getService(site).comments().filterListWithViewContext(
      postIds,
      RsCommentCountFetcher.BATCH_PAGE_SIZE,
      (res: WpRequestResult<CommentsBatchResponse>) => {
        if (rootHandle.cancelled) {
          return;
        }
        if (!res.isSuccess || res.data === null) {
          callback(new Map<number, number>());
          return;
        }
        const comments = res.data.comments;
        const total = res.data.total;
        if (total !== null && total > comments.length) {
          this.fetchOneByOne(site, postIds, rootHandle, callback);
        } else {
          const counts = new Map<number, number>();
          for (let i = 0; i < postIds.length; i++) {
            counts.set(postIds[i], 0);
          }
          for (let i = 0; i < comments.length; i++) {
            const pid = comments[i].postId;
            const prev = counts.get(pid);
            if (prev !== undefined) {
              counts.set(pid, prev + 1);
            }
          }
          callback(counts);
        }
      }
    );
    return rootHandle;
  }

  private fetchOneByOne(
    site: SiteModel,
    postIds: number[],
    rootHandle: CommentFetchHandle,
    callback: CommentCountsCallback
  ): void {
    const counts = new Map<number, number>();
    const next = (index: number): void => {
      if (rootHandle.cancelled) {
        return;
      }
      if (index >= postIds.length) {
        callback(counts);
        return;
      }
      const postId = postIds[index];
      rootHandle.activeHandle = this.serviceProvider.getService(site).comments().filterListWithViewContext(
        [postId],
        RsCommentCountFetcher.SINGLE_PAGE_SIZE,
        (res: WpRequestResult<CommentsBatchResponse>) => {
          if (rootHandle.cancelled) {
            return;
          }
          if (res.isSuccess && res.data !== null && res.data.total !== null) {
            counts.set(postId, res.data.total);
          }
          next(index + 1);
        }
      );
    };
    next(0);
  }
}
