import { Constants } from '../Constants';
import { ServiceFactory } from '../dataclient/ServiceFactory';
import { WikiSite } from '../dataclient/WikiSite';
import { WikiGameEntry, WikiGames } from '../games/WikiGames';
import { OnThisDayGameProvider } from '../games/onthisday/OnThisDayGameProvider';
import { PageTitle } from '../page/PageTitle';
import { Cancellable, FeedPageModel, GeoPageModel, Task } from '../sdk/Sdk';
import { Prefs } from '../settings/Prefs';
import { SettingsRepository } from '../settings/SettingsRepository';
import { ForYouModuleType, ForYouModuleTypeEntry } from '../settings/homefeed/ForYouModulesScreen';
import { GeoUtil } from '../util/GeoUtil';
import { WikipediaApp } from '../WikipediaApp';
import {
  BasedOnInterestCard, ForYouCard, GamesModulePromptCard, PlacesOfInterestCard, WikiGameCard
} from './model/Card';
import { HomePreferenceType } from './personalization/homepreference/HomePreferenceType';
import { OnThisDayCardGameState, OnThisDayWikiGame } from './wikigames/WikiGame';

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
  readonly hasLocationPermission: boolean;
  readonly isLoading: boolean;

  constructor(
    kind: string,
    age: number,
    index: number,
    cards: ForYouCard[],
    moduleKeyValue: string,
    hasLocationPermission: boolean = false,
    isLoading: boolean = false
  ) {
    this.kind = kind;
    this.age = age;
    this.index = index;
    this.cards = cards;
    this.moduleKeyValue = moduleKeyValue;
    this.hasLocationPermission = hasLocationPermission;
    this.isLoading = isLoading;
  }

  withCards(cards: ForYouCard[]): ForYouModule {
    return new ForYouModule(
      this.kind,
      this.age,
      this.index,
      cards,
      this.moduleKeyValue,
      this.hasLocationPermission,
      this.isLoading
    );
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
  private placesModule: ForYouModule | null = null;
  private gameModule: ForYouModule | null = null;
  private isInitialLoading: boolean = false;
  private forYouError: string | null = null;
  private hiddenModules: string[] = [];
  private hiddenCards: string[] = [];
  private forYouBatchIndex: number = 0;
  private placesGeneration: number = 0;
  private gamesGeneration: number = 0;
  private initialized: boolean = false;

  private listeners: Task[] = [];
  private hiddenModulesSub: Cancellable | null = null;
  private hiddenCardsSub: Cancellable | null = null;
  private locationSub: Cancellable | null = null;
  private permissionSub: Cancellable | null = null;
  private gameHistorySub: Cancellable | null = null;

  forYouState: ForYouContentState = new ForYouContentState([], this.wikiSite);

  constructor() {
    SettingsRepository.migrateLegacyHiddenCards();
    this.hiddenModulesSub = SettingsRepository.observeHiddenModules((items: string[]) => {
      this.hiddenModules = items;
      if (this.initialized) {
        this.recomputeForYouState();
      }
    });
    this.hiddenCardsSub = SettingsRepository.observeHiddenCards((items: string[]) => {
      this.hiddenCards = items;
      if (this.initialized) {
        this.recomputeForYouState();
      }
    });
    if (this.selectedTab === HomeTab.FOR_YOU) {
      this.loadForYouContent();
    }
    this.locationSub = Prefs.observePlacesLastLocation(() => {
      if (this.initialized) {
        this.reloadPlacesModule();
      }
    });
    this.permissionSub = WikipediaApp.getInstance().permissions.observeLocationPermission(() => {
      if (this.initialized) {
        this.reloadPlacesModule();
      }
    });
    this.initialized = true;
    this.reloadPlacesModule();
    this.subscribeGameModule();
  }

  observe(listener: Task): Cancellable {
    this.listeners.push(listener);
    listener();
    return new ViewModelSub(listener, this.listeners);
  }

  private recomputeForYouState(): void {
    const combined: ForYouModule[] = this.rawForYouModules.slice();
    if (this.placesModule !== null) {
      combined.push(this.placesModule);
    }
    if (this.gameModule !== null) {
      combined.push(this.gameModule);
    }
    combined.sort((a: ForYouModule, b: ForYouModule) =>
      ForYouModuleType.ordinalOf(a.moduleKey()) - ForYouModuleType.ordinalOf(b.moduleKey())
    );
    const visibleModules: ForYouModule[] = [];
    for (let i = 0; i < combined.length; i++) {
      const mod = combined[i];
      if (this.hiddenModules.indexOf(mod.moduleKey()) >= 0) {
        continue;
      }
      const visibleCards = mod.cards.filter((c: ForYouCard) => this.hiddenCards.indexOf(c.hideKey()) < 0);
      if (mod.cards.length > 0 && visibleCards.length === 0) {
        continue;
      }
      visibleModules.push(mod.withCards(visibleCards));
    }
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
    const changed = this.wikiSite.languageCode !== langCode;
    this.wikiSite = WikiSite.forLanguageCode(langCode);
    Prefs.setHomeLanguageCode(langCode);
    if (this.selectedTab === HomeTab.FOR_YOU) {
      this.forYouBatchIndex = 0;
      this.rawForYouModules = [];
      this.forYouError = null;
      this.loadForYouContent();
    } else {
      this.recomputeForYouState();
    }
    if (changed) {
      this.reloadPlacesModule();
      this.subscribeGameModule();
    }
  }

  refreshForYouContent(): void {
    this.forYouBatchIndex = 0;
    this.rawForYouModules = [];
    this.forYouError = null;
    this.loadForYouContent();
    this.reloadPlacesModule();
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

  reloadPlacesModule(): void {
    this.placesGeneration += 1;
    const generation = this.placesGeneration;
    if (!this.hasLocationPermission()) {
      this.placesModule = new ForYouModule('PLACES_OF_INTEREST', 0, 0, [], ForYouModuleType.PLACES_OF_INTEREST.key, false, false);
      this.recomputeForYouState();
      return;
    }
    const location = Prefs.getPlacesLastLocationAndZoomLevel();
    if (location === null) {
      this.placesModule = new ForYouModule('PLACES_OF_INTEREST', 0, 0, [], ForYouModuleType.PLACES_OF_INTEREST.key, false, false);
      this.recomputeForYouState();
      return;
    }
    this.placesModule = new ForYouModule('PLACES_OF_INTEREST', 0, 0, [], ForYouModuleType.PLACES_OF_INTEREST.key, true, true);
    this.recomputeForYouState();

    const site = this.wikiSite;
    const coordinates = `${location.latitude}|${location.longitude}`;
    ServiceFactory.get(site).getGeoSearchWithExtracts(
      coordinates,
      Constants.PLACES_SEARCH_RADIUS_METERS,
      Constants.PLACES_ARTICLES_REQUEST_LIMIT,
      (pages: GeoPageModel[] | null, error: Error | null) => {
        if (generation !== this.placesGeneration) {
          return;
        }
        if (error !== null || pages === null) {
          this.placesModule = null;
          this.recomputeForYouState();
          return;
        }
        const withCoords = pages.filter((p: GeoPageModel) => p.coordinates !== null && p.coordinates.length > 0);
        withCoords.sort((a: GeoPageModel, b: GeoPageModel) => {
          const ca = a.coordinates![0];
          const cb = b.coordinates![0];
          return GeoUtil.distanceMeters(location.latitude, location.longitude, ca.lat, ca.lon) -
            GeoUtil.distanceMeters(location.latitude, location.longitude, cb.lat, cb.lon);
        });
        const cards: ForYouCard[] = [];
        for (let i = 0; i < withCoords.length; i++) {
          const p = withCoords[i];
          const coord = p.coordinates![0];
          const title = new PageTitle(p.title, site, p.thumbUrl, p.description, p.displayTitle, p.extract);
          const distance = GeoUtil.getDistanceWithUnit(
            location.latitude,
            location.longitude,
            coord.lat,
            coord.lon,
            WikipediaApp.getInstance().localeCountry
          );
          cards.push(new PlacesOfInterestCard(title, distance));
        }
        if (cards.length === 0) {
          this.placesModule = null;
        } else {
          this.placesModule = new ForYouModule('PLACES_OF_INTEREST', 0, 0, cards, ForYouModuleType.PLACES_OF_INTEREST.key, true, false);
        }
        this.recomputeForYouState();
      }
    );
  }

  private subscribeGameModule(): void {
    if (this.gameHistorySub !== null) {
      this.gameHistorySub.cancel();
      this.gameHistorySub = null;
    }
    this.gamesGeneration += 1;
    const generation = this.gamesGeneration;
    const site = this.wikiSite;
    const supportedGames = this.getSupportedGames(site.languageCode);
    if (supportedGames.length === 0) {
      this.gameModule = null;
      this.recomputeForYouState();
      return;
    }
    const today = WikipediaApp.getInstance().dateProvider.today();
    this.gameHistorySub = WikipediaApp.getInstance().database.dailyGameHistoryDao().findGameHistoryByDateFlow(
      WikiGames.WHICH_CAME_FIRST.ordinal,
      site.languageCode,
      today.year,
      today.month,
      today.day,
      () => {
        if (generation !== this.gamesGeneration || site.languageCode !== this.wikiSite.languageCode) {
          return;
        }
        this.buildGameModule(site, supportedGames, generation);
      }
    );
  }

  private buildGameModule(site: WikiSite, supportedGames: WikiGameEntry[], generation: number): void {
    const today = WikipediaApp.getInstance().dateProvider.today();
    const mm = today.month < 10 ? `0${today.month}` : `${today.month}`;
    const dd = today.day < 10 ? `0${today.day}` : `${today.day}`;
    const dateString = `${today.year}-${mm}-${dd}`;
    this.gameModule = new ForYouModule('GAMES', 0, 0, [], ForYouModuleType.GAMES.key, false, true);
    this.recomputeForYouState();

    const cards: ForYouCard[] = [];
    let remaining = supportedGames.length;
    for (let i = 0; i < supportedGames.length; i++) {
      const game = supportedGames[i];
      if (game.ordinal === WikiGames.WHICH_CAME_FIRST.ordinal) {
        OnThisDayGameProvider.getGameState(site, today, false, (state: OnThisDayCardGameState | null, error: Error | null) => {
          if (generation !== this.gamesGeneration || site.languageCode !== this.wikiSite.languageCode) {
            return;
          }
          if (error !== null || state === null) {
            this.gameModule = null;
            this.recomputeForYouState();
            return;
          }
          cards.push(new WikiGameCard(new OnThisDayWikiGame(state), dateString));
          remaining -= 1;
          if (remaining === 0) {
            cards.push(new GamesModulePromptCard());
            this.gameModule = new ForYouModule('GAMES', 0, 0, cards, ForYouModuleType.GAMES.key, false, false);
            this.recomputeForYouState();
          }
        });
      }
    }
  }

  private getSupportedGames(languageCode: string): WikiGameEntry[] {
    return WikiGames.entries().filter((g: WikiGameEntry) => g.isLangSupported([languageCode]));
  }

  private hasLocationPermission(): boolean {
    return WikipediaApp.getInstance().permissions.hasLocationPermission();
  }

  hideForYouCard(card: ForYouCard): void {
    SettingsRepository.addHiddenCard(card.hideKey());
  }

  restoreForYouCard(card: ForYouCard): void {
    SettingsRepository.removeHiddenCard(card.hideKey());
  }

  hideModule(moduleKey: string): void {
    SettingsRepository.addHiddenModule(moduleKey);
  }

  restoreModule(moduleKey: string): void {
    SettingsRepository.removeHiddenModule(moduleKey);
  }

  cleanup(): void {
    if (this.hiddenModulesSub !== null) this.hiddenModulesSub.cancel();
    if (this.hiddenCardsSub !== null) this.hiddenCardsSub.cancel();
    if (this.locationSub !== null) this.locationSub.cancel();
    if (this.permissionSub !== null) this.permissionSub.cancel();
    if (this.gameHistorySub !== null) this.gameHistorySub.cancel();
  }
}
