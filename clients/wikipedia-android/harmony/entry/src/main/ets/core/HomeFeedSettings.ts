import { StateStorage } from './WikiModel';
import { FeedPreference, feedKinds } from './Feed';

/** r/50590 Home Feed settings application body (app/settings +9 under settings/homefeed). */

export type HomePreferenceType = 'COMMUNITY' | 'PERSONALIZED';
export type HomeTab = 'COMMUNITY' | 'FOR_YOU';
export type FeedConfigurationType = 'INTERESTS' | 'READING_HISTORY' | 'LANGUAGES';

export const COMMUNITY_MODULES: string[] = [
  'FEATURED_ARTICLE',
  'TOP_READ',
  'NEWS',
  'ON_THIS_DAY',
  'FEATURED_IMAGE'
];

export const FOR_YOU_MODULES: string[] = [
  'BASED_ON_INTEREST',
  'BECAUSE_YOU_READ',
  'CONTINUE_READING'
];

export const ALL_HOME_MODULES: string[] = COMMUNITY_MODULES.concat(FOR_YOU_MODULES);

/** Maps Android CommunityModuleType names onto existing Explore feedKinds. */
export const COMMUNITY_MODULE_TO_FEED_KIND: Record<string, string> = {
  FEATURED_ARTICLE: 'featured',
  TOP_READ: 'popular',
  NEWS: 'news',
  ON_THIS_DAY: 'onthisday',
  FEATURED_IMAGE: 'picture'
};

export interface HomeFeedPreferences {
  preference: HomePreferenceType;
  hiddenModules: string[];
  exploreFeedUpdatePromptShown: boolean;
  homeSwipeToExplorePromptShown: boolean;
}

export interface HomeFeedPersistence {
  load(): Promise<HomeFeedPreferences>;
  save(value: HomeFeedPreferences): Promise<void>;
}

export interface FeedConfigurationSignals {
  hasInterests: boolean;
  hasReadingHistory: boolean;
}

export interface FeedConfigurationItem {
  type: FeedConfigurationType;
  empty: boolean;
}

export interface ModuleToggleResult {
  preferences: HomeFeedPreferences;
  wouldEmptyGroup: boolean;
  restored?: boolean;
}

export function defaultHomeFeedPreferences(): HomeFeedPreferences {
  return {
    preference: 'COMMUNITY',
    hiddenModules: [],
    exploreFeedUpdatePromptShown: false,
    homeSwipeToExplorePromptShown: false
  };
}

export function normalizeHomeFeedPreferences(raw: Partial<HomeFeedPreferences> | null | undefined): HomeFeedPreferences {
  const base = defaultHomeFeedPreferences();
  if (!raw) return base;
  const preference = raw.preference === 'PERSONALIZED' ? 'PERSONALIZED' : 'COMMUNITY';
  const hidden = Array.isArray(raw.hiddenModules)
    ? raw.hiddenModules.filter((key) => typeof key === 'string' && ALL_HOME_MODULES.includes(key))
    : [];
  return {
    preference,
    hiddenModules: Array.from(new Set(hidden)).sort(),
    exploreFeedUpdatePromptShown: raw.exploreFeedUpdatePromptShown === true,
    homeSwipeToExplorePromptShown: raw.homeSwipeToExplorePromptShown === true
  };
}

export function selectedHomeTab(preference: HomePreferenceType): HomeTab {
  return preference === 'PERSONALIZED' ? 'FOR_YOU' : 'COMMUNITY';
}

export function moduleGroup(key: string): string[] {
  if (COMMUNITY_MODULES.includes(key)) return COMMUNITY_MODULES;
  if (FOR_YOU_MODULES.includes(key)) return FOR_YOU_MODULES;
  return [];
}

export function isModuleVisible(hiddenModules: string[], key: string): boolean {
  return !hiddenModules.includes(key);
}

export function visibleModules(hiddenModules: string[], group: string[]): string[] {
  return group.filter((key) => isModuleVisible(hiddenModules, key));
}

/** Android ForYou/CommunityModulesScreen: turning off the last visible module triggers empty dialog. */
export function wouldEmptyModuleGroup(hiddenModules: string[], key: string): boolean {
  const group = moduleGroup(key);
  if (!group.length || !isModuleVisible(hiddenModules, key)) return false;
  const next = new Set(hiddenModules);
  next.add(key);
  return group.every((entry) => next.has(entry));
}

export function applyModuleVisibility(hiddenModules: string[], key: string, visible: boolean): string[] {
  if (!ALL_HOME_MODULES.includes(key)) throw new Error('Unknown home feed module');
  const next = new Set(hiddenModules);
  if (visible) next.delete(key);
  else next.add(key);
  return Array.from(next).sort();
}

export function feedPreferencesFromHiddenModules(hiddenModules: string[], order: string[] = feedKinds): FeedPreference[] {
  const disabledKinds = new Set<string>();
  hiddenModules.forEach((key) => {
    const kind = COMMUNITY_MODULE_TO_FEED_KIND[key];
    if (kind) disabledKinds.add(kind);
  });
  const kinds = order.filter((kind) => feedKinds.includes(kind));
  const missing = feedKinds.filter((kind) => !kinds.includes(kind));
  return kinds.concat(missing).map((kind) => ({ kind, enabled: !disabledKinds.has(kind) }));
}

export function feedConfigurationItems(signals: FeedConfigurationSignals): FeedConfigurationItem[] {
  return [
    { type: 'INTERESTS', empty: !signals.hasInterests },
    { type: 'READING_HISTORY', empty: !signals.hasReadingHistory },
    { type: 'LANGUAGES', empty: false }
  ];
}

export class MemoryHomeFeedPersistence implements HomeFeedPersistence {
  constructor(private value: HomeFeedPreferences = defaultHomeFeedPreferences()) {}
  async load(): Promise<HomeFeedPreferences> {
    return normalizeHomeFeedPreferences(this.value);
  }
  async save(value: HomeFeedPreferences): Promise<void> {
    this.value = normalizeHomeFeedPreferences(value);
  }
}

export class StorageHomeFeedPersistence implements HomeFeedPersistence {
  constructor(private storage: StateStorage) {}
  async load(): Promise<HomeFeedPreferences> {
    try {
      const raw = await this.storage.read();
      if (!raw) return defaultHomeFeedPreferences();
      return normalizeHomeFeedPreferences(JSON.parse(raw) as Partial<HomeFeedPreferences>);
    } catch (_) {
      return defaultHomeFeedPreferences();
    }
  }
  async save(value: HomeFeedPreferences): Promise<void> {
    await this.storage.write(JSON.stringify(normalizeHomeFeedPreferences(value)));
  }
}

export class HomeFeedSettingsStore {
  private value: HomeFeedPreferences = defaultHomeFeedPreferences();
  constructor(private persistence: HomeFeedPersistence) {}

  preferences(): HomeFeedPreferences {
    return normalizeHomeFeedPreferences(this.value);
  }

  selectedTab(): HomeTab {
    return selectedHomeTab(this.value.preference);
  }

  async refresh(): Promise<HomeFeedPreferences> {
    this.value = await this.persistence.load();
    return this.preferences();
  }

  async setPreference(preference: HomePreferenceType): Promise<HomeFeedPreferences> {
    this.value.preference = preference === 'PERSONALIZED' ? 'PERSONALIZED' : 'COMMUNITY';
    await this.persistence.save(this.value);
    return this.preferences();
  }

  async markExploreFeedUpdatePromptShown(): Promise<HomeFeedPreferences> {
    this.value.exploreFeedUpdatePromptShown = true;
    await this.persistence.save(this.value);
    return this.preferences();
  }

  async markHomeSwipeToExplorePromptShown(): Promise<HomeFeedPreferences> {
    this.value.homeSwipeToExplorePromptShown = true;
    await this.persistence.save(this.value);
    return this.preferences();
  }

  /**
   * Toggle module visibility. When hiding the last module in a group and confirmEmpty is false,
   * the previous visibility is restored (Android Cancel on empty-dialog).
   */
  async toggleModule(key: string, visible: boolean, confirmEmpty: boolean = true): Promise<ModuleToggleResult> {
    const previous = this.value.hiddenModules.slice();
    const empty = !visible && wouldEmptyModuleGroup(previous, key);
    if (empty && !confirmEmpty) {
      return { preferences: this.preferences(), wouldEmptyGroup: true, restored: true };
    }
    this.value.hiddenModules = applyModuleVisibility(previous, key, visible);
    await this.persistence.save(this.value);
    return { preferences: this.preferences(), wouldEmptyGroup: empty, restored: false };
  }

  async resetHiddenModules(): Promise<HomeFeedPreferences> {
    this.value.hiddenModules = [];
    await this.persistence.save(this.value);
    return this.preferences();
  }
}
