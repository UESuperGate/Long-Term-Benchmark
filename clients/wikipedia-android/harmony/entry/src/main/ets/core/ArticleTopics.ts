import { StateStorage } from './WikiModel';

/**
 * r/50585→r/50603 app/topics later-only application body.
 * Ports ArticleTopics registry (with taxonIds) + PageTopic store /
 * TopicReadStats aggregations + PCS `pcs:topics` PageMetadata ingest.
 * Not full Room DAO SQL / interest onboarding UI parity.
 */

export const MAX_TOPICS_PER_PAGE = 5;
/** Android PageMetadata / PCS meta property for article-topic scores. */
export const PCS_TOPICS_META_PROPERTY = 'pcs:topics';

export interface ArticleTopic {
  topicId: string;
  queryTopicId: string;
  taxonIds: string[];
  /** Human label derived from topicId (Android uses R.string.*). */
  label: string;
}

export interface PageTopic {
  lang: string;
  namespace: string;
  apiTitle: string;
  topic: string;
  score: number;
}

export interface TopicScore {
  topic: string;
  score: number;
}

export interface PageTopicEntry {
  lang: string;
  namespace: string;
  apiTitle: string;
}

export function pageTopicEntry(lang: string, namespace: string, apiTitle: string): PageTopicEntry {
  return { lang, namespace, apiTitle: apiTitleOf(apiTitle) };
}

export function topicScore(topic: string, score: number): TopicScore {
  return { topic, score };
}

export interface TopicReadStats {
  topic: string;
  articleCount: number;
  timeSpentSec: number;
}

export interface HistoryReadEntry {
  lang: string;
  namespace: string;
  apiTitle: string;
  timestamp: number;
  timeSpentSec?: number;
}

export function historyReadEntry(
  lang: string,
  namespace: string,
  apiTitle: string,
  timestamp: number,
  timeSpentSec: number = 0
): HistoryReadEntry {
  return { lang, namespace, apiTitle, timestamp, timeSpentSec };
}

function labelFromTopicId(topicId: string): string {
  return topicId.split('-').map((part) => part ? part[0].toUpperCase() + part.slice(1) : part).join(' ');
}

export const ARTICLE_TOPICS: ArticleTopic[] = [
  { topicId: "architecture", queryTopicId: "architecture", taxonIds: ["Culture.Visual_arts.Architecture"], label: labelFromTopicId("architecture") },
  { topicId: "art", queryTopicId: "visual-arts", taxonIds: ["Culture.Visual_arts.Visual_arts*"], label: labelFromTopicId("art") },
  { topicId: "comics-and-anime", queryTopicId: "comics-and-anime", taxonIds: ["Culture.Visual_arts.Comics_and_Anime"], label: labelFromTopicId("comics-and-anime") },
  { topicId: "entertainment", queryTopicId: "entertainment", taxonIds: ["Culture.Media.Entertainment", "Culture.Media.Radio"], label: labelFromTopicId("entertainment") },
  { topicId: "fashion", queryTopicId: "fashion", taxonIds: ["Culture.Visual_arts.Fashion"], label: labelFromTopicId("fashion") },
  { topicId: "literature", queryTopicId: "books", taxonIds: ["Culture.Media.Books"], label: labelFromTopicId("literature") },
  { topicId: "music", queryTopicId: "music", taxonIds: ["Culture.Media.Music"], label: labelFromTopicId("music") },
  { topicId: "performing-arts", queryTopicId: "performing-arts", taxonIds: ["Culture.Performing_arts"], label: labelFromTopicId("performing-arts") },
  { topicId: "sports", queryTopicId: "sports", taxonIds: ["Culture.Sports"], label: labelFromTopicId("sports") },
  { topicId: "tv-and-film", queryTopicId: "films", taxonIds: ["Culture.Media.Films", "Culture.Media.Television"], label: labelFromTopicId("tv-and-film") },
  { topicId: "video-games", queryTopicId: "video-games", taxonIds: ["Culture.Media.Video_games"], label: labelFromTopicId("video-games") },
  { topicId: "biography", queryTopicId: "biography", taxonIds: ["Culture.Biography.Biography*"], label: labelFromTopicId("biography") },
  { topicId: "women", queryTopicId: "women", taxonIds: ["Culture.Biography.Women"], label: labelFromTopicId("women") },
  { topicId: "business-and-economics", queryTopicId: "business-and-economics", taxonIds: ["History_and_Society.Business_and_economics"], label: labelFromTopicId("business-and-economics") },
  { topicId: "education", queryTopicId: "education", taxonIds: ["History_and_Society.Education"], label: labelFromTopicId("education") },
  { topicId: "food-and-drink", queryTopicId: "food-and-drink", taxonIds: ["Culture.Food_and_drink"], label: labelFromTopicId("food-and-drink") },
  { topicId: "history", queryTopicId: "history", taxonIds: ["History_and_Society.History"], label: labelFromTopicId("history") },
  { topicId: "military-and-warfare", queryTopicId: "military-and-warfare", taxonIds: ["History_and_Society.Military_and_warfare"], label: labelFromTopicId("military-and-warfare") },
  { topicId: "philosophy-and-religion", queryTopicId: "philosophy-and-religion", taxonIds: ["Culture.Philosophy_and_religion"], label: labelFromTopicId("philosophy-and-religion") },
  { topicId: "politics-and-government", queryTopicId: "politics-and-government", taxonIds: ["History_and_Society.Politics_and_government"], label: labelFromTopicId("politics-and-government") },
  { topicId: "society", queryTopicId: "society", taxonIds: ["History_and_Society.Society"], label: labelFromTopicId("society") },
  { topicId: "transportation", queryTopicId: "transportation", taxonIds: ["History_and_Society.Transportation"], label: labelFromTopicId("transportation") },
  { topicId: "biology", queryTopicId: "biology", taxonIds: ["STEM.Biology"], label: labelFromTopicId("biology") },
  { topicId: "chemistry", queryTopicId: "chemistry", taxonIds: ["STEM.Chemistry"], label: labelFromTopicId("chemistry") },
  { topicId: "computers-and-internet", queryTopicId: "internet-culture", taxonIds: ["Culture.Internet_culture", "Culture.Media.Software", "STEM.Computing"], label: labelFromTopicId("computers-and-internet") },
  { topicId: "earth-and-environment", queryTopicId: "geographical", taxonIds: ["Geography.Geographical", "STEM.Earth_and_environment"], label: labelFromTopicId("earth-and-environment") },
  { topicId: "engineering", queryTopicId: "engineering", taxonIds: ["STEM.Engineering"], label: labelFromTopicId("engineering") },
  { topicId: "general-science", queryTopicId: "stem", taxonIds: ["STEM.STEM*"], label: labelFromTopicId("general-science") },
  { topicId: "mathematics", queryTopicId: "mathematics", taxonIds: ["STEM.Mathematics"], label: labelFromTopicId("mathematics") },
  { topicId: "medicine-and-health", queryTopicId: "medicine-and-health", taxonIds: ["STEM.Medicine_&_Health"], label: labelFromTopicId("medicine-and-health") },
  { topicId: "physics", queryTopicId: "physics", taxonIds: ["STEM.Physics", "STEM.Space"], label: labelFromTopicId("physics") },
  { topicId: "technology", queryTopicId: "technology", taxonIds: ["STEM.Technology"], label: labelFromTopicId("technology") },
  { topicId: "africa", queryTopicId: "africa", taxonIds: ["Geography.Regions.Africa.Africa*", "Geography.Regions.Africa.Eastern_Africa", "Geography.Regions.Africa.Western_Africa", "Geography.Regions.Africa.Central_Africa", "Geography.Regions.Africa.Northern_Africa", "Geography.Regions.Africa.Southern_Africa"], label: labelFromTopicId("africa") },
  { topicId: "asia", queryTopicId: "asia", taxonIds: ["Geography.Regions.Asia.Asia*", "Geography.Regions.Asia.North_Asia", "Geography.Regions.Asia.Central_Asia", "Geography.Regions.Asia.West_Asia", "Geography.Regions.Asia.South_Asia", "Geography.Regions.Asia.Southeast_Asia", "Geography.Regions.Asia.East_Asia"], label: labelFromTopicId("asia") },
  { topicId: "central-america", queryTopicId: "central-america", taxonIds: ["Geography.Regions.Americas.Central_America"], label: labelFromTopicId("central-america") },
  { topicId: "europe", queryTopicId: "europe", taxonIds: ["Geography.Regions.Europe.Europe*", "Geography.Regions.Europe.Eastern_Europe", "Geography.Regions.Europe.Northern_Europe", "Geography.Regions.Europe.Southern_Europe", "Geography.Regions.Europe.Western_Europe"], label: labelFromTopicId("europe") },
  { topicId: "north-america", queryTopicId: "north-america", taxonIds: ["Geography.Regions.Americas.North_America"], label: labelFromTopicId("north-america") },
  { topicId: "oceania", queryTopicId: "oceania", taxonIds: ["Geography.Regions.Oceania"], label: labelFromTopicId("oceania") },
  { topicId: "south-america", queryTopicId: "south-america", taxonIds: ["Geography.Regions.Americas.South_America"], label: labelFromTopicId("south-america") },
];

export function articleTopicById(topicId: string): ArticleTopic | null {
  return ARTICLE_TOPICS.find((topic) => topic.topicId === topicId) || null;
}

export function articleTopicByQueryId(queryTopicId: string): ArticleTopic | null {
  return ARTICLE_TOPICS.find((topic) => topic.queryTopicId === queryTopicId) || null;
}

export function articleTopicByTaxonId(taxonId: string): ArticleTopic | null {
  return ARTICLE_TOPICS.find((topic) => topic.taxonIds.indexOf(taxonId) >= 0) || null;
}

export function topicPageKey(lang: string, namespace: string, apiTitle: string): string {
  return lang + '|' + namespace + '|' + apiTitleOf(apiTitle);
}

/** Android HistoryEntry.apiTitle form (spaces → underscores). */
export function apiTitleOf(title: string): string {
  return String(title || '').trim().replace(/ /g, '_');
}

function decodeHtmlEntities(value: string): string {
  return String(value || '')
    .replace(/&quot;/g, '"')
    .replace(/&#34;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&amp;/g, '&');
}

function metaAttribute(tag: string, name: string): string {
  const pattern = new RegExp(
    '(?:^|\\s)' + name + '\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\'|([^\\s>]+))',
    'i'
  );
  const match = pattern.exec(tag);
  return match ? (match[1] ?? match[2] ?? match[3] ?? '') : '';
}

/**
 * Android PageMetadata.topics: parse PCS meta content JSON
 * `[{"topic":"STEM.Biology","score":0.98}, ...]` (taxon ids).
 */
export function parsePcsTopicsMetaContent(raw: string): TopicScore[] {
  const text = decodeHtmlEntities(String(raw || '')).trim();
  if (!text) return [];
  let parsed: TopicScore[] = [];
  try {
    const value = JSON.parse(text);
    if (!Array.isArray(value)) return [];
    parsed = value as TopicScore[];
  } catch (_error) {
    return [];
  }
  const out: TopicScore[] = [];
  for (const row of parsed) {
    if (!row) continue;
    const topic = String(row.topic || '').trim();
    if (!topic) continue;
    const score = typeof row.score === 'number' ? row.score : Number(row.score);
    out.push({ topic, score: Number.isFinite(score) ? score : 0 });
  }
  return out;
}

/** Extract `meta[property="pcs:topics"]` from mobile-html. */
export function extractPcsTopicsFromHtml(html: string): TopicScore[] {
  const tags = String(html || '').match(/<meta\b[^>]*>/gi) || [];
  for (const tag of tags) {
    const property = metaAttribute(tag, 'property');
    if (property.toLowerCase() !== PCS_TOPICS_META_PROPERTY) continue;
    return parsePcsTopicsMetaContent(metaAttribute(tag, 'content'));
  }
  return [];
}

/**
 * Map PCS taxon ids → ArticleTopics.topicId scores (best matching taxon wins).
 * Android PageTopic rows keep raw taxon strings; this helper is for catalog joins / UI.
 */
export function mapTaxonScoresToTopicIds(scores: TopicScore[]): TopicScore[] {
  const best = new Map<string, number>();
  for (const item of scores || []) {
    const articleTopic = articleTopicByTaxonId(item.topic);
    if (!articleTopic) continue;
    const prev = best.get(articleTopic.topicId);
    const score = typeof item.score === 'number' ? item.score : 0;
    if (prev === undefined || score > prev) best.set(articleTopic.topicId, score);
  }
  return Array.from(best.entries()).map(([topic, score]) => ({ topic, score }));
}

/** Android PageTopic.fromMetadata: top MAX_TOPICS_PER_PAGE by score. */
export function pageTopicsFromMetadata(
  entry: PageTopicEntry,
  topics: TopicScore[]
): PageTopic[] {
  const cleaned = (topics || [])
    .filter((item) => !!item && typeof item.topic === 'string' && item.topic.length > 0)
    .slice()
    .sort((a, b) => (b.score || 0) - (a.score || 0));
  const seen = new Set<string>();
  const out: PageTopic[] = [];
  const apiTitle = apiTitleOf(entry.apiTitle);
  for (const item of cleaned) {
    if (seen.has(item.topic)) continue;
    seen.add(item.topic);
    out.push({
      lang: entry.lang,
      namespace: entry.namespace,
      apiTitle,
      topic: item.topic,
      score: typeof item.score === 'number' ? item.score : 0
    });
    if (out.length >= MAX_TOPICS_PER_PAGE) break;
  }
  return out;
}

/** PCS mobile-html → PageTopic.fromMetadata top-5 upsert. */
export async function ingestPcsTopicsFromHtml(
  store: PageTopicStore,
  entry: PageTopicEntry,
  html: string
): Promise<PageTopic[]> {
  return store.upsertFromMetadata(
    { lang: entry.lang, namespace: entry.namespace, apiTitle: apiTitleOf(entry.apiTitle) },
    extractPcsTopicsFromHtml(html)
  );
}

export interface PageTopicPersistence {
  load(): Promise<PageTopic[]>;
  save(value: PageTopic[]): Promise<void>;
}

export class MemoryPageTopicPersistence implements PageTopicPersistence {
  private rows: PageTopic[] = [];
  async load(): Promise<PageTopic[]> { return this.rows.slice(); }
  async save(value: PageTopic[]): Promise<void> { this.rows = value.slice(); }
}

export class StoragePageTopicPersistence implements PageTopicPersistence {
  constructor(private storage: StateStorage) {}
  async load(): Promise<PageTopic[]> {
    const raw = await this.storage.read();
    if (!raw) return [];
    try {
      const parsed = JSON.parse(raw);
      if (!Array.isArray(parsed)) return [];
      return parsed.filter((row) => row && typeof row.topic === 'string').map((row) => ({
        lang: String(row.lang || ''),
        namespace: String(row.namespace || '0'),
        apiTitle: String(row.apiTitle || ''),
        topic: String(row.topic || ''),
        score: typeof row.score === 'number' ? row.score : 0
      }));
    } catch (_error) {
      return [];
    }
  }
  async save(value: PageTopic[]): Promise<void> {
    await this.storage.write(JSON.stringify(value));
  }
}

function normalizeHistory(entries: HistoryReadEntry[]): HistoryReadEntry[] {
  return (entries || []).filter((entry) => !!entry && !!entry.apiTitle && typeof entry.timestamp === 'number');
}

function distinctReadsInWindow(history: HistoryReadEntry[], startMillis: number, endMillis: number): HistoryReadEntry[] {
  const seen = new Set<string>();
  const out: HistoryReadEntry[] = [];
  for (const entry of history) {
    if (entry.timestamp < startMillis || entry.timestamp > endMillis) continue;
    const key = topicPageKey(entry.lang, entry.namespace, entry.apiTitle);
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(entry);
  }
  return out;
}

function timeSpentFor(entry: HistoryReadEntry, history: HistoryReadEntry[]): number {
  if (typeof entry.timeSpentSec === 'number') return entry.timeSpentSec;
  let total = 0;
  for (const row of history) {
    if (row.lang === entry.lang && row.namespace === entry.namespace && row.apiTitle === entry.apiTitle) {
      total += typeof row.timeSpentSec === 'number' ? row.timeSpentSec : 0;
    }
  }
  return total;
}

export function topTopicsByArticleCount(
  topics: PageTopic[],
  history: HistoryReadEntry[],
  startMillis: number,
  endMillis: number,
  limit: number = 10
): TopicReadStats[] {
  const reads = distinctReadsInWindow(normalizeHistory(history), startMillis, endMillis);
  const byPage = new Map<string, PageTopic[]>();
  for (const row of topics) {
    const key = topicPageKey(row.lang, row.namespace, row.apiTitle);
    const list = byPage.get(key) || [];
    list.push(row);
    byPage.set(key, list);
  }
  const stats = new Map<string, TopicReadStats>();
  for (const entry of reads) {
    const key = topicPageKey(entry.lang, entry.namespace, entry.apiTitle);
    const pageTopics = byPage.get(key) || [];
    const spent = timeSpentFor(entry, history);
    for (const topic of pageTopics) {
      const current = stats.get(topic.topic) || { topic: topic.topic, articleCount: 0, timeSpentSec: 0 };
      current.articleCount += 1;
      current.timeSpentSec += spent;
      stats.set(topic.topic, current);
    }
  }
  return Array.from(stats.values())
    .sort((a, b) => b.articleCount - a.articleCount || b.timeSpentSec - a.timeSpentSec || a.topic.localeCompare(b.topic))
    .slice(0, limit);
}

export function topTopicsByTimeSpent(
  topics: PageTopic[],
  history: HistoryReadEntry[],
  startMillis: number,
  endMillis: number,
  limit: number = 10
): TopicReadStats[] {
  const byCount = topTopicsByArticleCount(topics, history, startMillis, endMillis, Number.MAX_SAFE_INTEGER);
  return byCount
    .slice()
    .sort((a, b) => b.timeSpentSec - a.timeSpentSec || b.articleCount - a.articleCount || a.topic.localeCompare(b.topic))
    .slice(0, limit);
}

export function findEntriesByTopic(
  topic: string,
  topics: PageTopic[],
  history: HistoryReadEntry[],
  startMillis: number = 0,
  endMillis: number = Number.MAX_SAFE_INTEGER,
  limit: number = 100
): HistoryReadEntry[] {
  const matching = new Set(
    topics.filter((row) => row.topic === topic).map((row) => topicPageKey(row.lang, row.namespace, row.apiTitle))
  );
  const latest = new Map<string, HistoryReadEntry>();
  for (const entry of normalizeHistory(history)) {
    if (entry.timestamp < startMillis || entry.timestamp > endMillis) continue;
    const key = topicPageKey(entry.lang, entry.namespace, entry.apiTitle);
    if (!matching.has(key)) continue;
    const existing = latest.get(key);
    if (!existing || entry.timestamp > existing.timestamp) latest.set(key, entry);
  }
  return Array.from(latest.values())
    .sort((a, b) => b.timestamp - a.timestamp)
    .slice(0, limit);
}

export class PageTopicStore {
  private rows: PageTopic[] = [];
  constructor(private persistence: PageTopicPersistence) {}
  async refresh(): Promise<PageTopic[]> {
    this.rows = await this.persistence.load();
    return this.snapshot();
  }
  snapshot(): PageTopic[] { return this.rows.slice(); }
  async findTopicsFor(lang: string, namespace: string, apiTitle: string): Promise<PageTopic[]> {
    const title = apiTitleOf(apiTitle);
    return this.rows
      .filter((row) => row.lang === lang && row.namespace === namespace && row.apiTitle === title)
      .slice()
      .sort((a, b) => b.score - a.score);
  }
  async deleteTopicsFor(lang: string, namespace: string, apiTitle: string): Promise<void> {
    const title = apiTitleOf(apiTitle);
    this.rows = this.rows.filter(
      (row) => !(row.lang === lang && row.namespace === namespace && row.apiTitle === title)
    );
    await this.persistence.save(this.rows);
  }
  async deleteAll(): Promise<void> {
    this.rows = [];
    await this.persistence.save(this.rows);
  }
  async upsertForPage(
    entry: PageTopicEntry,
    topics: PageTopic[]
  ): Promise<PageTopic[]> {
    const normalized = pageTopicEntry(entry.lang, entry.namespace, entry.apiTitle);
    await this.deleteTopicsFor(normalized.lang, normalized.namespace, normalized.apiTitle);
    if (topics.length) {
      this.rows = this.rows.concat(topics.map((row) => ({
        lang: row.lang,
        namespace: row.namespace,
        apiTitle: apiTitleOf(row.apiTitle),
        topic: row.topic,
        score: row.score
      })));
      await this.persistence.save(this.rows);
    }
    return this.findTopicsFor(normalized.lang, normalized.namespace, normalized.apiTitle);
  }
  async upsertFromMetadata(
    entry: PageTopicEntry,
    scores: TopicScore[]
  ): Promise<PageTopic[]> {
    return this.upsertForPage(entry, pageTopicsFromMetadata(entry, scores));
  }
  async ingestFromHtml(entry: PageTopicEntry, html: string): Promise<PageTopic[]> {
    return ingestPcsTopicsFromHtml(this, entry, html);
  }
  topByArticleCount(history: HistoryReadEntry[], startMillis: number, endMillis: number, limit: number = 10): TopicReadStats[] {
    return topTopicsByArticleCount(this.rows, history, startMillis, endMillis, limit);
  }
  topByTimeSpent(history: HistoryReadEntry[], startMillis: number, endMillis: number, limit: number = 10): TopicReadStats[] {
    return topTopicsByTimeSpent(this.rows, history, startMillis, endMillis, limit);
  }
  entriesForTopic(topic: string, history: HistoryReadEntry[], startMillis: number = 0, endMillis: number = Number.MAX_SAFE_INTEGER, limit: number = 100): HistoryReadEntry[] {
    return findEntriesByTopic(topic, this.rows, history, startMillis, endMillis, limit);
  }
}

