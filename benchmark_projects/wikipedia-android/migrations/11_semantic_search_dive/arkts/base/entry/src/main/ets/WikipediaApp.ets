import { WikiSite } from './dataclient/WikiSite';
import {
  ActivityHost, DialogHost, MainScheduler, PlatformUi, PrefsIo, RemoteConfigStore, TestKitchenClient, WikiService
} from './sdk/Sdk';

export class LanguageState {
  readonly appLanguageCode: string;
  readonly appLanguageCodes: string[];

  constructor(appLanguageCode: string, appLanguageCodes: string[]) {
    this.appLanguageCode = appLanguageCode;
    this.appLanguageCodes = appLanguageCodes;
  }
}

export class WikipediaAppLeaves {
  readonly mainScheduler: MainScheduler;
  readonly service: WikiService;
  readonly prefsIo: PrefsIo;
  readonly remoteConfigStore: RemoteConfigStore;
  readonly testKitchenClient: TestKitchenClient;
  readonly activities: ActivityHost;
  readonly dialogs: DialogHost;
  readonly ui: PlatformUi;

  constructor(
    mainScheduler: MainScheduler,
    service: WikiService,
    prefsIo: PrefsIo,
    remoteConfigStore: RemoteConfigStore,
    testKitchenClient: TestKitchenClient,
    activities: ActivityHost,
    dialogs: DialogHost,
    ui: PlatformUi
  ) {
    this.mainScheduler = mainScheduler;
    this.service = service;
    this.prefsIo = prefsIo;
    this.remoteConfigStore = remoteConfigStore;
    this.testKitchenClient = testKitchenClient;
    this.activities = activities;
    this.dialogs = dialogs;
    this.ui = ui;
  }
}

export class WikipediaApp {
  private static current: WikipediaApp | null = null;
  readonly appInstallID: string;
  readonly languageState: LanguageState;
  readonly mainScheduler: MainScheduler;
  readonly service: WikiService;
  readonly prefsIo: PrefsIo;
  readonly remoteConfigStore: RemoteConfigStore;
  readonly testKitchenClient: TestKitchenClient;
  readonly activities: ActivityHost;
  readonly dialogs: DialogHost;
  readonly ui: PlatformUi;

  constructor(appInstallID: string, languageCode: string, languageCodes: string[], leaves: WikipediaAppLeaves) {
    this.appInstallID = appInstallID;
    this.languageState = new LanguageState(languageCode, languageCodes);
    this.mainScheduler = leaves.mainScheduler;
    this.service = leaves.service;
    this.prefsIo = leaves.prefsIo;
    this.remoteConfigStore = leaves.remoteConfigStore;
    this.testKitchenClient = leaves.testKitchenClient;
    this.activities = leaves.activities;
    this.dialogs = leaves.dialogs;
    this.ui = leaves.ui;
  }

  wikiSite(): WikiSite {
    return WikiSite.forLanguageCode(this.languageState.appLanguageCode);
  }

  static setInstance(app: WikipediaApp): void {
    WikipediaApp.current = app;
  }

  static instance(): WikipediaApp {
    if (WikipediaApp.current === null) {
      throw new Error('WikipediaApp not initialized');
    }
    return WikipediaApp.current;
  }
}
