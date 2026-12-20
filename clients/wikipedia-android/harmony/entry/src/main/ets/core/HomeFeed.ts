import { AggregatedAgeModulePayload, FeedCard } from './Feed';
import {
  COMMUNITY_MODULES,
  FOR_YOU_MODULES,
  HomePreferenceType,
  HomeTab,
  selectedHomeTab
} from './HomeFeedSettings';
import { StateStorage } from './WikiModel';

/**
 * r/50590 Home dual-tab feed application body (app/feed +39 scoped).
 * Ports HomeViewModel composition: Community / For you filtering, empty states,
 * ForYouModule kinds, per-card hide queue, and multi-age AggregatedFeed
 * community composition — not full Compose Material HomeScreen parity.
 */

export const MAX_HIDDEN_CARDS = 100;

export type FeedEmptyStateKind = 'ALL_MODULES_HIDDEN' | 'NO_DATA';
export type ForYouModuleKind = 'BASED_ON_INTEREST' | 'BECAUSE_YOU_READ' | 'CONTINUE_READING';
export type ContinueReadingSource = 'HISTORY' | 'READING_LIST';

export const FEED_KIND_TO_COMMUNITY_MODULE: Record<string, string> = {
  featured: 'FEATURED_ARTICLE',
  popular: 'TOP_READ',
  news: 'NEWS',
  onthisday: 'ON_THIS_DAY',
  picture: 'FEATURED_IMAGE'
};

export interface HomeFeedPage {
  language: string;
  title: string;
  description?: string;
  thumbnail?: string;
  displayTitle?: string;
}

export function homeFeedPage(
  language: string,
  title: string,
  description: string = '',
  thumbnail: string = '',
  displayTitle: string = ''
): HomeFeedPage {
  const page: HomeFeedPage = {
    language,
    title,
    description,
    thumbnail,
    displayTitle: displayTitle || title.replace(/_/g, ' ')
  };
  return page;
}

export interface CommunityCardItem {
  id: string;
  kind: string;
  moduleKey: string;
  title: string;
  text: string;
  hideKey: string;
  isDayHeader: boolean;
  age: number;
}

export interface ForYouCardItem {
  kind: ForYouModuleKind;
  language: string;
  title: string;
  description: string;
  thumbnail: string;
  displayTitle: string;
  hideKey: string;
  sourceDisplayTitle?: string;
  source?: ContinueReadingSource;
  interestTopic?: string;
}

export interface ForYouModuleItem {
  kind: ForYouModuleKind;
  age: number;
  index: number;
  cards: ForYouCardItem[];
}

export interface CommunityContentState {
  cards: CommunityCardItem[];
  emptyState: FeedEmptyStateKind | null;
  isInitialLoading: boolean;
  error: string | null;
}

export interface ForYouContentState {
  modules: ForYouModuleItem[];
  emptyState: FeedEmptyStateKind | null;
  isInterestModuleHidden: boolean;
  isInitialLoading: boolean;
  error: string | null;
}

export interface HomeFeedViewState {
  preference: HomePreferenceType;
  selectedTab: HomeTab;
  community: CommunityContentState;
  forYou: ForYouContentState;
  hiddenCards: string[];
}

export interface HomeFeedPersistence {
  loadHiddenCards(): Promise<string[]>;
  saveHiddenCards(value: string[]): Promise<void>;
}

export function communityModuleKey(kind: string): string {
  return FEED_KIND_TO_COMMUNITY_MODULE[kind] || '';
}

export function forYouModuleKey(module: ForYouModuleItem): string {
  return module.kind;
}

export function cardHideKey(prefix: string, identity: string): string {
  return prefix + ':' + identity;
}

export function normalizeHiddenCards(raw: string[] | null | undefined): string[] {
  if (!Array.isArray(raw)) return [];
  return raw.filter((key) => typeof key === 'string' && key.length > 0);
}

export function addHiddenCard(hiddenCards: string[], hideKey: string, max: number = MAX_HIDDEN_CARDS): string[] {
  const next = normalizeHiddenCards(hiddenCards).filter((key) => key !== hideKey);
  next.push(hideKey);
  while (next.length > max) next.shift();
  return next;
}

export function removeHiddenCard(hiddenCards: string[], hideKey: string): string[] {
  return normalizeHiddenCards(hiddenCards).filter((key) => key !== hideKey);
}

export function modulesMatchIdentity(left: ForYouModuleItem, right: ForYouModuleItem): boolean {
  return left.kind === right.kind && left.age === right.age && left.index === right.index;
}

/** Map Explore FeedCard families onto Community cards with Android moduleKey names. */
export function communityCardsFromFeed(cards: FeedCard[], age: number = 0): CommunityCardItem[] {
  const mapped: CommunityCardItem[] = [];
  cards.forEach((card) => {
    const moduleKey = communityModuleKey(card.kind);
    if (!moduleKey) return;
    mapped.push({
      id: card.id,
      kind: card.kind,
      moduleKey,
      title: card.title,
      text: card.text,
      hideKey: cardHideKey(moduleKey, card.id),
      isDayHeader: false,
      age
    });
  });
  if (!mapped.length) return [];
  const header: CommunityCardItem = {
    id: 'day-' + age,
    kind: 'dayheader',
    moduleKey: '',
    title: age === 0 ? 'Today' : 'Day −' + age,
    text: '',
    hideKey: cardHideKey('DAY_HEADER', String(age)),
    isDayHeader: true,
    age
  };
  return [header].concat(mapped);
}

/**
 * Flatten AggregatedFeedCoordinator age payloads into multi-day Community cards
 * (day header + modules per age), matching Home Community scroll of ages 0..N.
 */
export function communityCardsFromAggregatedAges(payloads: AggregatedAgeModulePayload[]): CommunityCardItem[] {
  const out: CommunityCardItem[] = [];
  (payloads || []).forEach((payload) => {
    if (!payload) return;
    communityCardsFromFeed(payload.cards || [], payload.age | 0).forEach((card) => out.push(card));
  });
  return out;
}

export function composeCommunityContent(
  cards: CommunityCardItem[],
  hiddenModules: string[],
  options: { isInitialLoading?: boolean; error?: string | null; hiddenCards?: string[] } = {}
): CommunityContentState {
  const hiddenCards = new Set(normalizeHiddenCards(options.hiddenCards));
  const withoutHiddenCards = cards.filter((card) => card.isDayHeader || !hiddenCards.has(card.hideKey));
  const visible = withoutHiddenCards.filter((card) => card.isDayHeader || !hiddenModules.includes(card.moduleKey));
  // Drop day headers that no longer have sibling content.
  const hasContent = visible.some((card) => !card.isDayHeader);
  const pruned = hasContent
    ? visible.filter((card) => !card.isDayHeader || visible.some((other) => !other.isDayHeader && other.age === card.age))
    : [];
  const areAllModulesHidden = COMMUNITY_MODULES.every((key) => hiddenModules.includes(key));
  const loading = options.isInitialLoading === true;
  const error = options.error || null;
  let emptyState: FeedEmptyStateKind | null = null;
  if (areAllModulesHidden) emptyState = 'ALL_MODULES_HIDDEN';
  else if (!loading && !error && !hasContent) emptyState = 'NO_DATA';
  return {
    cards: pruned,
    emptyState,
    isInitialLoading: loading,
    error
  };
}

export function composeForYouContent(
  modules: ForYouModuleItem[],
  hiddenModules: string[],
  options: { isInitialLoading?: boolean; error?: string | null } = {}
): ForYouContentState {
  const visible = modules
    .filter((module) => !hiddenModules.includes(forYouModuleKey(module)))
    .map((module) => ({
      kind: module.kind,
      age: module.age,
      index: module.index,
      cards: module.cards.slice()
    }))
    .filter((module) => module.cards.length > 0);
  const areAllModulesHidden = FOR_YOU_MODULES.every((key) => hiddenModules.includes(key));
  const loading = options.isInitialLoading === true;
  const error = options.error || null;
  let emptyState: FeedEmptyStateKind | null = null;
  if (areAllModulesHidden) emptyState = 'ALL_MODULES_HIDDEN';
  else if (!loading && !error && visible.length === 0) emptyState = 'NO_DATA';
  return {
    modules: visible,
    emptyState,
    isInterestModuleHidden: hiddenModules.includes('BASED_ON_INTEREST'),
    isInitialLoading: loading,
    error
  };
}

function pageIdentity(page: HomeFeedPage): string {
  return (page.language || '') + ':' + (page.title || '');
}

function forYouCard(
  kind: ForYouModuleKind,
  page: HomeFeedPage,
  extras: Partial<ForYouCardItem> = {}
): ForYouCardItem {
  const title = page.title || '';
  return {
    kind,
    language: page.language || 'en',
    title,
    description: page.description || '',
    thumbnail: page.thumbnail || '',
    displayTitle: page.displayTitle || title.replace(/_/g, ' '),
    hideKey: cardHideKey(kind, pageIdentity(page)),
    sourceDisplayTitle: extras.sourceDisplayTitle,
    source: extras.source,
    interestTopic: extras.interestTopic
  };
}

export interface InterestTopicArticles {
  topic: string;
  articles: HomeFeedPage[];
}

export interface BuildForYouModulesInput {
  age: number;
  history?: HomeFeedPage[];
  saved?: HomeFeedPage[];
  relatedByHistoryTitle?: Record<string, HomeFeedPage[]>;
  interestTopics?: InterestTopicArticles[];
  hiddenCards?: string[];
}

/**
 * Build For-you modules from local history / saved / related / interest stubs.
 * Mirrors HomeViewModel.fetchForYouModules filtering by hiddenCards and take(4).
 */
export function buildForYouModules(input: BuildForYouModulesInput): ForYouModuleItem[] {
  const age = input.age | 0;
  const hidden = new Set(normalizeHiddenCards(input.hiddenCards));
  const history = (input.history || []).filter((page) => !!page.title);
  const saved = (input.saved || []).filter((page) => !!page.title);
  const modules: ForYouModuleItem[] = [];

  (input.interestTopics || []).forEach((entry, index) => {
    const cards = (entry.articles || [])
      .map((page) => forYouCard('BASED_ON_INTEREST', page, { interestTopic: entry.topic }))
      .filter((card) => !hidden.has(card.hideKey))
      .slice(0, 4);
    if (cards.length) {
      modules.push({ kind: 'BASED_ON_INTEREST', age, index, cards });
    }
  });

  if (history.length > age) {
    const source = history[age];
    const related = (input.relatedByHistoryTitle && input.relatedByHistoryTitle[source.title]) || [];
    const becauseCards = related
      .map((page) => forYouCard('BECAUSE_YOU_READ', page, {
        sourceDisplayTitle: source.displayTitle || source.title.replace(/_/g, ' ')
      }))
      .filter((card) => !hidden.has(card.hideKey))
      .slice(0, 4);
    if (becauseCards.length) {
      modules.push({ kind: 'BECAUSE_YOU_READ', age, index: 0, cards: becauseCards });
    }
  }

  const continueCards: ForYouCardItem[] = [];
  if (history.length > age) {
    const page = history[age];
    const card = forYouCard('CONTINUE_READING', page, { source: 'HISTORY' });
    if (!hidden.has(card.hideKey)) continueCards.push(card);
  }
  saved.slice(0, 2).forEach((page) => {
    const card = forYouCard('CONTINUE_READING', page, { source: 'READING_LIST' });
    if (!hidden.has(card.hideKey) && !continueCards.some((item) => item.hideKey === card.hideKey)) {
      continueCards.push(card);
    }
  });
  const trimmedContinue = continueCards.slice(0, 4);
  if (trimmedContinue.length) {
    modules.push({ kind: 'CONTINUE_READING', age, index: 0, cards: trimmedContinue });
  }

  return modules;
}

export function hideCardInModules(modules: ForYouModuleItem[], module: ForYouModuleItem, hideKey: string): ForYouModuleItem[] {
  return modules
    .map((entry) => {
      if (!modulesMatchIdentity(entry, module)) return entry;
      return {
        kind: entry.kind,
        age: entry.age,
        index: entry.index,
        cards: entry.cards.filter((card) => card.hideKey !== hideKey)
      };
    })
    .filter((entry) => entry.cards.length > 0);
}

export class MemoryHomeFeedPersistence implements HomeFeedPersistence {
  constructor(private hiddenCards: string[] = []) {}
  async loadHiddenCards(): Promise<string[]> {
    return normalizeHiddenCards(this.hiddenCards);
  }
  async saveHiddenCards(value: string[]): Promise<void> {
    this.hiddenCards = normalizeHiddenCards(value);
  }
}

export class StorageHomeFeedCardPersistence implements HomeFeedPersistence {
  constructor(private storage: StateStorage) {}
  async loadHiddenCards(): Promise<string[]> {
    try {
      const raw = await this.storage.read();
      if (!raw) return [];
      const parsed = JSON.parse(raw) as { hiddenCards?: string[] };
      return normalizeHiddenCards(parsed.hiddenCards);
    } catch (_) {
      return [];
    }
  }
  async saveHiddenCards(value: string[]): Promise<void> {
    await this.storage.write(JSON.stringify({ hiddenCards: normalizeHiddenCards(value) }));
  }
}

/** In-memory Home dual-tab controller consuming settings preference + module hides. */
export class HomeFeedController {
  private preference: HomePreferenceType = 'COMMUNITY';
  private selectedTab: HomeTab = 'COMMUNITY';
  private hiddenModules: string[] = [];
  private hiddenCards: string[] = [];
  private communityRaw: CommunityCardItem[] = [];
  private forYouRaw: ForYouModuleItem[] = [];
  private communityLoading = false;
  private forYouLoading = false;
  private communityError: string | null = null;
  private forYouError: string | null = null;

  constructor(private persistence: HomeFeedPersistence = new MemoryHomeFeedPersistence()) {}

  async refresh(): Promise<HomeFeedViewState> {
    this.hiddenCards = await this.persistence.loadHiddenCards();
    return this.viewState();
  }

  applySettings(preference: HomePreferenceType, hiddenModules: string[]): HomeFeedViewState {
    this.preference = preference === 'PERSONALIZED' ? 'PERSONALIZED' : 'COMMUNITY';
    this.hiddenModules = hiddenModules.slice().sort();
    this.selectedTab = selectedHomeTab(this.preference);
    return this.viewState();
  }

  selectTab(tab: HomeTab): HomeFeedViewState {
    this.selectedTab = tab === 'FOR_YOU' ? 'FOR_YOU' : 'COMMUNITY';
    return this.viewState();
  }

  setCommunityCards(cards: CommunityCardItem[], options: { loading?: boolean; error?: string | null } = {}): HomeFeedViewState {
    this.communityRaw = cards.slice();
    this.communityLoading = options.loading === true;
    this.communityError = options.error || null;
    return this.viewState();
  }

  setForYouModules(modules: ForYouModuleItem[], options: { loading?: boolean; error?: string | null } = {}): HomeFeedViewState {
    this.forYouRaw = modules.map((module) => ({
      kind: module.kind,
      age: module.age,
      index: module.index,
      cards: module.cards.slice()
    }));
    this.forYouLoading = options.loading === true;
    this.forYouError = options.error || null;
    return this.viewState();
  }

  async hideCommunityCard(hideKey: string): Promise<HomeFeedViewState> {
    this.hiddenCards = addHiddenCard(this.hiddenCards, hideKey);
    await this.persistence.saveHiddenCards(this.hiddenCards);
    return this.viewState();
  }

  async hideForYouCard(module: ForYouModuleItem, hideKey: string): Promise<HomeFeedViewState> {
    this.hiddenCards = addHiddenCard(this.hiddenCards, hideKey);
    this.forYouRaw = hideCardInModules(this.forYouRaw, module, hideKey);
    await this.persistence.saveHiddenCards(this.hiddenCards);
    return this.viewState();
  }

  async restoreCard(hideKey: string): Promise<HomeFeedViewState> {
    this.hiddenCards = removeHiddenCard(this.hiddenCards, hideKey);
    await this.persistence.saveHiddenCards(this.hiddenCards);
    return this.viewState();
  }

  viewState(): HomeFeedViewState {
    return {
      preference: this.preference,
      selectedTab: this.selectedTab,
      community: composeCommunityContent(this.communityRaw, this.hiddenModules, {
        isInitialLoading: this.communityLoading,
        error: this.communityError,
        hiddenCards: this.hiddenCards
      }),
      forYou: composeForYouContent(this.forYouRaw, this.hiddenModules, {
        isInitialLoading: this.forYouLoading,
        error: this.forYouError
      }),
      hiddenCards: this.hiddenCards.slice()
    };
  }
}
