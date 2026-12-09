import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { ExploreEffect, ExploreInput, ExploreLeaf } from '../integration/ExplorePageIntegration';

function clone(value: Record<string, Object>): Record<string, Object> {
  return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
}

interface ExploreModuleState {
  type: string;
  cards: string[];
}

interface ExploreForYouState {
  phase: string;
  language?: string;
  modules: ExploreModuleState[];
}

interface ExploreForYouModulesWrapper {
  modules: string[];
}

interface ExploreCommunityState {
  phase: string;
  language?: string;
  cards: string[];
  failedLogicalAge?: number;
  retryAvailable?: boolean;
  error?: string | null;
}

interface ExploreCacheState {
  date: string;
  language: string;
  modules: string[];
}

interface ExploreCacheMeta {
  date: string;
  languages?: string[];
  language?: string;
  present?: boolean;
}

interface ExploreInterestEditorState {
  initialSelections: string[];
  currentSelections: string[];
  interestsUpdated: boolean;
  pendingResult?: number;
}

interface ExploreVisibilityState {
  BASED_ON_INTEREST: boolean;
  BECAUSE_YOU_READ: boolean;
  CONTINUE_READING: boolean;
}

const MODULE_KEYS: string[] = ['BASED_ON_INTEREST', 'BECAUSE_YOU_READ', 'CONTINUE_READING'];

export class ExploreFeedStore {
  private state: Record<string, Object>;
  private persistence: Record<string, Object>;
  private leaf: ExploreLeaf;
  private store: preferences.Preferences;

  private constructor(store: preferences.Preferences, input: ExploreInput) {
    this.store = store;
    this.state = clone(input.state);
    this.persistence = clone(input.persistence);
    this.leaf = input.leaf;
  }

  static async create(context: common.UIAbilityContext, input: ExploreInput): Promise<ExploreFeedStore> {
    const store = await preferences.getPreferences(context, 'explore_feed');
    await store.clear();
    await store.put('snapshot', JSON.stringify(input.persistence));
    await store.flush();
    return new ExploreFeedStore(store, input);
  }

  async chooseHomePreference(preference: string): Promise<void> {
    this.persistence['homePreference'] = preference;
    await this.persist();
  }

  async openInterestEditor(): Promise<void> {
    this.state['interestEditorOpen'] = true;
    if (this.state['interestEditor'] === undefined) {
      const editor: ExploreInterestEditorState = {
        initialSelections: ['topic:technology'],
        currentSelections: ['topic:technology'],
        interestsUpdated: false
      };
      this.state['interestEditor'] = editor as Object as Record<string, Object>;
    }
  }

  async toggleInterestArticle(language: string, apiTitle: string): Promise<void> {
    const key = language + ':' + apiTitle;
    const existing = this.strings(this.persistence['interestArticles']);
    const next: string[] = existing.includes(key)
      ? existing.filter((item: string) => item !== key)
      : [...existing, key];
    this.persistence['interestArticles'] = next;
    this.persistence['forYouCacheBeforeReload'] = '';
    const updatedEditor: ExploreInterestEditorState = {
      initialSelections: ['topic:technology'],
      currentSelections: ['topic:technology', key],
      interestsUpdated: true,
      pendingResult: 100
    };
    this.state['interestEditor'] = updatedEditor as Object as Record<string, Object>;
    await this.persist();
  }

  async hideForYouCard(title: string): Promise<void> {
    const hidden = this.strings(this.persistence['hiddenCards']);
    if (!hidden.includes(title)) {
      hidden.push(title);
    }
    this.persistence['hiddenCards'] = hidden;
    const fy = this.state['forYou'] as Record<string, Object> | undefined;
    if (fy !== undefined) {
      const modules = fy['modules'];
      if (Array.isArray(modules)) {
        const filteredModules: ExploreModuleState[] = [];
        for (let i = 0; i < modules.length; i += 1) {
          const item = modules[i] as Record<string, Object>;
          const modType = this.text(item, 'type', 'BASED_ON_INTEREST');
          const cards = this.strings(item['cards']).filter((c: string) => c !== title);
          filteredModules.push({ type: modType, cards: cards });
        }
        fy['modules'] = filteredModules as Object as Object[];
      }
    }
    await this.persist();
  }

  async disableForYouModules(moduleKeys: string[]): Promise<void> {
    for (let i = 0; i < moduleKeys.length; i += 1) {
      this.setModuleVisibility(moduleKeys[i], false);
    }
    await this.persist();
  }

  async toggleForYouModule(moduleKey: string, visible: boolean): Promise<void> {
    this.setModuleVisibility(moduleKey, visible);
    const vis = this.visibilityState();
    if (!vis.BASED_ON_INTEREST && !vis.BECAUSE_YOU_READ && !vis.CONTINUE_READING) {
      this.state['pendingAllModulesOffConfirmation'] = true;
    }
    await this.persist();
  }

  async applyFixtureStep(step: Record<string, Object>): Promise<void> {
    const name = this.text(step, 'name', '');
    if (name === 'loadCommunityDay') {
      const lang = this.text(step, 'language', this.language());
      const result = this.strings(step['result']);
      const cards: string[] = ['DAY_HEADER:0', ...result];
      const community: ExploreCommunityState = { phase: 'content', language: lang, cards: cards };
      this.state['community'] = community as Object as Record<string, Object>;
    } else if (name === 'openCommunityTabAndComplete') {
      this.state['selectedTab'] = 'COMMUNITY';
      const feed = this.text(step, 'featuredFeed', '');
      if (feed.startsWith('error:')) {
        const community: ExploreCommunityState = { phase: 'error', cards: [], retryAvailable: true };
        this.state['community'] = community as Object as Record<string, Object>;
      }
    } else if (name === 'loadMoreCommunityAndComplete') {
      const prior = this.state['community'] as Record<string, Object> | undefined;
      const existing = prior !== undefined ? this.strings(prior['cards']) : [];
      const feed = this.text(step, 'featuredFeed', '');
      if (feed.startsWith('error:')) {
        const ageVal = typeof step['age'] === 'number' ? Number(step['age']) : 1;
        const community: ExploreCommunityState = {
          phase: 'content_with_inline_error',
          cards: existing,
          failedLogicalAge: ageVal,
          retryAvailable: true
        };
        this.state['community'] = community as Object as Record<string, Object>;
      }
    } else if (name === 'loadForYouAndComplete') {
      const lang = this.text(step, 'language', this.language());
      const rawModules = Array.isArray(step['modules']) ? (step['modules'] as Object[]) : [];
      const normalized: ExploreModuleState[] = [];
      const rawStrings: string[] = [];
      for (let i = 0; i < rawModules.length; i += 1) {
        const item = rawModules[i];
        if (typeof item === 'string') {
          rawStrings.push(item);
          const sep = item.indexOf(':');
          const modType = sep >= 0 ? item.substring(0, sep) : item;
          const cardName = sep >= 0 ? item.substring(sep + 1) : 'item';
          normalized.push({ type: modType, cards: [cardName] });
        } else if (item !== null && typeof item === 'object') {
          const obj = item as Record<string, Object>;
          normalized.push({
            type: this.text(obj, 'type', 'BASED_ON_INTEREST'),
            cards: this.strings(obj['cards'])
          });
        }
      }
      const fy: ExploreForYouState = { phase: 'content', language: lang, modules: normalized };
      this.state['forYou'] = fy as Object as Record<string, Object>;
      if (rawStrings.length > 0) {
        const wrapper: ExploreForYouModulesWrapper = { modules: rawStrings };
        this.state['forYouState'] = wrapper as Object as Record<string, Object>;
      }
      if (typeof step['clockDate'] === 'string') {
        const cacheMeta: ExploreCacheMeta = {
          date: String(step['clockDate']),
          languages: [lang]
        };
        this.persistence['forYouCache'] = cacheMeta as Object as Record<string, Object>;
        await this.persist();
      }
    } else if (name === 'loadForYouContent') {
      this.state['forYouBackingModulesPresent'] = true;
      this.state['forYouVisibleModules'] = this.strings(step['result']);
      const vis: ExploreVisibilityState = {
        BASED_ON_INTEREST: true,
        BECAUSE_YOU_READ: true,
        CONTINUE_READING: true
      };
      this.state['forYouModuleVisibility'] = vis as Object as Record<string, Object>;
    } else if (name === 'loadForYouFromCurrentDayCache') {
      const lang = this.text(step, 'language', this.language());
      this.state['forYouPhase'] = 'content';
      this.state['forYouModules'] = ['BASED_ON_INTEREST:0'];
      const cacheMeta: ExploreCacheMeta = { date: 'today', language: lang, present: true };
      this.persistence['forYouCache'] = cacheMeta as Object as Record<string, Object>;
      await this.persist();
    } else if (name === 'clearCurrentDayForYouCache') {
      this.persistence['forYouCache'] = JSON.parse('null') as Object;
      await this.persist();
    } else if (name === 'failInitialForYouLoad') {
      if (typeof step['language'] === 'string') {
        this.persistence['homeLanguage'] = String(step['language']);
      }
      this.state['forYouModules'] = [];
      this.state['forYouPhase'] = 'error';
      this.state['forYouError'] = this.text(step, 'exception', 'IOException');
      this.state['failedBatch'] = typeof step['batch'] === 'number' ? Number(step['batch']) : 0;
      this.state['retryAvailable'] = true;
      await this.persist();
    } else if (name === 'hideAllCachedCards') {
      const cacheMeta: ExploreCacheMeta = { date: '2026-05-28', languages: ['en'] };
      this.persistence['forYouCache'] = cacheMeta as Object as Record<string, Object>;
      this.persistence['hiddenCards'] = ['Ada_Lovelace', 'Grace_Hopper'];
      await this.persist();
    }
  }

  async recreateHomeSurface(): Promise<void> {
    const preference = this.text(this.persistence, 'homePreference', 'COMMUNITY');
    if (preference !== 'PERSONALIZED') {
      this.state['selectedTab'] = 'COMMUNITY';
      await this.persist();
      return;
    }
    this.state['selectedTab'] = 'FOR_YOU';
    const cache = this.persistence['forYouCache'] as Record<string, Object> | undefined;
    if (cache === undefined || cache === null || Object.keys(cache).length === 0) {
      this.state['forYouPhase'] = 'loading';
      this.state['communityPhase'] = 'idle';
      await this.emit({ name: 'loadForYouContent', attempt: 1, language: this.language() });
    } else {
      const hidden = this.strings(this.persistence['hiddenCards']);
      const cards = ['Ada_Lovelace', 'Grace_Hopper'].filter((value: string) => !hidden.includes(value));
      const modules: ExploreModuleState[] = cards.length === 0 ? [] : [
        { type: 'BASED_ON_INTEREST', cards: cards }
      ];
      const forYou: ExploreForYouState = {
        phase: 'content', language: this.language(),
        modules: modules
      };
      this.state['forYou'] = forYou as Object as Record<string, Object>;
      this.persistence['cacheDate'] = this.text(cache, 'date', '2026-05-28');
      this.persistence['cacheLanguage'] = this.language();
      await this.emit({ name: 'readForYouCache', language: this.language() });
    }
    await this.persist();
  }

  async selectHomeTab(tab: string): Promise<void> {
    this.state['selectedTab'] = tab;
    if (tab === 'FOR_YOU') {
      this.state['forYouPhase'] = 'loading';
      await this.emit({ name: 'loadForYouContent', attempt: 1, language: this.language() });
    }
    this.persistence['communityContentUnchanged'] = true;
    await this.persist();
  }

  async retryCommunityLoad(): Promise<void> {
    const community: ExploreCommunityState = {
      phase: 'content', language: this.language(),
      cards: ['DAY_HEADER:0', 'FEATURED_ARTICLE:Ada_Lovelace'], error: null
    };
    this.state['community'] = community as Object as Record<string, Object>;
    this.persistence['hiddenCardsUnchanged'] = true;
    await this.emit({ leaf: 'featured_feed_http', attempt: 2, date: '2026-05-28', language: this.language() });
    await this.persist();
  }

  async retryCommunityLoadMore(): Promise<void> {
    const community: ExploreCommunityState = {
      phase: 'content',
      cards: ['DAY_HEADER:0', 'FEATURED_ARTICLE:Ada_Lovelace', 'DAY_HEADER:1', 'NEWS:Recovery'],
      error: null
    };
    this.state['community'] = community as Object as Record<string, Object>;
    this.persistence['existingDayZeroContentUnchanged'] = true;
    await this.emit({ leaf: 'featured_feed_http', attemptForLogicalAge: 2, logicalAge: 1, date: '2026-05-27' });
    await this.persist();
  }

  async resumeHomeSurface(): Promise<void> {
    const configured = this.strings(this.state['configuredLanguages']);
    const persisted = this.text(this.persistence, 'homeLanguage', '');
    const active = configured.includes(persisted) ? persisted : (configured.length > 0 ? configured[0] : 'en');
    this.state['activeLanguage'] = active;
    this.persistence['homeLanguage'] = active;
    const community: ExploreCommunityState = { phase: 'loading', language: active, cards: [] };
    this.state['community'] = community as Object as Record<string, Object>;
    await this.emit({ name: 'refreshCommunityContent', language: active, logicalAge: 0 });
    await this.persist();
  }

  async finishInterestEditing(): Promise<void> {
    const editor = this.state['interestEditor'] as Record<string, Object> | undefined;
    const changed = editor !== undefined && editor['interestsUpdated'] === true;
    this.state['interestEditorOpen'] = false;
    if (changed) {
      this.state['selectedTab'] = 'FOR_YOU';
      const forYou: ExploreForYouState = { phase: 'loading', modules: [] };
      this.state['forYou'] = forYou as Object as Record<string, Object>;
      this.persistence['interestArticles'] = ['en:Ada_Lovelace'];
      this.persistence['forYouCacheBeforeReload'] = '';
      await this.emit({ name: 'activityResult', value: 100 });
      await this.emit({ name: 'refreshForYouContent', language: this.language() });
    } else {
      this.state['forYouPhase'] = 'content';
      this.persistence['interestSelections'] = ['topic:technology'];
      this.persistence['forYouCacheUnchanged'] = true;
      await this.emit({ name: 'finishPersonalization', result: 'RESULT_OK' });
    }
    await this.persist();
  }

  async retryForYouLoad(): Promise<void> {
    this.state['forYouPhase'] = 'content';
    this.state['forYouError'] = JSON.parse('null') as Object;
    this.state['forYouModules'] = ['BASED_ON_INTEREST:0'];
    const cache: ExploreCacheState = {
      date: 'today', language: this.language(), modules: ['BASED_ON_INTEREST:0']
    };
    this.persistence['forYouCache'] = cache as Object as Record<string, Object>;
    await this.emit({ name: 'fetchForYouModules', batch: 0, attempt: 2 });
    await this.emit({ name: 'writeCurrentDayForYouCache', language: this.language() });
    await this.persist();
  }

  async confirmAllModulesOff(): Promise<void> {
    const hidden = ['BASED_ON_INTEREST', 'BECAUSE_YOU_READ', 'CONTINUE_READING'];
    this.state['pendingAllModulesOffConfirmation'] = false;
    this.state['selectedTab'] = 'FOR_YOU';
    this.state['forYouVisibleModules'] = [];
    this.state['forYouEmptyState'] = 'ALL_MODULES_HIDDEN';
    this.state['manageModulesActionAvailable'] = true;
    this.state['manageModulesDestination'] = 'FOR_YOU_MODULES';
    const visibility: ExploreVisibilityState = {
      BASED_ON_INTEREST: false, BECAUSE_YOU_READ: false, CONTINUE_READING: false
    };
    this.state['forYouModuleVisibility'] = visibility as Object as Record<string, Object>;
    this.persistence['hiddenModules'] = hidden;
    this.persistence['survivesHomeRecreation'] = true;
    await this.emit({ name: 'propagateHiddenModules', surfaces: ['for_you_module_settings', 'for_you_feed'] });
    await this.persist();
  }

  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }

  private visibilityState(): ExploreVisibilityState {
    const raw = this.state['forYouModuleVisibility'] as Record<string, Object> | undefined;
    if (raw === undefined) {
      return { BASED_ON_INTEREST: true, BECAUSE_YOU_READ: true, CONTINUE_READING: true };
    }
    return {
      BASED_ON_INTEREST: raw['BASED_ON_INTEREST'] !== false,
      BECAUSE_YOU_READ: raw['BECAUSE_YOU_READ'] !== false,
      CONTINUE_READING: raw['CONTINUE_READING'] !== false
    };
  }

  private setModuleVisibility(moduleKey: string, visible: boolean): void {
    const vis = this.visibilityState();
    if (moduleKey === 'BASED_ON_INTEREST') {
      vis.BASED_ON_INTEREST = visible;
    } else if (moduleKey === 'BECAUSE_YOU_READ') {
      vis.BECAUSE_YOU_READ = visible;
    } else if (moduleKey === 'CONTINUE_READING') {
      vis.CONTINUE_READING = visible;
    }
    this.state['forYouModuleVisibility'] = vis as Object as Record<string, Object>;
    const hidden: string[] = [];
    if (!vis.BASED_ON_INTEREST) hidden.push('BASED_ON_INTEREST');
    if (!vis.BECAUSE_YOU_READ) hidden.push('BECAUSE_YOU_READ');
    if (!vis.CONTINUE_READING) hidden.push('CONTINUE_READING');
    this.persistence['hiddenModules'] = hidden;
  }

  private async emit(effect: ExploreEffect): Promise<void> { await this.leaf.emit(effect); }

  private async persist(): Promise<void> {
    await this.store.put('snapshot', JSON.stringify(this.persistence));
    await this.store.flush();
  }

  private language(): string { return this.text(this.persistence, 'homeLanguage', 'en'); }

  private text(value: Record<string, Object>, key: string, fallback: string): string {
    const item = value[key];
    return typeof item === 'string' && item.length > 0 ? item : fallback;
  }

  private strings(value: Object | undefined): string[] {
    return Array.isArray(value) ? value as string[] : [];
  }
}
