import { Article, PageImage, htmlText } from './WikiModel';

// REST models correspond to the pinned Android AggregatedFeedContent and PageSummary.
export interface FeedPage { title?: string; titles?: FeedTitles; pageid?: number; description?: string; extract?: string; thumbnail?: PageImage; views?: number; }
export interface FeedTitles { canonical?: string; normalized?: string; display?: string; }
export interface FeedNews { story: string; links: FeedPage[]; }
export interface FeedEvent { text: string; year: number; pages: FeedPage[]; }
export interface FeedText { text?: string; lang?: string; }
export interface FeedLicense { type?: string; code?: string; url?: string; }
export interface FeedPicture { title: string; thumbnail?: PageImage; image?: PageImage; original?: PageImage; description?: FeedText; artist?: FeedText; license?: FeedLicense; file_page?: string; }
export interface FeedResponse { tfa?: FeedPage; mostread?: FeedTopRead; news?: FeedNews[]; image?: FeedPicture; onthisday?: FeedEvent[]; }
export interface FeedTopRead { date: string; articles: FeedPage[]; }
export interface FeedCard { id: string; kind: string; title: string; text: string; pages: Article[]; image: string; artist: string; license: string; licenseUrl: string; fileTitle: string; }
export interface FeedPreference { kind: string; enabled: boolean; }
export const feedKinds: string[] = ['featured', 'popular', 'picture', 'news', 'onthisday'];
export function defaultFeedPreferences(): FeedPreference[] { return feedKinds.map((kind) => ({ kind, enabled:true })); }
export function validateFeedPreferences(items: FeedPreference[]): void {
  if (items.length !== feedKinds.length || new Set(items.map((item) => item.kind)).size !== feedKinds.length || items.some((item) => !feedKinds.includes(item.kind) || typeof item.enabled !== 'boolean')) throw new Error('Invalid Explore preferences');
}
export function feedDate(value: string): string {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new Error('Use a date in YYYY-MM-DD format');
  const date = new Date(value + 'T00:00:00Z');
  if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0,10) !== value) throw new Error('Invalid Explore date');
  return value.replace(/-/g, '/');
}
export function previousFeedDate(value: string): string { feedDate(value); return new Date(new Date(value + 'T00:00:00Z').getTime() - 86400000).toISOString().slice(0,10); }
export function feedPage(page: FeedPage, language: string): Article {
  return { language, title:page.titles?.canonical || page.title || page.titles?.normalized || '', pageId:page.pageid || 0, revision:0, description:page.description || page.extract || '', thumbnail:secureImage(page.thumbnail?.source || '') };
}
function secureImage(value: string): string { return /^https:\/\//i.test(value) ? value : value.startsWith('//') ? 'https:' + value : ''; }
function card(id: string, kind: string, title: string, text: string, pages: Article[]): FeedCard {
  return { id, kind, title, text:htmlText(text), pages:pages.filter((page) => !!page.title), image:'', artist:'', license:'', licenseUrl:'', fileTitle:'' };
}
export function feedCards(data: FeedResponse, language: string, date: string, today: string): FeedCard[] {
  feedDate(date); const result: FeedCard[] = [];
  if (data.tfa) result.push(card(date + '-featured', 'featured', 'Featured article', data.tfa.extract || '', [feedPage(data.tfa, language)]));
  if (data.mostread?.articles?.length) result.push(card(date + '-popular', 'popular', 'Most read · ' + data.mostread.date, '', data.mostread.articles.map((page) => feedPage(page, language))));
  if (data.image) {
    const picture = data.image, item = card(date + '-picture', 'picture', 'Picture of the day', picture.description?.text || '', []);
    item.image = secureImage(picture.thumbnail?.source || picture.image?.source || picture.original?.source || ''); item.fileTitle = picture.title;
    item.artist = htmlText(picture.artist?.text || ''); item.license = picture.license?.type || picture.license?.code || ''; item.licenseUrl = secureImage(picture.license?.url || ''); result.push(item);
  }
  // The original client only shows current news for age zero.
  if (date === today) (data.news || []).forEach((news, index) => result.push(card(date + '-news-' + index, 'news', 'In the news', news.story, (news.links || []).map((page) => feedPage(page, language)))));
  (data.onthisday || []).forEach((event, index) => result.push(card(date + '-event-' + index, 'onthisday', 'On this day · ' + event.year, event.text, (event.pages || []).map((page) => feedPage(page, language)))));
  return result;
}
export function visibleFeedCards(cards: FeedCard[], preferences: FeedPreference[]): FeedCard[] {
  validateFeedPreferences(preferences); const result: FeedCard[] = [];
  preferences.filter((item) => item.enabled).forEach((item) => result.push(...cards.filter((entry) => entry.kind === item.kind))); return result;
}

/**
 * r/50590 AggregatedFeedContentClient ctor deltas (scoped):
 * OnThisDayCard(events: List, age, wiki) and TopReadListCard(articles, age, site).
 * Not full coordinator / Compose module container parity.
 */
export interface AggregatedOnThisDayCard {
  kind: 'onthisday';
  age: number;
  language: string;
  events: FeedEvent[];
  text: string;
  year: number;
  pages: Article[];
}

export interface AggregatedTopReadCard {
  kind: 'popular';
  age: number;
  language: string;
  date: string;
  pages: Article[];
}

export function aggregatedOnThisDayCard(
  events: FeedEvent[],
  age: number,
  language: string
): AggregatedOnThisDayCard | null {
  if (!events || !events.length) return null;
  const first = events[0];
  return {
    kind: 'onthisday',
    age: age | 0,
    language,
    events: events.slice(),
    text: htmlText(first.text || ''),
    year: first.year | 0,
    pages: (first.pages || []).map((page) => feedPage(page, language))
  };
}

export function aggregatedTopReadCard(
  mostread: FeedTopRead | undefined,
  age: number,
  language: string
): AggregatedTopReadCard | null {
  if (!mostread || !mostread.articles || !mostread.articles.length) return null;
  return {
    kind: 'popular',
    age: age | 0,
    language,
    date: mostread.date || '',
    pages: mostread.articles.map((page) => feedPage(page, language))
  };
}

export function aggregatedCommunityCards(
  data: FeedResponse,
  language: string,
  date: string,
  today: string,
  age: number = 0
): FeedCard[] {
  // Keep Explore card families, then overlay r/50590 age-aware aggregated helpers for protocol identity.
  const cards = feedCards(data, language, date, today);
  const onThisDay = aggregatedOnThisDayCard((data.onthisday || []).slice(0, 1), age, language);
  const topRead = aggregatedTopReadCard(data.mostread, age, language);
  return cards.map((entry) => {
    if (entry.kind === 'onthisday' && onThisDay) {
      return Object.assign({}, entry, { id: entry.id + '-age-' + String(age), text: onThisDay.text });
    }
    if (entry.kind === 'popular' && topRead) {
      return Object.assign({}, entry, { id: entry.id + '-age-' + String(age) });
    }
    return entry;
  });
}

/**
 * r/50590 AggregatedFeedContentClient multi-age deepen (scoped):
 * Android requests feed/featured for UtcDate(age) and keeps a response cache per age.
 * Not full FeedCoordinator / Material HomeScreen / Places / announcements parity.
 */
export const AGGREGATED_DEFAULT_MAX_AGE = 2;

export function utcDateForAge(today: string, age: number): string {
  feedDate(today);
  const days = age | 0;
  if (days < 0) throw new Error('Invalid aggregated feed age');
  const date = new Date(today + 'T00:00:00Z');
  date.setUTCDate(date.getUTCDate() - days);
  return date.toISOString().slice(0, 10);
}

export interface AggregatedAgeModulePayload {
  age: number;
  date: string;
  language: string;
  cards: FeedCard[];
  onThisDay: AggregatedOnThisDayCard | null;
  topRead: AggregatedTopReadCard | null;
  featuredTitle: string;
  newsCount: number;
  imageTitle: string;
}

export function buildAggregatedAgePayload(
  data: FeedResponse,
  language: string,
  date: string,
  today: string,
  age: number
): AggregatedAgeModulePayload {
  const cards = aggregatedCommunityCards(data, language, date, today, age);
  const featured = data.tfa;
  return {
    age: age | 0,
    date,
    language,
    cards,
    onThisDay: aggregatedOnThisDayCard((data.onthisday || []).slice(0, 1), age, language),
    topRead: aggregatedTopReadCard(data.mostread, age, language),
    featuredTitle: featured?.titles?.display || featured?.title || featured?.titles?.canonical || '',
    newsCount: date === today ? (data.news || []).length : 0,
    imageTitle: data.image?.title || ''
  };
}

export function flattenAggregatedAgeCards(payloads: AggregatedAgeModulePayload[]): FeedCard[] {
  const out: FeedCard[] = [];
  (payloads || []).forEach((payload) => {
    if (!payload || !payload.cards) return;
    payload.cards.forEach((card) => out.push(card));
  });
  return out;
}

/** In-memory AggregatedFeedContentClient age cache (language+age → payload). */
export class AggregatedFeedCoordinator {
  private responses = new Map<string, AggregatedAgeModulePayload>();
  private responseAge = -1;

  private cacheKey(language: string, age: number): string {
    return language + '@' + String(age | 0);
  }

  invalidate(): void {
    this.responses.clear();
    this.responseAge = -1;
  }

  cached(language: string, age: number): AggregatedAgeModulePayload | null {
    return this.responses.get(this.cacheKey(language, age)) || null;
  }

  put(payload: AggregatedAgeModulePayload): AggregatedAgeModulePayload {
    this.responses.set(this.cacheKey(payload.language, payload.age), payload);
    this.responseAge = payload.age | 0;
    return payload;
  }

  lastAge(): number {
    return this.responseAge;
  }

  ages(): number[] {
    const out: number[] = [];
    this.responses.forEach((payload) => {
      if (out.indexOf(payload.age) < 0) out.push(payload.age);
    });
    return out.sort((a, b) => a - b);
  }

  payloadsInAgeOrder(): AggregatedAgeModulePayload[] {
    return this.ages().map((age) => {
      const match = Array.from(this.responses.values()).find((row) => row.age === age);
      return match as AggregatedAgeModulePayload;
    }).filter((row) => !!row);
  }

  /**
   * Load ages 0..maxAge via fetchAge(age) → FeedResponse, cache payloads, return ordered list.
   * Mirrors AggregatedFeedContentClient BaseClient.requestAggregated over successive ages.
   */
  async loadAges(
    language: string,
    today: string,
    maxAge: number,
    fetchAge: (age: number, date: string) => Promise<FeedResponse>
  ): Promise<AggregatedAgeModulePayload[]> {
    feedDate(today);
    const limit = maxAge | 0;
    if (limit < 0) throw new Error('Invalid aggregated max age');
    const loaded: AggregatedAgeModulePayload[] = [];
    for (let age = 0; age <= limit; age += 1) {
      const date = utcDateForAge(today, age);
      const data = await fetchAge(age, date);
      loaded.push(this.put(buildAggregatedAgePayload(data, language, date, today, age)));
    }
    return loaded;
  }
}
