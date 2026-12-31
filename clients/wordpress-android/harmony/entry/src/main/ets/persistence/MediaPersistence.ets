import { relationalStore } from '@kit.ArkData';
import { MediaRecord, MediaUploadState, parseUploadState } from './model/MediaRecord';
import { StockMediaPageRecord, StockMediaRecord } from './model/StockMediaRecord';

const CREATE_MEDIA_MODEL: string =
  'CREATE TABLE IF NOT EXISTS media_model (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, LOCAL_SITE_ID INTEGER, MEDIA_ID INTEGER, POST_ID INTEGER, ' +
  'AUTHOR_ID INTEGER, GUID TEXT, UPLOAD_DATE TEXT, URL TEXT, THUMBNAIL_URL TEXT, FILE_NAME TEXT, ' +
  'FILE_PATH TEXT, FILE_EXTENSION TEXT, MIME_TYPE TEXT, TITLE TEXT, CAPTION TEXT, DESCRIPTION TEXT, ' +
  'ALT TEXT, WIDTH INTEGER, HEIGHT INTEGER, LENGTH INTEGER, VIDEO_PRESS_GUID TEXT, ' +
  'VIDEO_PRESS_PROCESSING_DONE INTEGER, UPLOAD_STATE TEXT, HORIZONTAL_ALIGNMENT INTEGER, ' +
  'VERTICAL_ALIGNMENT INTEGER, FEATURED INTEGER, FEATURED_IN_POST INTEGER)';

const CREATE_STOCK_MEDIA: string =
  'CREATE TABLE IF NOT EXISTS stock_media (' +
  'itemId TEXT PRIMARY KEY, name TEXT, title TEXT, url TEXT, date TEXT, thumbnail TEXT)';

const CREATE_STOCK_MEDIA_PAGE: string =
  'CREATE TABLE IF NOT EXISTS stock_media_page (page INTEGER PRIMARY KEY, nextPage TEXT)';

export class MediaPersistence {
  async ensureTables(store: relationalStore.RdbStore): Promise<void> {
    await store.executeSql(CREATE_MEDIA_MODEL);
    await store.executeSql(CREATE_STOCK_MEDIA);
    await store.executeSql(CREATE_STOCK_MEDIA_PAGE);
  }

  private rowToMedia(rs: relationalStore.ResultSet): MediaRecord {
    return {
      localId: rs.getLong(rs.getColumnIndex('_id')),
      localSiteId: rs.getLong(rs.getColumnIndex('LOCAL_SITE_ID')),
      mediaId: rs.getLong(rs.getColumnIndex('MEDIA_ID')),
      postId: rs.getLong(rs.getColumnIndex('POST_ID')),
      authorId: rs.getLong(rs.getColumnIndex('AUTHOR_ID')),
      guid: rs.getString(rs.getColumnIndex('GUID')),
      uploadDate: rs.getString(rs.getColumnIndex('UPLOAD_DATE')),
      url: rs.getString(rs.getColumnIndex('URL')),
      thumbnailUrl: rs.getString(rs.getColumnIndex('THUMBNAIL_URL')),
      fileName: rs.getString(rs.getColumnIndex('FILE_NAME')),
      filePath: rs.getString(rs.getColumnIndex('FILE_PATH')),
      fileExtension: rs.getString(rs.getColumnIndex('FILE_EXTENSION')),
      mimeType: rs.getString(rs.getColumnIndex('MIME_TYPE')),
      title: rs.getString(rs.getColumnIndex('TITLE')),
      caption: rs.getString(rs.getColumnIndex('CAPTION')),
      description: rs.getString(rs.getColumnIndex('DESCRIPTION')),
      alt: rs.getString(rs.getColumnIndex('ALT')),
      width: rs.getLong(rs.getColumnIndex('WIDTH')),
      height: rs.getLong(rs.getColumnIndex('HEIGHT')),
      length: rs.getLong(rs.getColumnIndex('LENGTH')),
      videoPressGuid: rs.getString(rs.getColumnIndex('VIDEO_PRESS_GUID')),
      videoPressProcessingDone: rs.getLong(rs.getColumnIndex('VIDEO_PRESS_PROCESSING_DONE')),
      uploadState: parseUploadState(rs.getString(rs.getColumnIndex('UPLOAD_STATE'))),
      horizontalAlignment: rs.getLong(rs.getColumnIndex('HORIZONTAL_ALIGNMENT')),
      verticalAlignment: rs.getLong(rs.getColumnIndex('VERTICAL_ALIGNMENT')),
      featured: rs.getLong(rs.getColumnIndex('FEATURED')),
      featuredInPost: rs.getLong(rs.getColumnIndex('FEATURED_IN_POST'))
    };
  }

  private mediaToBucket(media: MediaRecord): relationalStore.ValuesBucket {
    return {
      'LOCAL_SITE_ID': media.localSiteId,
      'MEDIA_ID': media.mediaId,
      'POST_ID': media.postId,
      'AUTHOR_ID': media.authorId,
      'GUID': media.guid,
      'UPLOAD_DATE': media.uploadDate,
      'URL': media.url,
      'THUMBNAIL_URL': media.thumbnailUrl,
      'FILE_NAME': media.fileName,
      'FILE_PATH': media.filePath,
      'FILE_EXTENSION': media.fileExtension,
      'MIME_TYPE': media.mimeType,
      'TITLE': media.title,
      'CAPTION': media.caption,
      'DESCRIPTION': media.description,
      'ALT': media.alt,
      'WIDTH': media.width,
      'HEIGHT': media.height,
      'LENGTH': media.length,
      'VIDEO_PRESS_GUID': media.videoPressGuid,
      'VIDEO_PRESS_PROCESSING_DONE': media.videoPressProcessingDone,
      'UPLOAD_STATE': media.uploadState,
      'HORIZONTAL_ALIGNMENT': media.horizontalAlignment,
      'VERTICAL_ALIGNMENT': media.verticalAlignment,
      'FEATURED': media.featured,
      'FEATURED_IN_POST': media.featuredInPost
    };
  }

  async insertOrUpdateMedia(store: relationalStore.RdbStore, media: MediaRecord): Promise<number> {
    if (media.localId > 0) {
      const predicates = new relationalStore.RdbPredicates('media_model');
      predicates.equalTo('_id', media.localId);
      await store.update(this.mediaToBucket(media), predicates);
      return media.localId;
    }
    const rowId = await store.insert('media_model', this.mediaToBucket(media));
    return rowId;
  }

  async getMediaByLocalId(store: relationalStore.RdbStore, localId: number): Promise<MediaRecord | undefined> {
    const predicates = new relationalStore.RdbPredicates('media_model');
    predicates.equalTo('_id', localId);
    const rs = await store.query(predicates);
    try {
      if (rs.goToNextRow()) {
        return this.rowToMedia(rs);
      }
      return undefined;
    } finally {
      rs.close();
    }
  }

  async getMediaByRemoteId(store: relationalStore.RdbStore, localSiteId: number, mediaId: number):
  Promise<MediaRecord | undefined> {
    const predicates = new relationalStore.RdbPredicates('media_model');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId).and().equalTo('MEDIA_ID', mediaId);
    const rs = await store.query(predicates);
    try {
      if (rs.goToNextRow()) {
        return this.rowToMedia(rs);
      }
      return undefined;
    } finally {
      rs.close();
    }
  }

  async listMediaForSite(store: relationalStore.RdbStore, localSiteId: number, mimePrefix?: string):
  Promise<MediaRecord[]> {
    const predicates = new relationalStore.RdbPredicates('media_model');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId);
    const rs = await store.query(predicates);
    const items: MediaRecord[] = [];
    try {
      while (rs.goToNextRow()) {
        const item = this.rowToMedia(rs);
        if (mimePrefix === undefined || item.mimeType.toLowerCase().startsWith(mimePrefix)) {
          items.push(item);
        }
      }
    } finally {
      rs.close();
    }
    return items;
  }

  async countUploadedByMime(store: relationalStore.RdbStore, localSiteId: number, mimePrefix: string): Promise<number> {
    const all = await this.listMediaForSite(store, localSiteId, mimePrefix);
    return all.filter((m: MediaRecord) => m.uploadState === 'UPLOADED').length;
  }

  async deleteUploadedNotInList(store: relationalStore.RdbStore, localSiteId: number, mimePrefix: string,
    keepLocalIds: number[]): Promise<void> {
    const keep = new Set<number>(keepLocalIds);
    const existing = await this.listMediaForSite(store, localSiteId, mimePrefix);
    for (let i = 0; i < existing.length; i++) {
      const media = existing[i];
      if (media.uploadState === 'UPLOADED' && keep.has(media.localId) === false) {
        const predicates = new relationalStore.RdbPredicates('media_model');
        predicates.equalTo('_id', media.localId);
        await store.delete(predicates);
      }
    }
  }

  async deleteMediaLocal(store: relationalStore.RdbStore, localId: number): Promise<void> {
    const predicates = new relationalStore.RdbPredicates('media_model');
    predicates.equalTo('_id', localId);
    await store.delete(predicates);
  }

  async setUploadState(store: relationalStore.RdbStore, localId: number, state: MediaUploadState): Promise<void> {
    const predicates = new relationalStore.RdbPredicates('media_model');
    predicates.equalTo('_id', localId);
    await store.update({ 'UPLOAD_STATE': state }, predicates);
  }

  async clearStockMedia(store: relationalStore.RdbStore): Promise<void> {
    await store.executeSql('DELETE FROM stock_media');
    await store.executeSql('DELETE FROM stock_media_page');
  }

  async saveStockPage(store: relationalStore.RdbStore, page: number, nextPage: string,
    items: StockMediaRecord[]): Promise<void> {
    const bucket: relationalStore.ValuesBucket = { 'page': page, 'nextPage': nextPage };
    await store.insert('stock_media_page', bucket);
    for (let i = 0; i < items.length; i++) {
      const item = items[i];
      await store.insert('stock_media', {
        'itemId': item.itemId,
        'name': item.name,
        'title': item.title,
        'url': item.url,
        'date': item.date,
        'thumbnail': item.thumbnail
      });
    }
  }

  async listStockMedia(store: relationalStore.RdbStore): Promise<StockMediaRecord[]> {
    const predicates = new relationalStore.RdbPredicates('stock_media');
    const rs = await store.query(predicates);
    const items: StockMediaRecord[] = [];
    try {
      while (rs.goToNextRow()) {
        items.push({
          itemId: rs.getString(rs.getColumnIndex('itemId')),
          name: rs.getString(rs.getColumnIndex('name')),
          title: rs.getString(rs.getColumnIndex('title')),
          url: rs.getString(rs.getColumnIndex('url')),
          date: rs.getString(rs.getColumnIndex('date')),
          thumbnail: rs.getString(rs.getColumnIndex('thumbnail'))
        });
      }
    } finally {
      rs.close();
    }
    return items;
  }

  async latestStockNextPage(store: relationalStore.RdbStore): Promise<StockMediaPageRecord | undefined> {
    const predicates = new relationalStore.RdbPredicates('stock_media_page');
    const rs = await store.query(predicates);
    let best: StockMediaPageRecord | undefined;
    try {
      while (rs.goToNextRow()) {
        const page = rs.getLong(rs.getColumnIndex('page'));
        const nextPage = rs.getString(rs.getColumnIndex('nextPage'));
        if (best === undefined || page > best.page) {
          best = { page, nextPage };
        }
      }
    } finally {
      rs.close();
    }
    return best;
  }
}

export const mediaPersistence: MediaPersistence = new MediaPersistence();