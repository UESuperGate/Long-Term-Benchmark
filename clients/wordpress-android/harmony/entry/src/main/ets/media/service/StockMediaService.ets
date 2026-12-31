import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { mediaPersistence } from '../../persistence/MediaPersistence';
import { StockMediaRecord } from '../../persistence/model/StockMediaRecord';
import { wpMediaNetworkClient } from '../data/WpMediaNetworkClient';
import { PickerMediaItem } from '../viewmodel/MediaPickerPage2ViewModel';

const STOCK_PAGE_SIZE: number = 36;

export interface StockMediaPageResult {
  items: PickerMediaItem[];
  error?: string;
  canLoadMore: boolean;
}

function mapStockRecord(raw: Record<string, Object>): StockMediaRecord {
  const record: StockMediaRecord = {
    itemId: String(raw['ID'] ?? raw['id'] ?? raw['url'] ?? ''),
    name: String(raw['name'] ?? ''),
    title: String(raw['title'] ?? ''),
    url: String(raw['URL'] ?? raw['url'] ?? ''),
    date: String(raw['date'] ?? ''),
    thumbnail: String(raw['thumbnail'] ?? raw['URL'] ?? raw['url'] ?? '')
  };
  return record;
}

function mapPickerItem(r: StockMediaRecord): PickerMediaItem {
  const title = r.title.length > 0 ? r.title : r.name;
  const uri = r.thumbnail.length > 0 ? r.thumbnail : r.url;
  const item: PickerMediaItem = {
    id: r.itemId,
    title,
    uri,
    kind: 'image'
  };
  return item;
}

export class StockMediaService {
  async fetchFirstPage(search: string): Promise<StockMediaPageResult> {
    const store = wordPressRdbStore.rdb();
    await mediaPersistence.clearStockMedia(store);
    if (search.trim().length < 3) {
      const empty: StockMediaPageResult = { items: [], canLoadMore: false };
      return empty;
    }
    return await this.fetchPage(search, '0', true);
  }

  async fetchNextPage(search: string): Promise<StockMediaPageResult> {
    const pageInfo = await mediaPersistence.latestStockNextPage(wordPressRdbStore.rdb());
    const next = pageInfo?.nextPage ?? '';
    if (next.length === 0) {
      const cached: StockMediaPageResult = {
        items: await this.cachedPickerItems(),
        canLoadMore: false
      };
      return cached;
    }
    return await this.fetchPage(search, next, false);
  }

  private async fetchPage(search: string, pageHandle: string, firstPage: boolean): Promise<StockMediaPageResult> {
    const response = await wpMediaNetworkClient.searchStockMedia(search, pageHandle, STOCK_PAGE_SIZE);
    const store = wordPressRdbStore.rdb();
    const records: StockMediaRecord[] = [];
    for (let i = 0; i < response.items.length; i++) {
      records.push(mapStockRecord(response.items[i]));
    }
    const pageNum = firstPage ? 0 : Number(pageHandle) + 1;
    await mediaPersistence.saveStockPage(store, pageNum, response.nextPage, records);
    const result: StockMediaPageResult = {
      items: await this.cachedPickerItems(),
      error: response.error,
      canLoadMore: response.canLoadMore
    };
    return result;
  }

  private async cachedPickerItems(): Promise<PickerMediaItem[]> {
    const records = await mediaPersistence.listStockMedia(wordPressRdbStore.rdb());
    const items: PickerMediaItem[] = [];
    for (let i = 0; i < records.length; i++) {
      items.push(mapPickerItem(records[i]));
    }
    return items;
  }
}

export const stockMediaService: StockMediaService = new StockMediaService();