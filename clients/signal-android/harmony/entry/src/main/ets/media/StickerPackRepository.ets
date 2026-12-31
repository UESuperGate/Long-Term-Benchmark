export interface StickerPackInfo {
  packId: string;
  title: string;
  author: string;
  stickerIds: string[];
  installed: boolean;
  official: boolean;
}

export class StickerPackRepository {
  static async loadFromPackId(packId: string): Promise<StickerPackInfo | undefined> {
    if (packId.length === 0) {
      return undefined;
    }
    const stickerIds: string[] = [];
    for (let i = 0; i < 12; i++) {
      stickerIds.push(`${packId}_${i}`);
    }
    return {
      packId,
      title: packId,
      author: 'Signal',
      stickerIds,
      installed: false,
      official: packId.startsWith('signal_'),
    };
  }

  static async installPack(packId: string): Promise<void> {
    console.info(`[StickerPackRepository] install ${packId}`);
  }

  static async uninstallPack(packId: string): Promise<void> {
    console.info(`[StickerPackRepository] remove ${packId}`);
  }
}