export interface StickerPackRecord {
  packId: string;
  title: string;
  author: string;
  installed: boolean;
  stickerIds: string[];
}

export class StickerPackRepository {
  private static readonly cache: Map<string, StickerPackRecord> = new Map();

  static parsePackIdFromUri(uri: string): string | undefined {
    const match = uri.match(/pack[_/]([A-Za-z0-9_-]+)/i);
    return match !== null && match.length > 1 ? match[1] : undefined;
  }

  static async loadPack(packId: string): Promise<StickerPackRecord | undefined> {
    if (StickerPackRepository.cache.has(packId)) {
      return StickerPackRepository.cache.get(packId);
    }
    const record: StickerPackRecord = {
      packId,
      title: packId,
      author: '',
      installed: false,
      stickerIds: Array.from({ length: 12 }, (_, index) => `${packId}_${index}`),
    };
    StickerPackRepository.cache.set(packId, record);
    return record;
  }

  static async installPack(packId: string): Promise<void> {
    const pack = await StickerPackRepository.loadPack(packId);
    if (pack !== undefined) {
      pack.installed = true;
      StickerPackRepository.cache.set(packId, pack);
    }
  }
}