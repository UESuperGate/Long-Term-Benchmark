import { apiTitleOf, HistoryReadEntry, TopicReadStats } from './ArticleTopics';
import { HistoryPage, StateStorage, htmlText, pageKey } from './WikiModel';
import { validCoordinate } from './Places';

/**
 * Year-in-Review geo / fundraising / ScreenDeck deepen (app/yearinreview).
 * Ports LocationClusterer + geo slide data, hideDonateCountryCodes fundraising
 * gating, and ScreenDeck loading/error/donate-toolbar chrome on top of Round-14
 * presentation deck. Not MapLibre Compose GeoScreen pixels / donation checkout /
 * Event Platform / remote-config HTTP parity.
 */

export const YIR_YEAR = 2025;
export const MIN_READING_ARTICLES = 5;
export const MIN_READING_MINUTES = 1;
export const MAX_TOP_ARTICLES = 5;
export const MAX_TOP_TOPICS = 5;
export const MIN_SAVED_ARTICLES = 3;
export const MIN_ARTICLES_PER_MAP_CLUSTER = 2;
const MAX_YIR_GEO_VISITS = 256;
const MAX_ARTICLES_ON_MAP = 32;
export const YIR_CLUSTER_EPSILON_KM = 500;
export const YIR_CLUSTER_MIN_POINTS = 3;

export type YirSlideKind =
  | 'welcome'
  | 'reading_time'
  | 'top_articles'
  | 'reading_patterns'
  | 'top_topics'
  | 'geo'
  | 'saved'
  | 'highlights'
  | 'custom_icon';

export type YirDeckPhase = 'idle' | 'loading' | 'success' | 'error';

export interface YirArticleRef {
  title: string;
  visitCount: number;
}

/** History entries with coordinates — Android HistoryEntryWithImage geo subset. */
export interface YirGeoPage {
  displayTitle: string;
  geoLat: number;
  geoLon: number;
  countryName?: string;
  thumbnail?: string;
}

export interface YirLatLng {
  lat: number;
  lon: number;
}

export interface YirGeoCluster {
  id: number;
  locations: YirGeoPage[];
  centroid: YirLatLng | null;
}

export interface YirMapData {
  topLeft: YirLatLng;
  bottomRight: YirLatLng;
  pages: YirGeoPage[];
}

export interface YearInReviewModel {
  year: number;
  totalReadingTimeMinutes: number;
  localReadingArticlesCount: number;
  localSavedArticlesCount: number;
  localSavedArticles: string[];
  localTopVisitedArticles: YirArticleRef[];
  localTopTopics: TopicReadStats[];
  favoriteHour: number;
  favoriteDay: number;
  favoriteMonth: number;
  largestClusterLocation: YirLatLng;
  largestClusterTopLeft: YirLatLng;
  largestClusterBottomRight: YirLatLng;
  largestClusterCountryName: string;
  largestClusterArticles: string[];
  mapPages?: YirGeoPage[];
  isCustomIconUnlocked: boolean;
  slideViewedCount: number;
}

export interface YirSlide {
  kind: YirSlideKind;
  slideName: string;
  headline: string;
  body: string;
  allowDonate: boolean;
  showDonateInToolbar: boolean;
  showDonateButton?: boolean;
  items: string[];
  map?: YirMapData;
}

export interface YirDeckState {
  year: number;
  slides: YirSlide[];
  index: number;
  model: YearInReviewModel;
  phase: YirDeckPhase;
  errorMessage: string;
}

export interface YirLibrarySnapshot {
  history: HistoryReadEntry[];
  savedTitles: string[];
  userEditsCount?: number;
  donated?: boolean;
  pagesWithCoordinates?: YirGeoPage[];
}

export interface YirRemoteConfig {
  activeStart: string;
  activeEnd: string;
  hideCountryCodes: string[];
  hideDonateCountryCodes: string[];
}

export interface YirCollectiveStats {
  hoursReadEN: number;
  yearsReadEN: number;
  topReadEN: string[];
  articles: number;
  languages: number;
  viewsApps: number;
  savedArticlesApps: number;
  edits: number;
  editsEN: number;
  editsApps: number;
  bytesAddedEN: number;
  editsPerMinute: number;
}

interface YirFeedRow extends Partial<YirCollectiveStats> {
  year: number;
  hideDonateCountryCodes?: string[];
}
interface YirFeedCommon { yir?: YirFeedRow[]; }
interface YirFeedConfiguration { commonv1?: YirFeedCommon; }

export interface YirOpenOptions {
  isLoggedIn?: boolean;
  accountName?: string;
  isEnglishWiki?: boolean;
  isFundraisingAllowed?: boolean;
  geoCountry?: string;
  year?: number;
  collective?: YirCollectiveStats | null;
  resolveClusterCountryName?: (lat: number, lon: number) => string | Promise<string>;
}

export const DEFAULT_YIR_REMOTE: YirRemoteConfig = {
  activeStart: '2025-12-01T00:00:00Z',
  activeEnd: '2026-03-31T23:59:59Z',
  hideCountryCodes: [],
  hideDonateCountryCodes: []
};

function collectiveCount(value?: number): number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0 ? value : 0;
}

function yirFeedRow(configuration: string, year: number): YirFeedRow | undefined {
  const response = JSON.parse(configuration) as YirFeedConfiguration | null;
  const years = response?.commonv1?.yir;
  return Array.isArray(years) ? years.find((item: YirFeedRow) => item?.year === year) : undefined;
}

export function yirCollectiveStats(configuration: string, year: number = YIR_YEAR): YirCollectiveStats | null {
  const row = yirFeedRow(configuration, year);
  if (!row) return null;
  return {
    hoursReadEN: collectiveCount(row.hoursReadEN), yearsReadEN: collectiveCount(row.yearsReadEN),
    topReadEN: Array.isArray(row.topReadEN) ? row.topReadEN.filter((item: string) => typeof item === 'string' && !!item.trim()) : [],
    articles: collectiveCount(row.articles), languages: collectiveCount(row.languages), viewsApps: collectiveCount(row.viewsApps),
    savedArticlesApps: collectiveCount(row.savedArticlesApps), edits: collectiveCount(row.edits), editsEN: collectiveCount(row.editsEN),
    editsApps: collectiveCount(row.editsApps), bytesAddedEN: collectiveCount(row.bytesAddedEN),
    editsPerMinute: collectiveCount(row.editsPerMinute),
  };
}

export function yirGeoIpCountry(cookie: string): string {
  const parts = cookie.split(':');
  if (parts.length < 6 || parts[5] !== 'v4' || !/^[A-Z]{2}$/.test(parts[0])) return '';
  if (parts[3] && parts[4] && (!Number.isFinite(Number(parts[3])) || !Number.isFinite(Number(parts[4])))) return '';
  return parts[0];
}

export function yirFeedAllowsDonation(configuration: string, country: string, year: number = YIR_YEAR): boolean {
  const row = yirFeedRow(configuration, year);
  if (!row) return false;
  const blocked = row.hideDonateCountryCodes;
  return !Array.isArray(blocked) || !blocked.includes(country);
}

export function yirDonationLink(slide: YirSlide, language: string, country: string): string {
  const source = language + (country || 'null') + '_appmenu_yir_' + slide.slideName + '_Android';
  return 'https://donate.wikimedia.org/?wmf_medium=WikipediaApp&wmf_campaign=Android&wmf_source=' +
    encodeURIComponent(source) + '&uselang=' + encodeURIComponent(language);
}

export function yirYearBounds(year: number = YIR_YEAR): { startMillis: number; endMillis: number } {
  return {
    startMillis: Date.parse(String(year) + '-01-01T00:00:00Z'),
    endMillis: Date.parse(String(year) + '-12-31T23:59:59Z')
  };
}

export function yirGeoPages(history: HistoryPage[], startMillis: number, endMillis: number): YirGeoPage[] {
  const ordered = history.slice().sort((a, b) => b.visited - a.visited);
  // Android joins every visit to the article's current PageImage metadata.
  const latestByPage = new Map<string, HistoryPage>();
  for (const visit of ordered) {
    const key = pageKey(visit.page);
    if (!latestByPage.has(key)) latestByPage.set(key, visit);
  }
  const result: YirGeoPage[] = [];
  const seenTitles = new Set<string>();
  let matches = 0;
  for (const visit of ordered) {
    if (visit.visited < startMillis || visit.visited > endMillis) continue;
    const metadata = latestByPage.get(pageKey(visit.page))?.page;
    const coordinates = metadata?.coordinates || [];
    const coordinate = coordinates.find((point) => point.primary === true && validCoordinate(point)) ||
      coordinates.find(validCoordinate);
    // PageImage's Android query excludes both zero latitude and zero longitude.
    if (!coordinate || coordinate.lat === 0 || coordinate.lon === 0) continue;
    if (matches === MAX_YIR_GEO_VISITS) break;
    matches++;
    const title = apiTitleOf(visit.page.title);
    if (seenTitles.has(title)) continue;
    seenTitles.add(title);
    result.push({ displayTitle: htmlText(visit.page.displayTitle || visit.page.title), geoLat: coordinate.lat,
      geoLon: coordinate.lon, thumbnail: metadata?.thumbnail });
  }
  return result;
}

export function isYirAccessible(
  nowIso: string,
  geoCountry: string = '',
  config: YirRemoteConfig | null = null,
  developerOverride: boolean = false
): boolean {
  if (developerOverride) return true;
  const remote = config || DEFAULT_YIR_REMOTE;
  if (remote.hideCountryCodes.indexOf(geoCountry) >= 0) return false;
  return nowIso >= remote.activeStart && nowIso <= remote.activeEnd;
}

/** Android YearInReviewSlides isFundraisingAllowed — hideDonateCountryCodes gate. */
export function isYirFundraisingAllowed(
  geoCountry: string = '',
  config: YirRemoteConfig | null = null
): boolean {
  const remote = config || DEFAULT_YIR_REMOTE;
  const codes = remote.hideDonateCountryCodes || [];
  if (!geoCountry) return true;
  return codes.indexOf(geoCountry) < 0;
}

function dayOfWeekMonday1(date: Date): number {
  const day = date.getDay();
  return day === 0 ? 7 : day;
}

function modeIndex(counts: number[]): number {
  let best = 0;
  let bestCount = -1;
  for (let i = 0; i < counts.length; i++) {
    if (counts[i] > bestCount) {
      best = i;
      bestCount = counts[i];
    }
  }
  return best;
}

function emptyClusterPoint(): YirLatLng {
  return { lat: 0, lon: 0 };
}

function toRadians(degrees: number): number {
  return degrees * Math.PI / 180;
}

/** Haversine distance in km — Android GeoUtil.LocationClusterer.haversineDistance. */
export function yirHaversineKm(a: YirGeoPage, b: YirGeoPage): number {
  const dLat = toRadians(b.geoLat - a.geoLat);
  const dLon = toRadians(b.geoLon - a.geoLon);
  const lat1 = toRadians(a.geoLat);
  const lat2 = toRadians(b.geoLat);
  const h = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
  return 6371 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
}

function getNeighbors(
  location: YirGeoPage,
  allLocations: YirGeoPage[],
  epsilonKm: number
): YirGeoPage[] {
  const out: YirGeoPage[] = [];
  for (let i = 0; i < allLocations.length; i++) {
    const other = allLocations[i];
    if (other === location) continue;
    if (yirHaversineKm(location, other) <= epsilonKm) out.push(other);
  }
  return out;
}

function calculateCentroid(locations: YirGeoPage[]): YirLatLng {
  let latSum = 0;
  let lonSum = 0;
  for (let i = 0; i < locations.length; i++) {
    latSum += locations[i].geoLat;
    lonSum += locations[i].geoLon;
  }
  return { lat: latSum / locations.length, lon: lonSum / locations.length };
}

function expandCluster(
  location: YirGeoPage,
  neighbors: YirGeoPage[],
  cluster: YirGeoCluster,
  visited: Set<YirGeoPage>,
  allLocations: YirGeoPage[],
  epsilonKm: number,
  minPoints: number
): void {
  cluster.locations.push(location);
  let i = 0;
  while (i < neighbors.length) {
    const neighbor = neighbors[i];
    if (!visited.has(neighbor)) {
      visited.add(neighbor);
      const neighborNeighbors = getNeighbors(neighbor, allLocations, epsilonKm);
      if (neighborNeighbors.length >= minPoints) {
        for (let j = 0; j < neighborNeighbors.length; j++) {
          const candidate = neighborNeighbors[j];
          if (neighbors.indexOf(candidate) < 0) neighbors.push(candidate);
        }
      }
    }
    if (cluster.locations.indexOf(neighbor) < 0) cluster.locations.push(neighbor);
    i += 1;
  }
}

/**
 * Android GeoUtil.LocationClusterer.clusterLocations (DBSCAN-style).
 * Default YiR call uses epsilonKm=500, minPoints=3.
 */
export function clusterYirLocations(
  locations: YirGeoPage[],
  epsilonKm: number = YIR_CLUSTER_EPSILON_KM,
  minPoints: number = YIR_CLUSTER_MIN_POINTS
): YirGeoCluster[] {
  const clusters: YirGeoCluster[] = [];
  const visited = new Set<YirGeoPage>();
  let clusterId = 0;
  const list = locations || [];
  for (let i = 0; i < list.length; i++) {
    const location = list[i];
    if (visited.has(location)) continue;
    visited.add(location);
    const neighbors = getNeighbors(location, list, epsilonKm);
    if (neighbors.length < minPoints) continue;
    const cluster: YirGeoCluster = { id: clusterId++, locations: [], centroid: null };
    expandCluster(location, neighbors, cluster, visited, list, epsilonKm, minPoints);
    if (cluster.locations.length > 0) {
      cluster.centroid = calculateCentroid(cluster.locations);
      clusters.push(cluster);
    }
  }
  return clusters;
}

function clusterBounds(locations: YirGeoPage[]): { topLeft: YirLatLng; bottomRight: YirLatLng } {
  let north = -90;
  let south = 90;
  for (let i = 0; i < locations.length; i++) {
    const page = locations[i];
    if (page.geoLat > north) north = page.geoLat;
    if (page.geoLat < south) south = page.geoLat;
  }
  // Exclude the largest gap to match Android LatLngBounds across the date line.
  const longitudes = locations.map((page) => page.geoLon).sort((a, b) => a - b);
  let west = longitudes[0], east = longitudes[longitudes.length - 1];
  let gap = 360 + west - east;
  for (let index = 1; index < longitudes.length; index++) {
    const candidate = longitudes[index] - longitudes[index - 1];
    if (candidate > gap) {
      gap = candidate;
      west = longitudes[index];
      east = longitudes[index - 1];
    }
  }
  return {
    topLeft: { lat: north, lon: east },
    bottomRight: { lat: south, lon: west }
  };
}

function majorityCountryName(locations: YirGeoPage[]): string {
  const counts = new Map<string, number>();
  for (let i = 0; i < locations.length; i++) {
    const name = (locations[i].countryName || '').trim();
    if (!name) continue;
    counts.set(name, (counts.get(name) || 0) + 1);
  }
  let best = '';
  let bestCount = 0;
  counts.forEach((count, name) => {
    if (count > bestCount || (count === bestCount && name.localeCompare(best) < 0)) {
      best = name;
      bestCount = count;
    }
  });
  return best;
}

export function computeLargestYirCluster(
  pages: YirGeoPage[],
  resolveCountryName?: (lat: number, lon: number) => string
): {
  location: YirLatLng;
  topLeft: YirLatLng;
  bottomRight: YirLatLng;
  countryName: string;
  articles: string[];
  pagesOrdered: YirGeoPage[];
} {
  const empty = {
    location: emptyClusterPoint(),
    topLeft: emptyClusterPoint(),
    bottomRight: emptyClusterPoint(),
    countryName: '',
    articles: [] as string[],
    pagesOrdered: (pages || []).slice()
  };
  const list = (pages || []).filter(
    (page) => page && Number.isFinite(page.geoLat) && Number.isFinite(page.geoLon)
  ).slice(0, MAX_YIR_GEO_VISITS);
  if (list.length <= MIN_ARTICLES_PER_MAP_CLUSTER) return empty;

  const clusters = clusterYirLocations(list, YIR_CLUSTER_EPSILON_KM, YIR_CLUSTER_MIN_POINTS);
  let largest: YirGeoCluster | null = null;
  for (let i = 0; i < clusters.length; i++) {
    const cluster = clusters[i];
    if (!largest || cluster.locations.length > largest.locations.length) largest = cluster;
  }
  if (!largest || !largest.centroid || largest.locations.length < MIN_ARTICLES_PER_MAP_CLUSTER) {
    return empty;
  }

  const bounds = clusterBounds(largest.locations);
  let countryName = '';
  if (resolveCountryName) {
    countryName = (resolveCountryName(largest.centroid.lat, largest.centroid.lon) || '').trim();
  }
  if (!countryName) countryName = majorityCountryName(largest.locations);

  const articles = largest.locations
    .map((page) => page.displayTitle)
    .filter((title) => !!title)
    .slice(0, MIN_ARTICLES_PER_MAP_CLUSTER);

  const remainder = list.filter((page) => largest!.locations.indexOf(page) < 0);
  return {
    location: { lat: largest.centroid.lat, lon: largest.centroid.lon },
    topLeft: bounds.topLeft,
    bottomRight: bounds.bottomRight,
    countryName,
    articles,
    pagesOrdered: largest.locations.concat(remainder)
  };
}

export function buildYearInReviewModel(
  library: YirLibrarySnapshot,
  topics: TopicReadStats[],
  year: number = YIR_YEAR,
  resolveClusterCountryName?: (lat: number, lon: number) => string
): YearInReviewModel {
  const bounds = yirYearBounds(year);
  const inRange = (library.history || []).filter(
    (row) => row.timestamp >= bounds.startMillis && row.timestamp <= bounds.endMillis
  );
  const byTitle = new Map<string, YirArticleRef>();
  const pageSeconds = new Map<string, number>();
  let totalSec = 0;
  const hourCounts = new Array<number>(24).fill(0);
  const dayCounts = new Array<number>(8).fill(0);
  const monthCounts = new Array<number>(13).fill(0);
  inRange.forEach((row) => {
    const title = row.apiTitle;
    const prev = byTitle.get(title) || { title, visitCount: 0 };
    prev.visitCount += 1;
    byTitle.set(title, prev);
    // PageImage holds cumulative time per language/article, not per visit.
    const key=row.lang+'\u0000'+row.apiTitle;
    pageSeconds.set(key,Math.max(pageSeconds.get(key) || 0,typeof row.timeSpentSec === 'number' ? row.timeSpentSec : 0));
    const when = new Date(row.timestamp);
    hourCounts[when.getHours()] += 1;
    dayCounts[dayOfWeekMonday1(when)] += 1;
    monthCounts[when.getMonth() + 1] += 1;
  });
  pageSeconds.forEach((seconds)=>{totalSec+=seconds;});
  const topVisited = Array.from(byTitle.values())
    .filter((entry)=>entry.visitCount>1)
    .sort((a, b) => b.visitCount - a.visitCount || a.title.localeCompare(b.title))
    .slice(0, MAX_TOP_ARTICLES);
  const saved = (library.savedTitles || []).filter((title) => !!title);
  const edits = typeof library.userEditsCount === 'number' ? library.userEditsCount : 0;
  const cluster = computeLargestYirCluster(
    library.pagesWithCoordinates || [],
    resolveClusterCountryName
  );
  return {
    year,
    totalReadingTimeMinutes: Math.floor(totalSec / 60),
    localReadingArticlesCount: pageSeconds.size,
    localSavedArticlesCount: saved.length,
    localSavedArticles: saved.slice(0, MIN_SAVED_ARTICLES),
    localTopVisitedArticles: topVisited,
    localTopTopics: (topics || []).slice(0, MAX_TOP_TOPICS),
    favoriteHour: modeIndex(hourCounts),
    favoriteDay: Math.max(1, modeIndex(dayCounts)),
    favoriteMonth: Math.max(1, modeIndex(monthCounts)),
    largestClusterLocation: cluster.location,
    largestClusterTopLeft: cluster.topLeft,
    largestClusterBottomRight: cluster.bottomRight,
    largestClusterCountryName: cluster.countryName,
    largestClusterArticles: cluster.articles,
    mapPages: cluster.pagesOrdered.slice(0, MAX_ARTICLES_ON_MAP),
    isCustomIconUnlocked: edits > 0 || library.donated === true,
    slideViewedCount: 0
  };
}

function weekdayLabel(day: number): string {
  const names = ['', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  return names[day] || 'Monday';
}

function monthLabel(month: number): string {
  const names = ['', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'];
  return names[month] || 'January';
}

function hourLabel(hour: number): string {
  const h = ((hour % 24) + 24) % 24;
  const suffix = h >= 12 ? 'PM' : 'AM';
  const twelve = h % 12 === 0 ? 12 : h % 12;
  return String(twelve) + ' ' + suffix;
}

function makeSlide(
  kind: YirSlideKind,
  slideName: string,
  headline: string,
  body: string,
  donate: boolean,
  items: string[],
  showDonateInToolbar: boolean = donate
): YirSlide {
  return {
    kind,
    slideName,
    headline,
    body,
    allowDonate: donate,
    showDonateInToolbar,
    items
  };
}

/** Geo slide when cluster country + articles qualify — Android geoWithArticlesScreen. */
export function buildYirGeoSlide(
  model: YearInReviewModel,
  options: YirOpenOptions = {}
): YirSlide | null {
  if (options.isLoggedIn === false || !model.largestClusterCountryName ||
    model.largestClusterArticles.length < MIN_ARTICLES_PER_MAP_CLUSTER) {
    return null;
  }
  const english = options.isEnglishWiki !== false;
  const donate = options.isFundraisingAllowed !== false;
  const prefix = 'li_' + (english ? 'en' : 'non');
  const a0 = model.largestClusterArticles[0];
  const a1 = model.largestClusterArticles[1];
  const slide = makeSlide(
    'geo',
    prefix + '_readgeo',
    'Your reading cluster · ' + model.largestClusterCountryName,
    'Articles near ' + model.largestClusterCountryName + ' include ' + a0 + ' and ' + a1 + '.',
    donate,
    []
  );
  slide.map = { topLeft: model.largestClusterTopLeft, bottomRight: model.largestClusterBottomRight,
    pages: model.mapPages || [] };
  return slide;
}

function contributorReward(model: YearInReviewModel, prefix: string, donate: boolean): YirSlide | null {
  if (!model.isCustomIconUnlocked && !donate) return null;
  const slide = makeSlide('custom_icon', prefix + (donate ? '_nondonoricon' : '_donoricon'),
    model.isCustomIconUnlocked ? 'Custom app icon unlocked' : 'Unlock your contributor reward for next year!',
    model.isCustomIconUnlocked ? 'Thanks for contributing in ' + model.year + '.' :
      'Unlock a special reward in your ' + (model.year + 1) + ' Year in Review by editing Wikipedia or donating to the Wikimedia Foundation.',
    donate, [], model.isCustomIconUnlocked && donate);
  slide.showDonateButton = donate && !model.isCustomIconUnlocked;
  return slide;
}

function collectiveSlides(model: YearInReviewModel, english: boolean, donate: boolean, stats: YirCollectiveStats): YirSlide[] {
  const year = model.year;
  const prefix = english ? 'lo_en' : 'lo_non';
  const count = (value: number): string => value.toLocaleString();
  const highlights = english ? [
    'Most read articles on English Wikipedia: ' + stats.topReadEN.join(', '),
    'Hours spent reading: ' + count(stats.hoursReadEN), 'English Wikipedia edits: ' + count(stats.editsEN),
  ] : [
    'App article views: ' + count(stats.viewsApps), 'App edits: ' + count(stats.editsApps),
    'Changes per minute: ' + count(stats.editsPerMinute),
  ];
  const slides = english ? [
    makeSlide('reading_time', prefix + '_collhours', 'We spent ' + count(stats.hoursReadEN) + ' hours reading',
      'People read English Wikipedia for the equivalent of ' + count(stats.yearsReadEN) + ' years in ' + year + '.', donate, []),
    makeSlide('top_articles', prefix + '_popular', "English Wikipedia's most read articles",
      'The most visited English Wikipedia articles in ' + year + '.', donate, stats.topReadEN),
  ] : [
    makeSlide('reading_time', prefix + '_langs', 'Wikipedia in ' + count(stats.languages) + ' languages',
      count(stats.articles) + ' articles across Wikipedia in ' + year + '.', donate, []),
    makeSlide('top_articles', prefix + '_collappread', count(stats.viewsApps) + ' articles viewed',
      'Article views in the Wikipedia app in ' + year + '.', donate, []),
  ];
  slides.push(makeSlide('saved', prefix + '_collrlists', count(stats.savedArticlesApps) + ' saved articles',
    'App readers saved these articles to reading lists.', donate, []));
  slides.push(makeSlide('highlights', prefix + (english ? '_changes' : '_colledits'),
    count(english ? stats.edits : stats.editsApps) + ' edits',
    english ? 'Volunteers made ' + count(stats.editsEN) + ' of those changes on English Wikipedia.' :
      'Changes volunteers made from the app.', donate, []));
  slides.push(makeSlide('highlights', prefix + (english ? '_bytes' : '_colleditspm'), english ? count(stats.bytesAddedEN) + ' bytes added' :
    count(stats.editsPerMinute) + ' edits per minute', 'Volunteers built Wikipedia together in ' + year + '.', donate, []));
  const reward = contributorReward(model, prefix, donate);
  if (reward) slides.push(reward);
  slides.push(makeSlide('highlights', prefix + '_summary', year + ' Wikipedia highlights',
    'Thank you for spending your year with Wikipedia.', donate, highlights, false));
  return slides;
}

/** Scoped ScreenDeck slides — Android YearInReviewSlides.finalSlides subset + geo. */
export function buildYirSlides(
  model: YearInReviewModel,
  options: YirOpenOptions = {}
): YirSlide[] {
  const loggedIn = options.isLoggedIn !== false;
  const english = options.isEnglishWiki !== false;
  let donate = options.isFundraisingAllowed;
  if (typeof donate !== 'boolean') {
    donate = isYirFundraisingAllowed(options.geoCountry || '', DEFAULT_YIR_REMOTE);
  }
  const prefix = (loggedIn ? 'li' : 'lo') + '_' + (english ? 'en' : 'non');
  const slides: YirSlide[] = [];

  slides.push(makeSlide(
    'welcome',
    prefix + '_welcome',
    'Your ' + String(model.year) + ' Wikipedia year',
    'A look at how you read Wikipedia this year.',
    donate,
    []
  ));

  if (!loggedIn) {
    if (options.collective) return collectiveSlides(model, english, donate, options.collective);
    slides.push(makeSlide('saved', prefix + '_saved', 'Save articles for later',
      'Add articles to reading lists to access them offline.', donate, []));
    slides.push(makeSlide('highlights', prefix + '_summary', String(model.year) + ' highlights',
      'Thank you for spending your year with Wikipedia.', donate, [], false));
    return slides;
  }

  if (model.localReadingArticlesCount >= MIN_READING_ARTICLES &&
    model.totalReadingTimeMinutes >= MIN_READING_MINUTES) {
    slides.push(makeSlide(
      'reading_time',
      prefix + '_readcount',
      String(model.totalReadingTimeMinutes) + ' minutes across ' +
        String(model.localReadingArticlesCount) + ' articles',
      'Time spent reading in ' + String(model.year) + '.',
      donate,
      []
    ));
  } else {
    slides.push(makeSlide(
      'reading_time',
      prefix + '_collhours',
      'Keep exploring Wikipedia',
      'Read a few more articles to unlock your personal reading-time slide.',
      donate,
      []
    ));
  }

  if (model.localTopVisitedArticles.length > 0) {
    slides.push(makeSlide(
      'top_articles',
      prefix + '_toparticles',
      'Your most-visited articles',
      'Based on local history in ' + String(model.year) + '.',
      donate,
      model.localTopVisitedArticles.map(
        (row) => row.title.replace(/_/g, ' ') + ' · ' + String(row.visitCount)
      )
    ));
  }

  slides.push(makeSlide(
    'reading_patterns',
    prefix + '_patterns',
    'Your reading patterns',
    'Favorite time ' + hourLabel(model.favoriteHour) +
      ' · ' + weekdayLabel(model.favoriteDay) +
      ' · ' + monthLabel(model.favoriteMonth),
    donate,
    [
      'Hour: ' + hourLabel(model.favoriteHour),
      'Day: ' + weekdayLabel(model.favoriteDay),
      'Month: ' + monthLabel(model.favoriteMonth)
    ]
  ));

  if (model.localTopTopics.length > 0) {
    slides.push(makeSlide(
      'top_topics',
      prefix + '_topics',
      'Topics you spent time with',
      'Joined from PCS pcs:topics PageTopic rows and history visits.',
      donate,
      model.localTopTopics.map(
        (row) => row.topic + ' · ' + String(row.articleCount) + ' articles · ' +
          String(row.timeSpentSec) + 's'
      )
    ));
  }

  const geo = buildYirGeoSlide(model, {
    isLoggedIn: loggedIn,
    isEnglishWiki: english,
    isFundraisingAllowed: donate
  });
  if (geo) slides.push(geo);

  slides.push(makeSlide(
    'saved',
    prefix + '_saved',
    model.localSavedArticlesCount > 0
      ? String(model.localSavedArticlesCount) + ' saved articles'
      : 'Save articles for later',
    model.localSavedArticlesCount > 0
      ? 'From your local reading lists.'
      : 'Saved pages will appear here next year.',
    donate,
    model.localSavedArticles.map((title) => title.replace(/_/g, ' '))
  ));

  // Highlights: donate toolbar hidden (Android HighlightsScreen defaults).
  slides.push(makeSlide(
    'highlights',
    prefix + '_summary',
    String(model.year) + ' highlights',
    'A quick summary of your year in review.',
    donate,
    [
      'Articles: ' + String(model.localReadingArticlesCount),
      'Minutes: ' + String(model.totalReadingTimeMinutes),
      'Saved: ' + String(model.localSavedArticlesCount),
      'Topics: ' + String(model.localTopTopics.length),
      'Geo: ' + (model.largestClusterCountryName || 'none')
    ],
    false
  ));

  const reward = contributorReward(model, prefix, donate);
  if (reward) slides.push(reward);

  return slides;
}

export function createYirDeck(
  model: YearInReviewModel,
  slides: YirSlide[],
  phase: YirDeckPhase = 'success',
  errorMessage: string = ''
): YirDeckState {
  return {
    year: model.year,
    slides: slides.slice(),
    index: 0,
    model,
    phase,
    errorMessage
  };
}

export function yirCurrentSlide(deck: YirDeckState): YirSlide | null {
  if (deck.phase !== 'success' || !deck.slides.length) return null;
  const index = Math.max(0, Math.min(deck.index, deck.slides.length - 1));
  return deck.slides[index];
}

export function yirDonateToolbarVisible(slide: YirSlide | null): boolean {
  return !!(slide && slide.allowDonate && slide.showDonateInToolbar);
}

export function yirNext(deck: YirDeckState): YirDeckState {
  if (deck.phase !== 'success' || deck.index >= deck.slides.length - 1) return deck;
  return {
    year: deck.year,
    slides: deck.slides,
    index: deck.index + 1,
    model: Object.assign({}, deck.model, { slideViewedCount: deck.model.slideViewedCount + 1 }),
    phase: deck.phase,
    errorMessage: deck.errorMessage
  };
}

export function yirPrev(deck: YirDeckState): YirDeckState {
  if (deck.phase !== 'success' || deck.index <= 0) return deck;
  return {
    year: deck.year,
    slides: deck.slides,
    index: deck.index - 1,
    model: deck.model,
    phase: deck.phase,
    errorMessage: deck.errorMessage
  };
}

export function yirIndicator(deck: YirDeckState): string {
  if (deck.phase !== 'success' || !deck.slides.length) return '0/0';
  return String(deck.index + 1) + '/' + String(deck.slides.length);
}

export class MemoryYirPersistence {
  constructor(private value: string = '') {}
  async load(): Promise<YearInReviewModel | null> {
    if (!this.value) return null;
    try { return JSON.parse(this.value) as YearInReviewModel; } catch (_) { return null; }
  }
  async save(model: YearInReviewModel): Promise<void> {
    this.value = JSON.stringify(model);
  }
}

export class StorageYirPersistence {
  constructor(private storage: StateStorage) {}
  async load(): Promise<YearInReviewModel | null> {
    try {
      const raw = await this.storage.read();
      if (!raw) return null;
      return JSON.parse(raw) as YearInReviewModel;
    } catch (_) {
      return null;
    }
  }
  async save(model: YearInReviewModel): Promise<void> {
    await this.storage.write(JSON.stringify(model));
  }
}

export class YearInReviewController {
  private deck: YirDeckState | null = null;
  private persistence: { load(): Promise<YearInReviewModel | null>; save(model: YearInReviewModel): Promise<void> };

  constructor(
    persistence: { load(): Promise<YearInReviewModel | null>; save(model: YearInReviewModel): Promise<void> }
  ) {
    this.persistence = persistence;
  }

  viewState(): YirDeckState | null {
    return this.deck;
  }

  phase(): YirDeckPhase {
    return this.deck ? this.deck.phase : 'idle';
  }

  async open(
    library: YirLibrarySnapshot,
    topics: TopicReadStats[],
    options: YirOpenOptions = {}
  ): Promise<YirDeckState> {
    const year = options.year || YIR_YEAR;
    this.deck = {
      year,
      slides: [],
      index: 0,
      model: buildYearInReviewModel({ history: [], savedTitles: [] }, [], year),
      phase: 'loading',
      errorMessage: ''
    };
    try {
      const model = buildYearInReviewModel(library, topics, year);
      if (model.largestClusterArticles.length && options.resolveClusterCountryName) {
        const location = model.largestClusterLocation;
        try {
          const country = await options.resolveClusterCountryName(location.lat, location.lon);
          if (country.trim()) model.largestClusterCountryName = country.trim();
        } catch (_) { /* Unavailable geocoding leaves the rest of the review usable. */ }
      }
      await this.persistence.save(model);
      if (typeof options.isFundraisingAllowed !== 'boolean') {
        options = Object.assign({}, options, {
          isFundraisingAllowed: isYirFundraisingAllowed(options.geoCountry || '', DEFAULT_YIR_REMOTE)
        });
      }
      const slides = buildYirSlides(model, options);
      this.deck = createYirDeck(model, slides, 'success');
      return this.deck;
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      this.deck = {
        year,
        slides: [],
        index: 0,
        model: buildYearInReviewModel({ history: [], savedTitles: [] }, [], year),
        phase: 'error',
        errorMessage: message || 'Year in Review failed to load'
      };
      return this.deck;
    }
  }

  next(): YirDeckState | null {
    if (!this.deck) return null;
    this.deck = yirNext(this.deck);
    return this.deck;
  }

  prev(): YirDeckState | null {
    if (!this.deck) return null;
    this.deck = yirPrev(this.deck);
    return this.deck;
  }
}
