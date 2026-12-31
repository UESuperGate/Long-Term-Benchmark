import { SignalDatabase } from '../persistence/SignalDatabase';
import { StickerPackRow } from '../persistence/SignalDatabaseTables';
import { SignalHttpClient } from '../transport/SignalHttpClient';
import { AppDependencies } from '../account/AppDependencies';

const STICKER_CDN = 'https://cdn.signal.org';

export type StickerDownloadState = 'idle' | 'downloading' | 'downloaded';

export interface StickerPackUiModel {
  row: StickerPackRow;
  downloadState: StickerDownloadState;
}

export class StickerManagementRepository {
  private readonly downloadState: Map<string, StickerDownloadState> = new Map();

  async loadPacks(): Promise<StickerPackUiModel[]> {
    const db = SignalDatabase.get();
    await db.stickerPacks.seedDefaultsIfEmpty();
    await db.stickerPacks.deleteOrphanedPacks();
    const rows = await db.stickerPacks.observeAll();
    return rows.map((row) => ({
      row,
      downloadState: row.installed ? 'downloaded'
        : (this.downloadState.get(row.packId) ?? 'idle'),
    }));
  }

  async installPack(packId: string): Promise<void> {
    this.downloadState.set(packId, 'downloading');
    const db = SignalDatabase.get();
    await db.stickerPacks.setInstalled(packId, true);
    try {
      const client = new SignalHttpClient(AppDependencies.getAppVersion());
      await client.getText(`${STICKER_CDN}/stickers/${packId}/manifest.proto`);
    } catch (_err) {
      await db.stickerPacks.setInstalled(packId, false);
      this.downloadState.set(packId, 'idle');
      return;
    }
    this.downloadState.set(packId, 'downloaded');
  }

  async uninstall(packIds: string[]): Promise<void> {
    await SignalDatabase.get().stickerPacks.uninstallPacks(packIds);
    for (const id of packIds) {
      this.downloadState.set(id, 'idle');
    }
  }

  async hidePack(packId: string): Promise<void> {
    await SignalDatabase.get().stickerPacks.hidePack(packId);
    this.downloadState.delete(packId);
  }

  async unhidePack(packId: string): Promise<void> {
    await SignalDatabase.get().stickerPacks.unhidePack(packId);
  }

  async updateOrder(orderedIds: string[]): Promise<void> {
    await SignalDatabase.get().stickerPacks.updatePositions(orderedIds);
  }
}