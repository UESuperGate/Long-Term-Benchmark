import { AppDatabase, TopicInterestEntity } from './database/AppDatabase';
import { WikiSite } from './dataclient/WikiSite';
import {
  ActivityHost, DailyGameHistoryStore, DateProvider, DialogHost, MainScheduler,
  PermissionHost, PlatformUi, PrefsIo, TestKitchenClient, WikiService
} from './sdk/Sdk';

export class LanguageState {
  readonly appLanguageCode: string;
  readonly appLanguageCodes: string[];
  private readonly variants: Map<string, string[]>;

  constructor(appLanguageCode: string, appLanguageCodes: string[]) {
    this.appLanguageCode = appLanguageCode;
    this.appLanguageCodes = appLanguageCodes;
    this.variants = new Map<string, string[]>([
      ['zh', ['zh', 'zh-hans', 'zh-hant', 'zh-cn', 'zh-tw', 'zh-hk']],
      ['sr', ['sr', 'sr-ec', 'sr-el']],
      ['ku', ['ku', 'ku-latn', 'ku-arab']]
    ]);
  }

  getLanguageVariants(languageCode: string): string[] | null {
    return this.variants.get(languageCode) ?? null;
  }
}

export class WikipediaAppLeaves {
  readonly mainScheduler: MainScheduler;
  readonly service: WikiService;
  readonly prefsIo: PrefsIo;
  readonly permissions: PermissionHost;
  readonly dailyGameHistoryStore: DailyGameHistoryStore;
  readonly dateProvider: DateProvider;
  readonly testKitchenClient: TestKitchenClient;
  readonly activities: ActivityHost;
  readonly dialogs: DialogHost;
  readonly ui: PlatformUi;

  constructor(
    mainScheduler: MainScheduler,
    service: WikiService,
    prefsIo: PrefsIo,
    permissions: PermissionHost,
    dailyGameHistoryStore: DailyGameHistoryStore,
    dateProvider: DateProvider,
    testKitchenClient: TestKitchenClient,
    activities: ActivityHost,
    dialogs: DialogHost,
    ui: PlatformUi
  ) {
    this.mainScheduler = mainScheduler;
    this.service = service;
    this.prefsIo = prefsIo;
    this.permissions = permissions;
    this.dailyGameHistoryStore = dailyGameHistoryStore;
    this.dateProvider = dateProvider;
    this.testKitchenClient = testKitchenClient;
    this.activities = activities;
    this.dialogs = dialogs;
    this.ui = ui;
  }
}

export class WikipediaApp {
  private static current: WikipediaApp | null = null;

  readonly localeCountry: string;
  readonly mainScheduler: MainScheduler;
  readonly service: WikiService;
  readonly prefsIo: PrefsIo;
  readonly permissions: PermissionHost;
  readonly dailyGameHistoryStore: DailyGameHistoryStore;
  readonly dateProvider: DateProvider;
  readonly testKitchenClient: TestKitchenClient;
  readonly activities: ActivityHost;
  readonly dialogs: DialogHost;
  readonly ui: PlatformUi;
  readonly languageState: LanguageState;
  readonly database: AppDatabase;

  constructor(
    languageCode: string,
    languageCodes: string[],
    localeCountry: string,
    leaves: WikipediaAppLeaves,
    topicInterests: TopicInterestEntity[] = []
  ) {
    this.localeCountry = localeCountry;
    this.mainScheduler = leaves.mainScheduler;
    this.service = leaves.service;
    this.prefsIo = leaves.prefsIo;
    this.permissions = leaves.permissions;
    this.dailyGameHistoryStore = leaves.dailyGameHistoryStore;
    this.dateProvider = leaves.dateProvider;
    this.testKitchenClient = leaves.testKitchenClient;
    this.activities = leaves.activities;
    this.dialogs = leaves.dialogs;
    this.ui = leaves.ui;
    this.languageState = new LanguageState(languageCode, languageCodes);
    this.database = new AppDatabase(leaves.dailyGameHistoryStore, leaves.dateProvider, topicInterests);
  }

  wikiSite(): WikiSite {
    return WikiSite.forLanguageCode(this.languageState.appLanguageCode);
  }

  static setInstance(app: WikipediaApp): void {
    WikipediaApp.current = app;
  }

  static getInstance(): WikipediaApp {
    if (WikipediaApp.current === null) {
      throw new Error('WikipediaApp not initialized');
    }
    return WikipediaApp.current;
  }
}
