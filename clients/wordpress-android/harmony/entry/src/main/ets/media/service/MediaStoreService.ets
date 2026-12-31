import { connection } from '@kit.NetworkKit';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { mediaPersistence } from '../../persistence/MediaPersistence';
import { MediaRecord } from '../../persistence/model/MediaRecord';
import { SiteContextStore } from '../../persistence/SiteContextStore';
import { gridFilterToMimePrefix, gridFilterToRsMime, gridFilterToWpComMime } from '../data/MediaMimeFilter';
import { WpApiClientKind, WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import { wpMediaNetworkClient } from '../data/WpMediaNetworkClient';
import { MediaGridItem } from '../viewmodel/MediaGridPageViewModel';
import { pickGridThumbnail } from '../data/MediaThumbnailUrl';

const BROWSER_PAGE_SIZE: number = 48;
const PICKER_PAGE_SIZE: number = 24;

export interface MediaBrowserPageResult {
  items: MediaGridItem[];
  emptyState: string;
  canLoadMore: boolean;
}

export interface OkErrorResult {
  ok: boolean;
  error?: string;
}

function mediaPage(items: MediaGridItem[], emptyState: string, canLoadMore: boolean): MediaBrowserPageResult {
  const result: MediaBrowserPageResult = {
    items: items,
    emptyState: emptyState,
    canLoadMore: canLoadMore
  };
  return result;
}

function okResult(ok: boolean, error?: string): OkErrorResult {
  const result: OkErrorResult = { ok: ok, error: error };
  return result;
}

export interface MediaPickerLibraryResult {
  records: MediaRecord[];
  error?: string;
  canLoadMore: boolean;
}

function pickerResult(records: MediaRecord[], canLoadMore: boolean, error?: string): MediaPickerLibraryResult {
  const result: MediaPickerLibraryResult = {
    records: records,
    error: error,
    canLoadMore: canLoadMore
  };
  return result;
}

function mediaToGridItem(media: MediaRecord, screenWidthPx: number): MediaGridItem {
  const item = new MediaGridItem();
  item.id = media.localId;
  item.name = media.fileName.length > 0 ? media.fileName : media.title;
  item.mime = media.mimeType;
  item.thumbnail = pickGridThumbnail(media, true, screenWidthPx);
  item.uploadState = media.uploadState.toLowerCase();
  item.local = media.mediaId <= 0 || media.uploadState !== 'UPLOADED';
  return item;
}

function applyMediaPatch(existing: MediaRecord, patch: Partial<MediaRecord>): MediaRecord {
  const updated: MediaRecord = {
    localId: existing.localId,
    localSiteId: existing.localSiteId,
    mediaId: existing.mediaId,
    postId: existing.postId,
    authorId: existing.authorId,
    guid: existing.guid,
    uploadDate: existing.uploadDate,
    url: existing.url,
    thumbnailUrl: existing.thumbnailUrl,
    fileName: existing.fileName,
    filePath: existing.filePath,
    fileExtension: existing.fileExtension,
    mimeType: existing.mimeType,
    title: patch.title ?? existing.title,
    caption: patch.caption ?? existing.caption,
    description: patch.description ?? existing.description,
    alt: patch.alt ?? existing.alt,
    width: existing.width,
    height: existing.height,
    length: existing.length,
    videoPressGuid: existing.videoPressGuid,
    videoPressProcessingDone: existing.videoPressProcessingDone,
    uploadState: existing.uploadState,
    horizontalAlignment: existing.horizontalAlignment,
    verticalAlignment: existing.verticalAlignment,
    featured: existing.featured,
    featuredInPost: existing.featuredInPost
  };
  return updated;
}

function isOnline(): boolean {
  try {
    const netHandle = connection.getDefaultNetSync();
    const props = connection.getNetCapabilitiesSync(netHandle);
    return props !== undefined;
  } catch (_e) {
    return true;
  }
}

export class MediaStoreService {
  private canLoadMore: boolean = false;
  private loading: boolean = false;

  async fetchBrowserPage(filter: number, loadMore: boolean, searchActive: boolean): Promise<MediaBrowserPageResult> {
    if (!isOnline() && !loadMore && !searchActive) {
      const cached = await this.loadCachedGrid(filter);
      return mediaPage(cached, cached.length > 0 ? 'empty' : 'network', this.canLoadMore);
    }
    if (searchActive) {
      return mediaPage(await this.loadCachedGrid(filter), 'empty', false);
    }
  const site = SiteContextStore.getActiveSite();
    if (site === undefined) {
      return mediaPage([], 'error', false);
    }
    if (this.loading) {
      return mediaPage(await this.loadCachedGrid(filter), 'loading', this.canLoadMore);
    }
    this.loading = true;
    try {
      const mimePrefix = gridFilterToMimePrefix(filter);
      const clientKind = WpApiRootResolver.resolveClientKind(site);
      const mimeParam = clientKind === WpApiClientKind.WPCOM_REST ?
        gridFilterToWpComMime(filter) : gridFilterToRsMime(filter);
      const offset = loadMore ? await mediaPersistence.countUploadedByMime(
        wordPressRdbStore.rdb(), site.localId, mimePrefix ?? '') : 0;
      const result = await wpMediaNetworkClient.fetchMediaList(
        site, BROWSER_PAGE_SIZE, offset, mimeParam, undefined);
      if (result.error !== undefined) {
        const cached = await this.loadCachedGrid(filter);
        return mediaPage(cached, cached.length > 0 ? 'empty' : 'error', false);
      }
      const store = wordPressRdbStore.rdb();
      const savedIds: number[] = [];
      for (let i = 0; i < result.items.length; i++) {
        const incoming = result.items[i];
        const existing = await mediaPersistence.getMediaByRemoteId(store, site.localId, incoming.mediaId);
        if (existing !== undefined) {
          incoming.localId = existing.localId;
        }
        incoming.localSiteId = site.localId;
        const localId = await mediaPersistence.insertOrUpdateMedia(store, incoming);
        savedIds.push(localId);
      }
      if (!loadMore && !result.softEmpty) {
        await mediaPersistence.deleteUploadedNotInList(store, site.localId, mimePrefix ?? '', savedIds);
      }
      this.canLoadMore = result.canLoadMore;
      return mediaPage(await this.loadCachedGrid(filter), 'empty', this.canLoadMore);
    } finally {
      this.loading = false;
    }
  }

  async loadCachedGrid(filter: number, screenWidthPx: number = 1080): Promise<MediaGridItem[]> {
    const site = SiteContextStore.getActiveSite();
    if (site === undefined) {
      return [];
    }
    const mimePrefix = gridFilterToMimePrefix(filter);
    const records = await mediaPersistence.listMediaForSite(wordPressRdbStore.rdb(), site.localId, mimePrefix);
    records.sort((a: MediaRecord, b: MediaRecord) => b.uploadDate.localeCompare(a.uploadDate));
    return records.map((m: MediaRecord) => mediaToGridItem(m, screenWidthPx));
  }

  async resolveRemoteIds(localIds: number[]): Promise<number[]> {
    const store = wordPressRdbStore.rdb();
    const remote: number[] = [];
    for (let i = 0; i < localIds.length; i++) {
      const media = await mediaPersistence.getMediaByLocalId(store, localIds[i]);
      if (media !== undefined && media.mediaId > 0 && media.uploadState === 'UPLOADED') {
        remote.push(media.mediaId);
      }
    }
    return remote;
  }

  async getMediaLocalIdByRemote(mediaId: number): Promise<number> {
    const site = SiteContextStore.getActiveSite();
    if (site === undefined) {
      return 0;
    }
    const media = await mediaPersistence.getMediaByRemoteId(wordPressRdbStore.rdb(), site.localId, mediaId);
    return media?.localId ?? 0;
  }

  async getMediaByLocalId(localId: number): Promise<MediaRecord | undefined> {
    return await mediaPersistence.getMediaByLocalId(wordPressRdbStore.rdb(), localId);
  }

  async retryUpload(localId: number): Promise<void> {
    await mediaPersistence.setUploadState(wordPressRdbStore.rdb(), localId, 'QUEUED');
  }

  async deleteMediaLocalOrRemote(localId: number): Promise<OkErrorResult> {
    const site = SiteContextStore.getActiveSite();
    const store = wordPressRdbStore.rdb();
    const media = await mediaPersistence.getMediaByLocalId(store, localId);
    if (media === undefined) {
      return okResult(false, 'not_found');
    }
    if (media.uploadState === 'QUEUED' || media.uploadState === 'UPLOADING') {
      await mediaPersistence.setUploadState(store, localId, 'FAILED');
      return okResult(true);
    }
    if (media.mediaId <= 0 || site === undefined) {
      await mediaPersistence.deleteMediaLocal(store, localId);
      return okResult(true);
    }
    await mediaPersistence.setUploadState(store, localId, 'DELETING');
    const result = await wpMediaNetworkClient.deleteMedia(site, media);
    await mediaPersistence.deleteMediaLocal(store, localId);
    if (result.error !== undefined) {
      return okResult(true, result.error);
    }
    return okResult(true);
  }

  async updateMediaFields(localId: number, patch: Partial<MediaRecord>): Promise<OkErrorResult> {
    const site = SiteContextStore.getActiveSite();
    if (site === undefined) {
      return okResult(false, 'no_site');
    }
    const store = wordPressRdbStore.rdb();
    const existing = await mediaPersistence.getMediaByLocalId(store, localId);
    if (existing === undefined) {
      return okResult(false, 'not_found');
    }
    const updated: MediaRecord = applyMediaPatch(existing, patch);
    if (updated.mediaId > 0) {
      const remote = await wpMediaNetworkClient.updateMedia(site, updated);
      if (remote.media !== undefined) {
        remote.media.localId = existing.localId;
        await mediaPersistence.insertOrUpdateMedia(store, remote.media);
      }
      if (remote.error !== undefined) {
        return okResult(false, remote.error);
      }
    } else {
      await mediaPersistence.insertOrUpdateMedia(store, updated);
    }
    return okResult(true);
  }

  async fetchPickerLibrary(types: string[], loadMore: boolean, search: string): Promise<MediaPickerLibraryResult> {
    const site = SiteContextStore.getActiveSite();
    if (site === undefined) {
      return pickerResult([], false, 'no_site');
    }
    const combined: MediaRecord[] = [];
    let canLoadMore = false;
    let error: string | undefined;
    for (let t = 0; t < types.length; t++) {
      const type = types[t];
      const mimeParam = type;
      const mimePrefix = `${type}/`;
      const offset = loadMore ?
        await mediaPersistence.countUploadedByMime(wordPressRdbStore.rdb(), site.localId, mimePrefix) : 0;
      const result = await wpMediaNetworkClient.fetchMediaList(
        site, PICKER_PAGE_SIZE, offset, mimeParam, search.length > 0 ? search : undefined);
      if (result.error !== undefined) {
        error = result.error;
      }
      canLoadMore = canLoadMore || result.canLoadMore;
      const store = wordPressRdbStore.rdb();
      for (let i = 0; i < result.items.length; i++) {
        const incoming = result.items[i];
        if (incoming.url.length === 0) {
          continue;
        }
        const existing = await mediaPersistence.getMediaByRemoteId(store, site.localId, incoming.mediaId);
        if (existing !== undefined) {
          incoming.localId = existing.localId;
        }
        incoming.localSiteId = site.localId;
        const localId = await mediaPersistence.insertOrUpdateMedia(store, incoming);
        incoming.localId = localId;
        combined.push(incoming);
      }
    }
    combined.sort((a: MediaRecord, b: MediaRecord) => b.uploadDate.localeCompare(a.uploadDate));
    return pickerResult(combined, canLoadMore, error);
  }

  previewUriForMedia(media: MediaRecord): string {
    if (media.filePath.length > 0) {
      return media.filePath;
    }
    return media.url;
  }
}

export const mediaStoreService: MediaStoreService = new MediaStoreService();