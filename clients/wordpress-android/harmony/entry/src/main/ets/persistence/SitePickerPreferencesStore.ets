import { appPreferencesStore } from './AppPreferencesStore';

const KEY_PINNED: string = 'choose_site_pinned_ids';
const KEY_RECENT: string = 'choose_site_recent_ids';

export class SitePickerPreferencesStore {
  async getPinnedIds(): Promise<number[]> {
    return await SitePickerPreferencesStore.readIdList(KEY_PINNED);
  }

  async getRecentIds(): Promise<number[]> {
    return await SitePickerPreferencesStore.readIdList(KEY_RECENT);
  }

  async setPinnedIds(ids: number[]): Promise<void> {
    await appPreferencesStore.setString(KEY_PINNED, JSON.stringify(ids));
  }

  async setRecentIds(ids: number[]): Promise<void> {
    await appPreferencesStore.setString(KEY_RECENT, JSON.stringify(ids));
  }

  async recordRecentSelection(localId: number): Promise<void> {
    const recent = await this.getRecentIds();
    const without = recent.filter((id: number) => id !== localId);
    without.unshift(localId);
    await this.setRecentIds(without.slice(0, 8));
  }

  private static async readIdList(key: string): Promise<number[]> {
    const raw = await appPreferencesStore.getString(key, '[]');
    try {
      const parsed = JSON.parse(raw) as number[];
      return Array.isArray(parsed) ? parsed : [];
    } catch (_e) {
      return [];
    }
  }
}

export const sitePickerPreferencesStore: SitePickerPreferencesStore = new SitePickerPreferencesStore();