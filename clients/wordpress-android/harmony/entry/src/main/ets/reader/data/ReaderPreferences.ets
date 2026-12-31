import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const KEY_DISCOVER_TAB: string = 'READER_DISCOVER_SELECTED_SUB_TAB_INDEX';
const KEY_READER_FEED: string = 'READER_SELECTED_FEED';

export class ReaderPreferences {
  static async getDiscoverTabIndex(defaultValue: number = 0): Promise<number> {
    return await appPreferencesStore.getNumber(KEY_DISCOVER_TAB, defaultValue);
  }

  static async setDiscoverTabIndex(index: number): Promise<void> {
    await appPreferencesStore.setNumber(KEY_DISCOVER_TAB, index);
  }

  static async getSelectedFeed(defaultValue: string = 'discover'): Promise<string> {
    return await appPreferencesStore.getString(KEY_READER_FEED, defaultValue);
  }

  static async setSelectedFeed(feed: string): Promise<void> {
    await appPreferencesStore.setString(KEY_READER_FEED, feed);
  }
}