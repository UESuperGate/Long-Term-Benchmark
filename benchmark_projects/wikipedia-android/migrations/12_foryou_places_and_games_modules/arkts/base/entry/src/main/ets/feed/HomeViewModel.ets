import { Constants } from '../Constants';
import { ServiceFactory } from '../dataclient/ServiceFactory';
import { WikiSite } from '../dataclient/WikiSite';
import { PageTitle } from '../page/PageTitle';
import { Cancellable, FeedPageModel, Task } from '../sdk/Sdk';
import { Prefs } from '../settings/Prefs';
import { SettingsRepository } from '../settings/SettingsRepository';
import { ForYouModuleType, ForYouModuleTypeEntry } from '../settings/homefeed/ForYouModulesScreen';
import { WikipediaApp } from '../WikipediaApp';
import { BasedOnInterestCard, ForYouCard } from './model/Card';
import { HomePreferenceType } from './personalization/homepreference/HomePreferenceType';

export enum HomeTab {
  COMMUNITY = 'COMMUNITY',
  FOR_YOU = 'FOR_YOU'
}

export enum FeedEmptyState {
  ALL_MODULES_HIDDEN = 'ALL_MODULES_HIDDEN',
  NO_DATA = 'NO_DATA'
}

export class ForYouModule {
  readonly kind: string;
  readonly age: number;
  readonly index: number;
  readonly cards: ForYouCard[];
  readonly moduleKeyValue: string;

  constructor(kind: string, age: number, index: number, cards: ForYouCard[], moduleKeyValue: string) {
    this.kind = kind;
    this.age = age;
    this.index = index;
    this.cards = cards;
    this.moduleKeyValue = moduleKeyValue;
  }

  withCards(cards: ForYouCard[]): ForYouModule {
    return new ForYouModule(this.kind, this.age, this.index, cards, this.moduleKeyValue);
  }

  moduleKey(): string {
    return this.moduleKeyValue;
  }
}

export class ForYouContentState {
  readonly modules: ForYouModule[];
  readonly wikiSite: WikiSite;
  readonly isInitialLoading: boolean;
  readonly error: string | null;
  readonly isInterestModuleHidden: boolean;
  readonly emptyState: FeedEmptyState | null;

  constructor(
    modules: ForYouModule[] = [],
    wikiSite: WikiSite = WikiSite.forLanguageCode(Prefs.getHomeLanguageCode()),
    isInitialLoading: boolean = false,
    error: string | null = null,
    isInterestModuleHidden: boolean = false,
    emptyState: FeedEmptyState | null = null
  ) {
    this.modules = modules;
    this.wikiSite = wikiSite;
    this.isInitialLoading = isInitialLoading;
    this.error = error;
    this.isInterestModuleHidden = isInterestModuleHidden;
    this.emptyState = emptyState;
  }
}

class ViewModelSub implements Cancellable {
  private readonly listener: Task;
  private readonly all: Task[];

  constructor(listener: Task, all: Task[]) {
    this.listener = listener;
    this.all = all;
  }

  cancel(): void {
    const idx = this.all.indexOf(this.listener);
    if (idx >= 0) {
      this.all.splice(idx, 1);
    }
  }
}

export class HomeViewModel {
  wikiSite: WikiSite = WikiSite.forLanguageCode(Prefs.getHomeLanguageCode());
  selectedTab: HomeTab =
    Prefs.getHomePreferenceSelection() === HomePreferenceType.PERSONALIZED ? HomeTab.FOR_YOU : HomeTab.COMMUNITY;

  private rawForYouModules: ForYouModule[] = [];
  private isInitialLoading: boolean = false;
  private forYouError: string | null = null;
  private hiddenModules: string[] = [];
  private forYouBatchIndex: number = 0;
  private listeners: Task[] = [];
  private hiddenModulesSub: Cancellable | null = null;

  forYouState: ForYouContentState = new ForYouContentState([], this.wikiSite);

  constructor() {
    this.hiddenModulesSub = SettingsRepository.observeHiddenModules((items: string[]) => {
      this.hiddenModules = items;
      this.recomputeForYouState();
    });
    if (this.selectedTab === HomeTab.FOR_YOU) {
      this.loadForYouContent();
    }
  }

  observe(listener: Task): Cancellable {
    this.listeners.push(listener);
    listener();
    return new ViewModelSub(listener, this.listeners);
  }

  private recomputeForYouState(): void {
    const visibleModules = this.rawForYouModules.filter(
      (m: ForYouModule) => this.hiddenModules.indexOf(m.moduleKey()) < 0
    );
    const areAllModulesHidden = ForYouModuleType.entries().every(
      (entry: ForYouModuleTypeEntry) => this.hiddenModules.indexOf(entry.key) >= 0
    );
    const isInterestModuleHidden = this.hiddenModules.indexOf(ForYouModuleType.BASED_ON_INTEREST.key) >= 0;
    let emptyState: FeedEmptyState | null = null;
    if (areAllModulesHidden) {
      emptyState = FeedEmptyState.ALL_MODULES_HIDDEN;
    } else if (!this.isInitialLoading && this.forYouError === null && visibleModules.length === 0) {
      emptyState = FeedEmptyState.NO_DATA;
    }
    this.forYouState = new ForYouContentState(
      visibleModules,
      this.wikiSite,
      this.isInitialLoading,
      this.forYouError,
      isInterestModuleHidden,
      emptyState
    );
    const copy = this.listeners.slice();
    for (let i = 0; i < copy.length; i++) {
      copy[i]();
    }
  }

  selectTab(tab: HomeTab): void {
    this.selectedTab = tab;
    if (tab === HomeTab.FOR_YOU && this.rawForYouModules.length === 0 && !this.isInitialLoading) {
      this.loadForYouContent();
    } else {
      this.recomputeForYouState();
    }
  }

  updateLanguage(langCode: string): void {
    this.wikiSite = WikiSite.forLanguageCode(langCode);
    Prefs.setHomeLanguageCode(langCode);
    if (this.selectedTab === HomeTab.FOR_YOU) {
      this.refreshForYouContent();
    } else {
      this.recomputeForYouState();
    }
  }

  refreshForYouContent(): void {
    this.forYouBatchIndex = 0;
    this.rawForYouModules = [];
    this.forYouError = null;
    this.loadForYouContent();
  }

  loadForYouContent(): void {
    if (this.isInitialLoading) {
      return;
    }
    const rawTopics = WikipediaApp.getInstance().database.topicInterestDao().getAllRandom();
    const seenIds: string[] = [];
    const topics: string[] = [];
    for (let i = 0; i < rawTopics.length && topics.length < 5; i++) {
      if (seenIds.indexOf(rawTopics[i].topicId) < 0) {
        seenIds.push(rawTopics[i].topicId);
        topics.push(rawTopics[i].topicId);
      }
    }
    if (topics.length === 0) {
      this.rawForYouModules = [];
      this.isInitialLoading = false;
      this.forYouError = null;
      this.recomputeForYouState();
      return;
    }
    this.isInitialLoading = true;
    this.forYouError = null;
    this.recomputeForYouState();

    const loaded: ForYouModule[] = [];
    let remaining = topics.length;
    const site = this.wikiSite;
    const age = this.forYouBatchIndex;
    for (let idx = 0; idx < topics.length; idx++) {
      const topicId = topics[idx];
      const modIndex = idx;
      ServiceFactory.get(site).getArticlesByTopic(topicId, 20, (pages: FeedPageModel[] | null, error: Error | null) => {
        if (site.languageCode !== this.wikiSite.languageCode) {
          return;
        }
        if (error !== null) {
          this.forYouError = error.message;
        } else if (pages !== null) {
          const cards: ForYouCard[] = [];
          for (let j = 0; j < pages.length && cards.length < Constants.SUGGESTION_REQUEST_ITEMS; j++) {
            const page = pages[j];
            const title = new PageTitle(
              page.title,
              site,
              page.thumbUrl,
              page.description,
              page.displayTitle,
              page.extract
            );
            cards.push(new BasedOnInterestCard(title, topicId));
          }
          if (cards.length > 0) {
            loaded.push(new ForYouModule('BASED_ON_INTEREST', age, modIndex, cards, ForYouModuleType.BASED_ON_INTEREST.key));
          }
        }
        remaining -= 1;
        if (remaining === 0) {
          this.isInitialLoading = false;
          this.forYouBatchIndex += 1;
          loaded.sort((a: ForYouModule, b: ForYouModule) => a.index - b.index);
          this.rawForYouModules = loaded;
          this.recomputeForYouState();
        }
      });
    }
  }

  hideForYouCard(card: ForYouCard): void {
    const updated: ForYouModule[] = [];
    for (let i = 0; i < this.rawForYouModules.length; i++) {
      const mod = this.rawForYouModules[i];
      const filtered = mod.cards.filter((c: ForYouCard) => c.hideKey() !== card.hideKey());
      if (filtered.length > 0) {
        updated.push(mod.withCards(filtered));
      }
    }
    this.rawForYouModules = updated;
    this.recomputeForYouState();
  }

  hideModule(moduleKey: string): void {
    SettingsRepository.addHiddenModule(moduleKey);
  }

  restoreModule(moduleKey: string): void {
    SettingsRepository.removeHiddenModule(moduleKey);
  }

  cleanup(): void {
    if (this.hiddenModulesSub !== null) {
      this.hiddenModulesSub.cancel();
    }
  }
}
