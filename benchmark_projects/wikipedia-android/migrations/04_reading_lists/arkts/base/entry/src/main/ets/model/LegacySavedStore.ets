import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { SavedInput } from '../integration/SavedPageIntegration';

function clone(value: Record<string, Object>): Record<string, Object> {
  return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
}

interface LegacyListItem {
  title: string;
  isDefault: boolean;
  articles?: string[];
}

interface LegacyCollectionItem {
  title: string;
  isDefault: boolean;
  collectionId?: string;
}

export class LegacySavedStore {
  private state: Record<string, Object>;
  private persistence: Record<string, Object>;
  private store: preferences.Preferences;

  private constructor(store: preferences.Preferences, input: SavedInput) {
    this.store = store;
    this.state = clone(input.state);
    this.persistence = clone(input.persistence);
  }

  static async create(context: common.UIAbilityContext, input: SavedInput): Promise<LegacySavedStore> {
    const store = await preferences.getPreferences(context, 'saved_surface');
    await store.clear();
    await store.put('snapshot', JSON.stringify(input.persistence));
    await store.flush();
    return new LegacySavedStore(store, input);
  }

  async applyFixtureStep(step: Record<string, Object>): Promise<void> {
    const name = typeof step['name'] === 'string' ? String(step['name']) : '';
    if (name === 'createCollection') {
      const title = String(step['title'] ?? '');
      const cols = Array.isArray(this.persistence['roomCollections'])
        ? (this.persistence['roomCollections'] as LegacyCollectionItem[]).slice()
        : [];
      if (!cols.some((c: LegacyCollectionItem) => c.title === title)) {
        cols.push({ title: title, isDefault: false, collectionId: 'observed-created-' + title + '-id' });
      }
      this.persistence['roomCollections'] = cols as Object;
      const lists = Array.isArray(this.state['roomLists'])
        ? (this.state['roomLists'] as LegacyListItem[]).slice()
        : [];
      if (!lists.some((l: LegacyListItem) => l.title === title)) {
        lists.push({ title: title, isDefault: false, articles: [] });
      }
      this.state['roomLists'] = lists as Object;
      await this.store.put('snapshot', JSON.stringify(this.persistence));
      await this.store.flush();
    }
  }

  async openSavedSurface(): Promise<void> {}
  async selectSavedTab(_tab: string): Promise<void> {}
  async enterSavedSearchQuery(_query: string, _elapsedMillis: number): Promise<void> {}
  async selectArticleFilter(_filter: string): Promise<void> {}
  async selectAllVisibleRows(): Promise<void> {}
  async openSaveArticleSheet(): Promise<void> {}
  async cancelUnsaveConfirmation(): Promise<void> {}
  async undoArticleDeletion(): Promise<void> {}
  async resumeQueuedCollectionToggle(): Promise<void> {}
  async retryPullToRefreshAndCompleteSync(): Promise<void> {}
  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }
}
