import { ARTICLE_TOPICS, ArticleTopic, articleTopicById } from './ArticleTopics';
import { StateStorage } from './WikiModel';

/**
 * r/50590→later app/feed personalization (scoped deepen).
 * Ports InterestTopic/InterestArticle Room-parity DAOs + InterestSelectionRepository /
 * PersonalizationViewModel selection rules + live articletopic: generator search +
 * HistoryEntryWithImage / saved-page join for loadInitialArticles + onboarding
 * curiosity / ExploreFeedBuilding chrome + PersonalizationPage / OnboardingBottomBar /
 * SelectionBottomBar / ExploreFeedBuilding auto-finish flow chrome.
 * Not full Compose PersonalizationActivity pixel parity / ForYouModulePager / Room SQL /
 * Lottie / Coil / Material FilterChip styling.
 */

export const MAIN_NAMESPACE = 0;
export const INITIAL_ARTICLE_LIMIT = 20;
export const MAX_RANDOM_FILL = 6;
export const ARTICLE_TOPIC_SEARCH_LIMIT = 20;
export const ARTICLE_TOPIC_SEARCH_PROFILE = 'classic_noboostlinks';
export const ARTICLE_TOPIC_SEARCH_SORT = 'random';
/** Android ExploreFeedBuilding-style labels while personalized home rebuilds. */
export const EXPLORE_FEED_BUILDING_LABELS: string[] = [
  'Building your feed…',
  'Matching topics…',
  'Almost ready…'
];

export interface InterestTopicRecord {
  topicId: string;
}

export interface InterestArticleRecord {
  apiTitle: string;
  lang: string;
  namespace: number;
  displayTitle: string;
  description: string;
  thumbUrl: string;
}

/** Android HistoryEntryWithImageDao row projection (history ⋈ PageImage fields). */
export interface HistoryEntryWithImage {
  lang: string;
  apiTitle: string;
  namespace: number;
  displayTitle: string;
  description: string;
  thumbUrl: string;
  visited: number;
  timeSpentSec: number;
  isMainPage?: boolean;
}

export interface InterestPageTitle {
  apiTitle: string;
  lang: string;
  namespace: number;
  displayTitle: string;
  description: string;
  thumbUrl: string;
  isMainPage?: boolean;
}

export interface OnboardingTopic {
  topic: ArticleTopic;
  isSelected: boolean;
}

export type ArticlesStateKind = 'Loading' | 'Success' | 'Error';

export interface ArticlesState {
  kind: ArticlesStateKind;
  articles: InterestPageTitle[];
  selectedArticles: InterestPageTitle[];
  message: string;
}

export interface InterestUiState {
  topicsList: OnboardingTopic[];
  articlesState: ArticlesState;
  totalSelectedCount: number;
  languageCode: string;
}

export interface InterestFeedTopic {
  topic: string;
  articles: InterestPageTitle[];
}

export interface InterestPersistence {
  loadTopics(): Promise<InterestTopicRecord[]>;
  saveTopics(topics: InterestTopicRecord[]): Promise<void>;
  loadArticles(): Promise<InterestArticleRecord[]>;
  saveArticles(articles: InterestArticleRecord[]): Promise<void>;
}

/**
 * Android InterestTopicDao Room surface (JSON-backed; not SQL engine).
 * AppDatabase.topicInterestDao(): getAll / insert / delete / deleteAll.
 */
export class InterestTopicDao {
  constructor(private persistence: InterestPersistence) {}
  async getAll(): Promise<InterestTopicRecord[]> {
    return (await this.persistence.loadTopics()).map((row) => ({ topicId: row.topicId }));
  }
  async insert(topic: InterestTopicRecord): Promise<void> {
    const topicId = (topic.topicId || '').trim();
    if (!topicId) return;
    const rows = await this.getAll();
    if (rows.some((row) => row.topicId === topicId)) return;
    rows.push({ topicId });
    await this.persistence.saveTopics(rows);
  }
  async delete(topic: InterestTopicRecord): Promise<void> {
    const topicId = (topic.topicId || '').trim();
    const rows = (await this.getAll()).filter((row) => row.topicId !== topicId);
    await this.persistence.saveTopics(rows);
  }
  async deleteAll(): Promise<void> {
    await this.persistence.saveTopics([]);
  }
}

/**
 * Android InterestArticleDao Room surface (JSON-backed; not SQL engine).
 * AppDatabase.articleInterestDao(): getAll(lang) / insert / delete / deleteAll.
 */
export class InterestArticleDao {
  constructor(private persistence: InterestPersistence) {}
  async getAll(lang: string): Promise<InterestArticleRecord[]> {
    const code = lang || 'en';
    return (await this.persistence.loadArticles())
      .filter((row) => row.lang === code)
      .map((row) => Object.assign({}, row));
  }
  async getAllLanguages(): Promise<InterestArticleRecord[]> {
    return (await this.persistence.loadArticles()).map((row) => Object.assign({}, row));
  }
  async insert(article: InterestArticleRecord): Promise<void> {
    const rows = await this.getAllLanguages();
    const key = article.lang + ':' + article.apiTitle;
    const next = rows.filter((row) => (row.lang + ':' + row.apiTitle) !== key);
    next.push(Object.assign({}, article));
    await this.persistence.saveArticles(next);
  }
  async delete(article: InterestArticleRecord): Promise<void> {
    const key = article.lang + ':' + article.apiTitle;
    const rows = (await this.getAllLanguages()).filter((row) => (row.lang + ':' + row.apiTitle) !== key);
    await this.persistence.saveArticles(rows);
  }
  async deleteAll(): Promise<void> {
    await this.persistence.saveArticles([]);
  }
}

export interface LibraryHistoryRow {
  page: {
    language: string;
    title: string;
    description?: string;
    thumbnail?: string;
    namespace?: number;
    displayTitle?: string;
  };
  visited: number;
  timeSpentSec?: number;
}

export interface LibrarySavedRow {
  page: {
    language: string;
    title: string;
    description?: string;
    thumbnail?: string;
    namespace?: number;
    displayTitle?: string;
  };
}

/** Android HistoryEntryWithImageDao.findEntryForReadMore(limit, offset, lang). */
export function findHistoryEntriesWithImage(
  history: LibraryHistoryRow[],
  languageCode: string,
  maxItems: number = INITIAL_ARTICLE_LIMIT,
  offset: number = 0
): HistoryEntryWithImage[] {
  const lang = languageCode || 'en';
  const ranked = (history || [])
    .filter((entry) => entry && entry.page && entry.page.language === lang && !!entry.page.title)
    .slice()
    .sort((left, right) => (right.visited || 0) - (left.visited || 0))
    .slice(offset, offset + maxItems);
  return ranked.map((entry) => {
    const title = (entry.page.title || '').replace(/ /g, '_');
    const display = entry.page.displayTitle || title.replace(/_/g, ' ');
    const ns = entry.page.namespace === undefined ? MAIN_NAMESPACE : entry.page.namespace;
    const lower = title.replace(/_/g, ' ').toLowerCase();
    return {
      lang,
      apiTitle: title,
      namespace: ns,
      displayTitle: display,
      description: entry.page.description || '',
      thumbUrl: entry.page.thumbnail || '',
      visited: entry.visited || 0,
      timeSpentSec: typeof entry.timeSpentSec === 'number' ? entry.timeSpentSec : 0,
      isMainPage: lower === 'main page' || lower === 'main_page'
    };
  });
}

/** Android ReadingListPageDao.getMostRecentSavedPagesByLang(lang, limit). */
export function getMostRecentSavedPagesByLang(
  saved: LibrarySavedRow[],
  languageCode: string,
  maxItems: number = INITIAL_ARTICLE_LIMIT
): InterestPageTitle[] {
  const lang = languageCode || 'en';
  return (saved || [])
    .filter((entry) => entry && entry.page && entry.page.language === lang && !!entry.page.title)
    .slice(0, maxItems)
    .map((entry) => interestPage(lang, (entry.page.title || '').replace(/ /g, '_'), {
      namespace: entry.page.namespace === undefined ? MAIN_NAMESPACE : entry.page.namespace,
      displayTitle: entry.page.displayTitle || (entry.page.title || '').replace(/_/g, ' '),
      description: entry.page.description || '',
      thumbUrl: entry.page.thumbnail || ''
    }));
}

export function historyEntriesToInterestPages(entries: HistoryEntryWithImage[]): InterestPageTitle[] {
  return entries.map((entry) => interestPage(entry.lang, entry.apiTitle, {
    namespace: entry.namespace,
    displayTitle: entry.displayTitle,
    description: entry.description,
    thumbUrl: entry.thumbUrl,
    isMainPage: entry.isMainPage === true
  }));
}

/**
 * Android InterestSelectionRepository.loadInitialArticles using HistoryEntryWithImage +
 * reading-list page joins (caller supplies random fill when eligible count < MAX_RANDOM_FILL).
 */
export function loadInitialArticlesFromLibrary(
  history: LibraryHistoryRow[],
  saved: LibrarySavedRow[],
  languageCode: string,
  randomPages: InterestPageTitle[] = [],
  maxItems: number = INITIAL_ARTICLE_LIMIT
): InterestPageTitle[] {
  const historyPages = historyEntriesToInterestPages(
    findHistoryEntriesWithImage(history, languageCode, maxItems, 0)
  );
  const savedPages = getMostRecentSavedPagesByLang(saved, languageCode, maxItems);
  return interleaveInitialArticles(historyPages, savedPages, randomPages, maxItems);
}

export type CuriosityPhase = 'selecting' | 'building' | 'ready';

export interface CuriosityUiState {
  phase: CuriosityPhase;
  buildingLabel: string;
  buildingStep: number;
  selectedTopicCount: number;
  selectedArticleCount: number;
  canContinue: boolean;
}

export function curiosityUiState(
  phase: CuriosityPhase,
  selectedTopicCount: number,
  selectedArticleCount: number,
  buildingStep: number = 0
): CuriosityUiState {
  const step = Math.max(0, Math.min(buildingStep, EXPLORE_FEED_BUILDING_LABELS.length - 1));
  return {
    phase,
    buildingLabel: phase === 'building' ? EXPLORE_FEED_BUILDING_LABELS[step] : '',
    buildingStep: step,
    selectedTopicCount,
    selectedArticleCount,
    canContinue: selectedTopicCount + selectedArticleCount > 0
  };
}

export function advanceExploreFeedBuilding(step: number): CuriosityUiState {
  const next = step + 1;
  if (next >= EXPLORE_FEED_BUILDING_LABELS.length) {
    return curiosityUiState('ready', 0, 0, EXPLORE_FEED_BUILDING_LABELS.length - 1);
  }
  return curiosityUiState('building', 0, 0, next);
}

/**
 * Android InterestSelectionRepository (Room DAOs + wikiSite.languageCode).
 * Live articletopic fetch stays on MediaWiki.articlesByTopic / controller.
 */
export class InterestSelectionRepository {
  constructor(
    private topicDao: InterestTopicDao,
    private articleDao: InterestArticleDao,
    public languageCode: string = 'en'
  ) {}

  async getPersistedTopics(): Promise<OnboardingTopic[]> {
    return topicsFromRecords(await this.topicDao.getAll());
  }

  async getPersistedArticles(lang: string = this.languageCode): Promise<InterestPageTitle[]> {
    return articlesFromRecords(await this.articleDao.getAll(lang || this.languageCode), lang || this.languageCode);
  }

  async saveTopic(topic: OnboardingTopic): Promise<void> {
    await this.topicDao.insert({ topicId: topic.topic.topicId });
  }

  async deleteTopic(topic: OnboardingTopic): Promise<void> {
    await this.topicDao.delete({ topicId: topic.topic.topicId });
  }

  async saveArticle(article: InterestPageTitle, lang: string = this.languageCode): Promise<void> {
    await this.articleDao.insert(toArticleRecord({
      apiTitle: article.apiTitle,
      lang: lang || article.lang,
      namespace: article.namespace,
      displayTitle: article.displayTitle,
      description: article.description,
      thumbUrl: article.thumbUrl
    }));
  }

  async deleteArticle(article: InterestPageTitle, lang: string = this.languageCode): Promise<void> {
    await this.articleDao.delete(toArticleRecord({
      apiTitle: article.apiTitle,
      lang: lang || article.lang,
      namespace: article.namespace,
      displayTitle: article.displayTitle,
      description: article.description,
      thumbUrl: article.thumbUrl
    }));
  }

  async deleteAllInterests(): Promise<void> {
    await this.topicDao.deleteAll();
    await this.articleDao.deleteAll();
  }

  loadInitialArticles(
    history: LibraryHistoryRow[],
    saved: LibrarySavedRow[],
    randomPages: InterestPageTitle[] = []
  ): InterestPageTitle[] {
    return loadInitialArticlesFromLibrary(history, saved, this.languageCode, randomPages);
  }
}

export function interestPage(
  lang: string,
  apiTitle: string,
  extras: Partial<InterestPageTitle> = {}
): InterestPageTitle {
  return {
    apiTitle,
    lang,
    namespace: extras.namespace === undefined ? MAIN_NAMESPACE : extras.namespace,
    displayTitle: extras.displayTitle || apiTitle.replace(/_/g, ' '),
    description: extras.description || '',
    thumbUrl: extras.thumbUrl || '',
    isMainPage: extras.isMainPage === true
  };
}

export function pageIdentity(page: InterestPageTitle): string {
  return page.lang + ':' + String(page.namespace) + ':' + page.apiTitle;
}

/** Android Service.getArticlesByTopic gsrsearch = "articletopic:$topic^95". */
export function articleTopicSearchTerm(queryTopicId: string): string {
  const topic = (queryTopicId || '').trim();
  if (!topic) throw new Error('Article topic query id is required');
  return 'articletopic:' + topic + '^95';
}

export interface TopicSearchPage {
  title?: string;
  ns?: number;
  index?: number;
  description?: string;
  thumbnail?: { source?: string };
  pageprops?: { disambiguation?: string };
  varianttitles?: Record<string, string>;
  displaytitle?: string;
  missing?: boolean;
}

/**
 * Android InterestSelectionRepository.getArticlesByTopic post-filters:
 * drop disambiguation pages, sort by API index then prefer thumbnails.
 */
export function mapArticlesByTopicPages(pages: TopicSearchPage[], language: string): InterestPageTitle[] {
  const ranked = (pages || [])
    .filter((page) => {
      if (!page || page.missing || !page.title) return false;
      if (page.pageprops && Object.prototype.hasOwnProperty.call(page.pageprops, 'disambiguation')) return false;
      return true;
    })
    .slice()
    .sort((left, right) => (left.index || 0) - (right.index || 0))
    .sort((left, right) => {
      const leftEmpty = left.thumbnail?.source ? 0 : 1;
      const rightEmpty = right.thumbnail?.source ? 0 : 1;
      return leftEmpty - rightEmpty;
    });
  return filterEligibleInterestArticles(ranked.map((page) => {
    const title = page.title || '';
    return interestPage(language, title.replace(/ /g, '_'), {
      namespace: page.ns === undefined ? MAIN_NAMESPACE : page.ns,
      displayTitle: page.displaytitle || (page.varianttitles && page.varianttitles[language]) || title,
      description: page.description || '',
      thumbUrl: page.thumbnail?.source || ''
    });
  }));
}

export function filterEligibleInterestArticles(pages: InterestPageTitle[]): InterestPageTitle[] {
  return pages.filter((page) => {
    if (!page.apiTitle) return false;
    if (page.isMainPage) return false;
    if (page.namespace !== MAIN_NAMESPACE) return false;
    const title = page.apiTitle.replace(/_/g, ' ').toLowerCase();
    if (title === 'main page' || title === 'main_page') return false;
    return true;
  });
}

/**
 * Interleave recent history with saved pages (Android InterestSelectionRepository.loadInitialArticles).
 * Fills with random stubs only when eligible results stay under MAX_RANDOM_FILL.
 */
export function interleaveInitialArticles(
  history: InterestPageTitle[],
  saved: InterestPageTitle[],
  randomPages: InterestPageTitle[] = [],
  maxItems: number = INITIAL_ARTICLE_LIMIT,
  maxRandomFill: number = MAX_RANDOM_FILL
): InterestPageTitle[] {
  const results: InterestPageTitle[] = [];
  const seen = new Set<string>();
  const pushUnique = (page: InterestPageTitle): void => {
    const key = pageIdentity(page);
    if (seen.has(key)) return;
    seen.add(key);
    results.push(page);
  };
  for (let index = 0; index < maxItems; index += 1) {
    if (index < history.length) pushUnique(history[index]);
    if (index < saved.length) pushUnique(saved[index]);
  }
  const eligible = filterEligibleInterestArticles(results);
  if (eligible.length < maxRandomFill) {
    filterEligibleInterestArticles(randomPages).forEach((page) => {
      if (eligible.length >= maxItems) return;
      const key = pageIdentity(page);
      if (seen.has(key)) return;
      seen.add(key);
      eligible.push(page);
    });
  }
  return eligible;
}

export function topicsFromRecords(records: InterestTopicRecord[]): OnboardingTopic[] {
  const out: OnboardingTopic[] = [];
  records.forEach((record) => {
    const topic = articleTopicById(record.topicId);
    if (topic) out.push({ topic, isSelected: true });
  });
  return out;
}

export function articlesFromRecords(records: InterestArticleRecord[], lang: string): InterestPageTitle[] {
  return records
    .filter((row) => row.lang === lang)
    .map((row) => interestPage(row.lang, row.apiTitle, {
      namespace: row.namespace,
      displayTitle: row.displayTitle,
      description: row.description,
      thumbUrl: row.thumbUrl
    }));
}

export function toArticleRecord(page: InterestPageTitle): InterestArticleRecord {
  return {
    apiTitle: page.apiTitle,
    lang: page.lang,
    namespace: page.namespace,
    displayTitle: page.displayTitle,
    description: page.description,
    thumbUrl: page.thumbUrl
  };
}

export class MemoryInterestPersistence implements InterestPersistence {
  constructor(
    private topics: InterestTopicRecord[] = [],
    private articles: InterestArticleRecord[] = []
  ) {}
  async loadTopics(): Promise<InterestTopicRecord[]> {
    return this.topics.map((row) => ({ topicId: row.topicId }));
  }
  async saveTopics(topics: InterestTopicRecord[]): Promise<void> {
    this.topics = topics.map((row) => ({ topicId: row.topicId }));
  }
  async loadArticles(): Promise<InterestArticleRecord[]> {
    return this.articles.map((row) => Object.assign({}, row));
  }
  async saveArticles(articles: InterestArticleRecord[]): Promise<void> {
    this.articles = articles.map((row) => Object.assign({}, row));
  }
}

export class StorageInterestPersistence implements InterestPersistence {
  constructor(private storage: StateStorage) {}
  async loadTopics(): Promise<InterestTopicRecord[]> {
    const raw = await this.read();
    return Array.isArray(raw.topics)
      ? raw.topics.filter((row) => row && typeof row.topicId === 'string').map((row) => ({ topicId: row.topicId }))
      : [];
  }
  async saveTopics(topics: InterestTopicRecord[]): Promise<void> {
    const raw = await this.read();
    raw.topics = topics.map((row) => ({ topicId: row.topicId }));
    await this.storage.write(JSON.stringify(raw));
  }
  async loadArticles(): Promise<InterestArticleRecord[]> {
    const raw = await this.read();
    return Array.isArray(raw.articles) ? raw.articles.map((row) => Object.assign({}, row)) : [];
  }
  async saveArticles(articles: InterestArticleRecord[]): Promise<void> {
    const raw = await this.read();
    raw.articles = articles.map((row) => Object.assign({}, row));
    await this.storage.write(JSON.stringify(raw));
  }
  private async read(): Promise<{ topics?: InterestTopicRecord[]; articles?: InterestArticleRecord[] }> {
    try {
      const text = await this.storage.read();
      if (!text) return {};
      return JSON.parse(text) as { topics?: InterestTopicRecord[]; articles?: InterestArticleRecord[] };
    } catch (_) {
      return {};
    }
  }
}

export class InterestSelectionController {
  private languageCode: string;
  private selectedTopics: OnboardingTopic[] = [];
  private selectedArticles: InterestPageTitle[] = [];
  private articles: InterestPageTitle[] = [];
  private articlesLoading = false;
  private articlesError: string = '';
  private topicPreview: Record<string, InterestPageTitle[]> = {};
  interestsUpdated = false;
  private forYouCacheCleared = false;
  private readonly topicDao: InterestTopicDao;
  private readonly articleDao: InterestArticleDao;
  private readonly repository: InterestSelectionRepository;
  private curiosityPhase: CuriosityPhase = 'selecting';
  private buildingStep = 0;

  constructor(
    private persistence: InterestPersistence,
    languageCode: string = 'en',
    private onClearForYouCache: () => void = () => undefined
  ) {
    this.languageCode = languageCode || 'en';
    this.topicDao = new InterestTopicDao(persistence);
    this.articleDao = new InterestArticleDao(persistence);
    this.repository = new InterestSelectionRepository(this.topicDao, this.articleDao, this.languageCode);
  }

  language(): string {
    return this.languageCode;
  }

  setLanguage(languageCode: string): void {
    this.languageCode = languageCode || 'en';
    this.repository.languageCode = this.languageCode;
  }

  topicDaoRef(): InterestTopicDao {
    return this.topicDao;
  }

  articleDaoRef(): InterestArticleDao {
    return this.articleDao;
  }

  repositoryRef(): InterestSelectionRepository {
    return this.repository;
  }

  curiosityState(): CuriosityUiState {
    return curiosityUiState(
      this.curiosityPhase,
      this.selectedTopics.length,
      this.selectedArticles.length,
      this.buildingStep
    );
  }

  /** Enter ExploreFeedBuilding chrome after curiosity continue. */
  beginExploreFeedBuilding(): CuriosityUiState {
    this.curiosityPhase = 'building';
    this.buildingStep = 0;
    return this.curiosityState();
  }

  advanceExploreFeedBuilding(): CuriosityUiState {
    if (this.curiosityPhase !== 'building') return this.curiosityState();
    const next = advanceExploreFeedBuilding(this.buildingStep);
    this.buildingStep = next.buildingStep;
    this.curiosityPhase = next.phase;
    return this.curiosityState();
  }

  resetCuriositySelecting(): CuriosityUiState {
    this.curiosityPhase = 'selecting';
    this.buildingStep = 0;
    return this.curiosityState();
  }

  didClearForYouCache(): boolean {
    return this.forYouCacheCleared;
  }

  resetForYouCacheFlag(): void {
    this.forYouCacheCleared = false;
  }

  async refresh(): Promise<InterestUiState> {
    this.selectedTopics = await this.repository.getPersistedTopics();
    this.selectedArticles = await this.repository.getPersistedArticles(this.languageCode);
    return this.uiState();
  }

  uiState(): InterestUiState {
    const selectedIds = new Set(this.selectedTopics.map((row) => row.topic.topicId));
    return {
      topicsList: ARTICLE_TOPICS.map((topic) => ({
        topic,
        isSelected: selectedIds.has(topic.topicId)
      })),
      articlesState: this.articlesLoading
        ? { kind: 'Loading', articles: [], selectedArticles: [], message: '' }
        : (this.articlesError
          ? { kind: 'Error', articles: [], selectedArticles: [], message: this.articlesError }
          : {
            kind: 'Success',
            articles: this.articles.slice(),
            selectedArticles: this.selectedArticles.slice(),
            message: ''
          }),
      totalSelectedCount: this.selectedTopics.length + this.selectedArticles.length,
      languageCode: this.languageCode
    };
  }

  hasAnyTopics(): boolean {
    return this.selectedTopics.length > 0;
  }

  hasAnyArticles(): boolean {
    return this.selectedArticles.length > 0;
  }

  selectedTopicIds(): string[] {
    return this.selectedTopics.map((row) => row.topic.topicId);
  }

  selectedArticleTitles(): string[] {
    return this.selectedArticles.map((page) => page.apiTitle);
  }

  topicPreviewContent(topicId: string): InterestPageTitle[] {
    return (this.topicPreview[topicId] || []).slice();
  }

  /**
   * Seed / restore article list for interest screen (history∪saved or topic search results).
   */
  async loadInitialArticles(
    history: InterestPageTitle[],
    saved: InterestPageTitle[],
    randomPages: InterestPageTitle[] = []
  ): Promise<InterestUiState> {
    this.articlesLoading = true;
    this.articlesError = '';
    try {
      const loaded = interleaveInitialArticles(history, saved, randomPages);
      const merged = this.mergeUnique(this.selectedArticles.concat(loaded));
      this.articles = merged;
      this.articlesLoading = false;
      return this.uiState();
    } catch (error) {
      this.articlesLoading = false;
      this.articlesError = (error as Error).message || 'load failed';
      return this.uiState();
    }
  }

  /**
   * Android InterestSelectionRepository.loadInitialArticles via HistoryEntryWithImage +
   * ReadingListPageDao language join (Library history/saved rows).
   */
  async loadInitialArticlesFromLibrary(
    history: LibraryHistoryRow[],
    saved: LibrarySavedRow[],
    randomPages: InterestPageTitle[] = []
  ): Promise<InterestUiState> {
    this.articlesLoading = true;
    this.articlesError = '';
    try {
      const loaded = this.repository.loadInitialArticles(history, saved, randomPages);
      this.articles = this.mergeUnique(this.selectedArticles.concat(loaded));
      this.articlesLoading = false;
      return this.uiState();
    } catch (error) {
      this.articlesLoading = false;
      this.articlesError = (error as Error).message || 'library load failed';
      return this.uiState();
    }
  }

  async loadArticlesByTopic(topicId: string, pages: InterestPageTitle[]): Promise<InterestUiState> {
    this.articlesLoading = true;
    this.articlesError = '';
    try {
      const eligible = filterEligibleInterestArticles(pages);
      this.topicPreview[topicId] = eligible.slice();
      this.articles = this.mergeUnique(this.selectedArticles.concat(eligible));
      this.articlesLoading = false;
      return this.uiState();
    } catch (error) {
      this.articlesLoading = false;
      this.articlesError = (error as Error).message || 'topic load failed';
      return this.uiState();
    }
  }

  async toggleTopic(topicId: string, topicArticles: InterestPageTitle[] = []): Promise<InterestUiState> {
    const topic = articleTopicById(topicId);
    if (!topic) throw new Error('Unknown interest topic: ' + topicId);
    this.markInterestsUpdated();
    const selected = this.selectedTopics.some((row) => row.topic.topicId === topicId);
    const onboarding: OnboardingTopic = { topic, isSelected: true };
    if (selected) {
      this.selectedTopics = this.selectedTopics.filter((row) => row.topic.topicId !== topicId);
      delete this.topicPreview[topicId];
      await this.repository.deleteTopic(onboarding);
    } else {
      this.selectedTopics = this.selectedTopics.concat([onboarding]);
      await this.repository.saveTopic(onboarding);
    }
    this.articles = [];
    this.articlesError = '';
    const last = this.selectedTopics[this.selectedTopics.length - 1];
    if (!last) {
      // Android reloads interleaved history/saved when no topic remains; caller may follow with loadInitialArticles.
      return this.uiState();
    }
    if (!selected && last.topic.topicId === topicId) {
      return this.loadArticlesByTopic(topicId, topicArticles);
    }
    if (selected && last) {
      return this.loadArticlesByTopic(last.topic.topicId, this.topicPreview[last.topic.topicId] || topicArticles);
    }
    return this.uiState();
  }

  async toggleArticle(page: InterestPageTitle): Promise<InterestUiState> {
    this.markInterestsUpdated();
    const key = pageIdentity(page);
    const selected = this.selectedArticles.some((row) => pageIdentity(row) === key);
    if (selected) {
      this.selectedArticles = this.selectedArticles.filter((row) => pageIdentity(row) !== key);
      await this.repository.deleteArticle(page, this.languageCode);
    } else {
      this.selectedArticles = this.selectedArticles.concat([page]);
      if (!this.articles.some((row) => pageIdentity(row) === key)) {
        this.articles = [page].concat(this.articles);
      }
      await this.repository.saveArticle(page, this.languageCode);
    }
    return this.uiState();
  }

  async deselectAllInterests(): Promise<InterestUiState> {
    this.markInterestsUpdated();
    this.selectedTopics = [];
    this.selectedArticles = [];
    this.topicPreview = {};
    this.articlesLoading = false;
    this.articlesError = '';
    this.curiosityPhase = 'selecting';
    this.buildingStep = 0;
    await this.repository.deleteAllInterests();
    return this.uiState();
  }

  /** Interest topics → HomeFeed BASED_ON_INTEREST stubs (local preview / selected articles). */
  interestTopicsForFeed(): InterestFeedTopic[] {
    if (this.selectedTopics.length === 0 && this.selectedArticles.length === 0) return [];
    const byTopic: InterestFeedTopic[] = [];
    this.selectedTopics.forEach((row) => {
      const preview = this.topicPreview[row.topic.topicId] || [];
      const articles = preview.length ? preview.slice(0, 4) : this.selectedArticles.slice(0, 4);
      if (articles.length) {
        const item: InterestFeedTopic = { topic: row.topic.topicId, articles: articles.slice(0, 4) };
        byTopic.push(item);
      }
    });
    if (!byTopic.length && this.selectedArticles.length) {
      const fallback: InterestFeedTopic = { topic: 'selected-articles', articles: this.selectedArticles.slice(0, 4) };
      byTopic.push(fallback);
    }
    return byTopic;
  }

  private markInterestsUpdated(): void {
    this.interestsUpdated = true;
    this.forYouCacheCleared = true;
    this.onClearForYouCache();
  }

  private mergeUnique(pages: InterestPageTitle[]): InterestPageTitle[] {
    const out: InterestPageTitle[] = [];
    const seen = new Set<string>();
    pages.forEach((page) => {
      const key = pageIdentity(page);
      if (seen.has(key)) return;
      seen.add(key);
      out.push(page);
    });
    return out;
  }
}

/** Android PersonalizationActivity.PersonalizationPage (first-run vs interests-only). */
export type PersonalizationPage = 'CURIOSITY' | 'INTERESTS' | 'HOME_PREFERENCE';

/** Android PersonalizationActivity EXTRA_SHOW_INTERESTS_ONLY screen list. */
export function personalizationScreens(showInterestsOnly: boolean): PersonalizationPage[] {
  if (showInterestsOnly) return ['INTERESTS'];
  return ['CURIOSITY', 'INTERESTS', 'HOME_PREFERENCE'];
}

export type PersonalizationActionSource = 'feed_entry' | 'feed_customize' | 'feed_order_customize';

/** Android PersonalizationScreen page action tagging (instrumentation source only; no Event Platform). */
export function pageActionSource(
  page: PersonalizationPage,
  showInterestsOnly: boolean = false
): PersonalizationActionSource {
  if (showInterestsOnly || page === 'INTERESTS') return 'feed_customize';
  if (page === 'HOME_PREFERENCE') return 'feed_order_customize';
  return 'feed_entry';
}

export interface SelectionBottomBarState {
  selectedItemsCount: number;
  showDeselectAll: boolean;
  selectedLabel: string;
  minimumHintVisible: boolean;
  minimumHint: string;
}

/** Android InterestSelectionScreen SelectionBottomBar (count + deselect vs minimum hint). */
export function selectionBottomBarState(totalSelectedCount: number): SelectionBottomBarState {
  const count = Math.max(0, totalSelectedCount || 0);
  if (count > 0) {
    return {
      selectedItemsCount: count,
      showDeselectAll: true,
      selectedLabel: count === 1 ? '1 selected' : String(count) + ' selected',
      minimumHintVisible: false,
      minimumHint: ''
    };
  }
  return {
    selectedItemsCount: 0,
    showDeselectAll: false,
    selectedLabel: '',
    minimumHintVisible: true,
    minimumHint: 'Select at least one topic or article'
  };
}

export interface CuriosityOnboardingCopy {
  title: string;
  description: string;
}

/** Android OnboardingCuriosityScreen static copy (not Coil puzzle asset). */
export function curiosityOnboardingCopy(): CuriosityOnboardingCopy {
  return {
    title: 'What are you curious about?',
    description: 'Pick topics and articles so Wikipedia can personalize your For you feed.'
  };
}

/** Android ExploreFeedBuildingActivity delay(2000) then onFinished. */
export const EXPLORE_FEED_BUILDING_AUTO_FINISH_MS = 2000;

export type ExploreFeedBuildingTick = 'building' | 'finished';

export class ExploreFeedBuildingController {
  readonly autoFinishMs: number = EXPLORE_FEED_BUILDING_AUTO_FINISH_MS;
  private started = false;
  private finished = false;
  private elapsedMs = 0;

  start(): void {
    this.started = true;
    this.finished = false;
    this.elapsedMs = 0;
  }

  isRunning(): boolean {
    return this.started && !this.finished;
  }

  isFinished(): boolean {
    return this.finished;
  }

  elapsed(): number {
    return this.elapsedMs;
  }

  tick(elapsedMs: number): ExploreFeedBuildingTick {
    if (!this.started) this.start();
    this.elapsedMs = Math.max(this.elapsedMs, elapsedMs || 0);
    if (this.elapsedMs >= this.autoFinishMs) {
      this.finished = true;
      return 'finished';
    }
    return 'building';
  }

  reset(): void {
    this.started = false;
    this.finished = false;
    this.elapsedMs = 0;
  }
}

export type PersonalizationFinishKind = 'skip' | 'complete_interests_only' | 'complete_full';

export interface PersonalizationFinishResult {
  kind: PersonalizationFinishKind;
  launchExploreFeedBuilding: boolean;
  resultOk: boolean;
}

export type PersonalizationNextResult =
  | { kind: 'advanced'; page: PersonalizationPage; index: number }
  | { kind: 'finished'; finish: PersonalizationFinishResult };

export interface OnboardingBottomBarState {
  showSkip: boolean;
  showPageIndicator: boolean;
  pageIndex: number;
  pageCount: number;
  pageIndicatorLabel: string;
  nextLabel: string;
  isLastPage: boolean;
}

export function onboardingBottomBarState(
  pageIndex: number,
  pageCount: number,
  showSkip: boolean = true
): OnboardingBottomBarState {
  const count = Math.max(1, pageCount || 1);
  const index = Math.max(0, Math.min(pageIndex || 0, count - 1));
  const last = index >= count - 1;
  return {
    showSkip: showSkip && count > 1,
    showPageIndicator: count > 1,
    pageIndex: index,
    pageCount: count,
    pageIndicatorLabel: String(index + 1) + '/' + String(count),
    nextLabel: last ? 'Done' : 'Next',
    isLastPage: last
  };
}

export type HomeContentStateKind = 'Loading' | 'Empty' | 'Success' | 'Error';

export interface HomePreferencePreviewContent {
  title: string;
  description: string;
  imageUrl: string;
  tag: string;
}

export interface HomePreferenceScreenState {
  selectedType: 'COMMUNITY' | 'PERSONALIZED';
  communityKind: HomeContentStateKind;
  personalizedKind: HomeContentStateKind;
  communityItems: HomePreferencePreviewContent[];
  personalizedItems: HomePreferencePreviewContent[];
  message: string;
}

export function homePreferenceScreenState(
  selectedType: 'COMMUNITY' | 'PERSONALIZED' = 'COMMUNITY',
  communityItems: HomePreferencePreviewContent[] = [],
  personalizedItems: HomePreferencePreviewContent[] = [],
  communityKind: HomeContentStateKind = 'Success',
  personalizedKind: HomeContentStateKind = 'Success',
  message: string = ''
): HomePreferenceScreenState {
  return {
    selectedType: selectedType === 'PERSONALIZED' ? 'PERSONALIZED' : 'COMMUNITY',
    communityKind,
    personalizedKind,
    communityItems: communityItems.slice(),
    personalizedItems: personalizedItems.slice(),
    message: message || ''
  };
}

export interface PersonalizationFlowUi {
  showInterestsOnly: boolean;
  screens: PersonalizationPage[];
  pageIndex: number;
  pageCount: number;
  currentPage: PersonalizationPage;
  showPageIndicator: boolean;
  showSkip: boolean;
  pageIndicatorLabel: string;
  nextLabel: string;
  isLastPage: boolean;
  finished: boolean;
  finish: PersonalizationFinishResult | null;
  building: boolean;
  buildingElapsedMs: number;
  buildingFinished: boolean;
  homePreference: HomePreferenceScreenState;
  selectionBar: SelectionBottomBarState;
  curiosityCopy: CuriosityOnboardingCopy;
  actionSource: PersonalizationActionSource;
}

/**
 * Android PersonalizationActivity + PersonalizationScreen pager chrome
 * (CURIOSITY → INTERESTS → HOME_PREFERENCE, or INTERESTS-only) + ExploreFeedBuilding auto-finish.
 */
export class PersonalizationFlowController {
  private showInterestsOnly = false;
  private screens: PersonalizationPage[] = personalizationScreens(false);
  private pageIndex = 0;
  private finished = false;
  private finish: PersonalizationFinishResult | null = null;
  private readonly building = new ExploreFeedBuildingController();
  private homePreference: HomePreferenceScreenState = homePreferenceScreenState();
  private selectedCount = 0;

  open(showInterestsOnly: boolean = false, selectedCount: number = 0): PersonalizationFlowUi {
    this.showInterestsOnly = !!showInterestsOnly;
    this.screens = personalizationScreens(this.showInterestsOnly);
    this.pageIndex = 0;
    this.finished = false;
    this.finish = null;
    this.building.reset();
    this.selectedCount = Math.max(0, selectedCount || 0);
    this.homePreference = homePreferenceScreenState(
      this.showInterestsOnly ? 'PERSONALIZED' : 'COMMUNITY'
    );
    return this.ui();
  }

  setSelectedCount(count: number): void {
    this.selectedCount = Math.max(0, count || 0);
  }

  setHomePreferenceType(type: 'COMMUNITY' | 'PERSONALIZED'): HomePreferenceScreenState {
    this.homePreference = homePreferenceScreenState(
      type,
      this.homePreference.communityItems,
      this.homePreference.personalizedItems,
      this.homePreference.communityKind,
      this.homePreference.personalizedKind,
      this.homePreference.message
    );
    return this.homePreference;
  }

  setHomePreferencePreview(
    communityItems: HomePreferencePreviewContent[],
    personalizedItems: HomePreferencePreviewContent[],
    communityKind: HomeContentStateKind = 'Success',
    personalizedKind: HomeContentStateKind = 'Success'
  ): HomePreferenceScreenState {
    this.homePreference = homePreferenceScreenState(
      this.homePreference.selectedType,
      communityItems,
      personalizedItems,
      communityKind,
      personalizedKind,
      this.homePreference.message
    );
    return this.homePreference;
  }

  ui(): PersonalizationFlowUi {
    const pageCount = this.screens.length;
    const pageIndex = Math.max(0, Math.min(this.pageIndex, pageCount - 1));
    const currentPage = this.screens[pageIndex] || 'INTERESTS';
    const bar = onboardingBottomBarState(pageIndex, pageCount, !this.showInterestsOnly);
    return {
      showInterestsOnly: this.showInterestsOnly,
      screens: this.screens.slice(),
      pageIndex,
      pageCount,
      currentPage,
      showPageIndicator: bar.showPageIndicator,
      showSkip: bar.showSkip,
      pageIndicatorLabel: bar.pageIndicatorLabel,
      nextLabel: bar.nextLabel,
      isLastPage: bar.isLastPage,
      finished: this.finished,
      finish: this.finish ? Object.assign({}, this.finish) : null,
      building: this.building.isRunning(),
      buildingElapsedMs: this.building.elapsed(),
      buildingFinished: this.building.isFinished(),
      homePreference: {
        selectedType: this.homePreference.selectedType,
        communityKind: this.homePreference.communityKind,
        personalizedKind: this.homePreference.personalizedKind,
        communityItems: this.homePreference.communityItems.slice(),
        personalizedItems: this.homePreference.personalizedItems.slice(),
        message: this.homePreference.message
      },
      selectionBar: selectionBottomBarState(this.selectedCount),
      curiosityCopy: curiosityOnboardingCopy(),
      actionSource: pageActionSource(currentPage, this.showInterestsOnly)
    };
  }

  skip(): PersonalizationFinishResult {
    const result: PersonalizationFinishResult = {
      kind: 'skip',
      launchExploreFeedBuilding: false,
      resultOk: false
    };
    this.finished = true;
    this.finish = result;
    this.building.reset();
    return Object.assign({}, result);
  }

  next(): PersonalizationNextResult {
    if (this.finished && this.finish) {
      return { kind: 'finished', finish: Object.assign({}, this.finish) };
    }
    if (this.pageIndex < this.screens.length - 1) {
      this.pageIndex += 1;
      return { kind: 'advanced', page: this.screens[this.pageIndex], index: this.pageIndex };
    }
    return { kind: 'finished', finish: this.complete() };
  }

  complete(): PersonalizationFinishResult {
    const result: PersonalizationFinishResult = this.showInterestsOnly
      ? { kind: 'complete_interests_only', launchExploreFeedBuilding: false, resultOk: true }
      : { kind: 'complete_full', launchExploreFeedBuilding: true, resultOk: true };
    this.finished = true;
    this.finish = result;
    if (result.launchExploreFeedBuilding) {
      this.building.start();
    }
    return Object.assign({}, result);
  }

  tickBuilding(elapsedMs: number): ExploreFeedBuildingTick {
    if (!this.building.isRunning() && !this.building.isFinished()) {
      if (this.finish && this.finish.launchExploreFeedBuilding) this.building.start();
      else return 'finished';
    }
    return this.building.tick(elapsedMs);
  }

  reset(): PersonalizationFlowUi {
    return this.open(this.showInterestsOnly, this.selectedCount);
  }
}
