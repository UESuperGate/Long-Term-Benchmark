/*
 * Platform and network leaves of the Wikipedia For You Places & Games slice. The benchmark backs them with fixtures;
 * production code reaches the network, SharedPreferences, permissions, database stores, analytics, snackbars, dialogs
 * and abilities only through these interfaces. Do not change this file.
 */

export interface Cancellable {
  cancel(): void;
}

export type Task = () => void;

export interface MainScheduler {
  post(block: Task): void;
  postDelayed(delayMs: number, block: Task): Cancellable;
}

export function apiException(message: string): Error {
  const error = new Error(message);
  error.name = 'ApiException';
  return error;
}

export class LocalDateParts {
  year: number;
  month: number;
  day: number;

  constructor(year: number, month: number, day: number) {
    this.year = year;
    this.month = month;
    this.day = day;
  }
}

export class GeoCoordinate {
  lat: number;
  lon: number;

  constructor(lat: number, lon: number) {
    this.lat = lat;
    this.lon = lon;
  }
}

export class GeoPageModel {
  title: string;
  displayTitle: string | null;
  description: string | null;
  extract: string | null;
  thumbUrl: string | null;
  coordinates: GeoCoordinate[] | null;

  constructor(
    title: string,
    displayTitle: string | null,
    description: string | null,
    extract: string | null,
    thumbUrl: string | null,
    coordinates: GeoCoordinate[] | null
  ) {
    this.title = title;
    this.displayTitle = displayTitle;
    this.description = description;
    this.extract = extract;
    this.thumbUrl = thumbUrl;
    this.coordinates = coordinates;
  }
}

export class FeedPageModel {
  title: string;
  displayTitle: string | null;
  description: string | null;
  extract: string | null;
  thumbUrl: string | null;
  sectionTitle: string | null;

  constructor(
    title: string,
    displayTitle: string | null,
    description: string | null,
    extract: string | null,
    thumbUrl: string | null,
    sectionTitle: string | null = null
  ) {
    this.title = title;
    this.displayTitle = displayTitle;
    this.description = description;
    this.extract = extract;
    this.thumbUrl = thumbUrl;
    this.sectionTitle = sectionTitle;
  }
}

export class OnThisDayPageModel {
  apiTitle: string;
  displayTitle: string | null;
  description: string | null;
  thumbnailUrl: string | null;

  constructor(
    apiTitle: string,
    displayTitle: string | null,
    description: string | null,
    thumbnailUrl: string | null
  ) {
    this.apiTitle = apiTitle;
    this.displayTitle = displayTitle;
    this.description = description;
    this.thumbnailUrl = thumbnailUrl;
  }
}

export class OnThisDayEventModel {
  text: string;
  year: number;
  pages: OnThisDayPageModel[];

  constructor(text: string, year: number, pages: OnThisDayPageModel[] = []) {
    this.text = text;
    this.year = year;
    this.pages = pages;
  }
}

export class OnThisDayResponse {
  events: OnThisDayEventModel[];

  constructor(events: OnThisDayEventModel[]) {
    this.events = events;
  }
}

export type Callback<T> = (value: T | null, error: Error | null) => void;

export interface WikiService {
  getArticlesByTopic(languageCode: string, topicId: string, limit: number, callback: Callback<FeedPageModel[]>): void;
  searchMoreLike(languageCode: string, term: string, limit: number, callback: Callback<FeedPageModel[]>): void;
  getInfoWithExtractsByPageTitles(languageCode: string, titles: string, callback: Callback<FeedPageModel[]>): void;
  getGeoSearchWithExtracts(
    languageCode: string,
    coordinates: string,
    radiusMeters: number,
    limit: number,
    callback: Callback<GeoPageModel[]>
  ): void;
  getOnThisDay(languageCode: string, month: number, day: number, callback: Callback<OnThisDayResponse>): void;
}

export interface PrefsIo {
  getInt(key: string, defaultValue: number): number;
  setInt(key: string, value: number): void;
  getBoolean(key: string, defaultValue: boolean): boolean;
  setBoolean(key: string, value: boolean): void;
  getString(key: string, defaultValue: string | null): string | null;
  setString(key: string, value: string | null): void;
  getStringSet(key: string, defaultValue: string[]): string[];
  setStringSet(key: string, value: string[]): void;
  observeKeys(keys: string[], listener: Task): Cancellable;
}

export interface PermissionHost {
  hasLocationPermission(): boolean;
  observeLocationPermission(listener: Task): Cancellable;
}

export class DailyGameHistoryRecord {
  id: number;
  gameName: number;
  language: string;
  year: number;
  month: number;
  day: number;
  score: number;
  playType: number;
  gameData: string | null;
  status: number;
  currentQuestionIndex: number;

  constructor(
    id: number,
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number,
    score: number,
    playType: number,
    gameData: string | null,
    status: number,
    currentQuestionIndex: number
  ) {
    this.id = id;
    this.gameName = gameName;
    this.language = language;
    this.year = year;
    this.month = month;
    this.day = day;
    this.score = score;
    this.playType = playType;
    this.gameData = gameData;
    this.status = status;
    this.currentQuestionIndex = currentQuestionIndex;
  }
}

export type GameHistoryListener = (record: DailyGameHistoryRecord | null) => void;

export interface DailyGameHistoryStore {
  findGameHistoryByDate(
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number
  ): DailyGameHistoryRecord | null;

  observeGameHistoryByDate(
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number,
    listener: GameHistoryListener
  ): Cancellable;

  getGameHistory(gameName: number, language: string): DailyGameHistoryRecord[];
  getTotalGamesPlayed(gameName: number, language: string): number;
  getAverageScore(gameName: number, language: string): number | null;
  upsert(record: DailyGameHistoryRecord): number;
}

export interface DateProvider {
  today(): LocalDateParts;
}

export interface Instrument {
  submitInteraction(
    action: string,
    actionSource?: string | null,
    actionSubtype?: string | null,
    elementId?: string | null,
    pageData?: Record<string, Object | null> | null,
    actionContext?: Record<string, Object | null> | null
  ): void;
}

export interface TestKitchenClient {
  getInstrument(name: string): Instrument;
}

export interface ShownDialog {}

export interface DialogHost {
  shown(): ShownDialog | null;
  show(dialog: ShownDialog): void;
  dismiss(dialog: ShownDialog): void;
}

export type Extras = Record<string, Object | null>;

export interface HostedActivity {
  activityName(): string;
  isResumed(): boolean;
  isFinishing(): boolean;
  onBackPressed(): void;
  onResume(): void;
  onPause(): void;
  onDestroy(): void;
}

export interface ActivityHost {
  top(): HostedActivity | null;
  lastLaunchedExtras(): Extras | null;
  launch(activity: HostedActivity): void;
  startActivity(activityName: string, extras?: Extras): void;
  startHostedActivity(activity: HostedActivity, extras?: Extras): void;
  finish(activity: HostedActivity): void;
  popToRoot(): void;
}

export interface PlatformUi {
  showMessage(message: string, actionLabel?: string | null, onAction?: Task | null): void;
  tapSnackbarAction(): void;
}
