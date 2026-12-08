/*
 * Port of WikipediaApp (r/50600): the application singleton that production code reaches the platform through.
 */
import { WikiSite } from './dataclient/WikiSite';
import {
  AccountSession, ActivityHost, DialogHost, EventPlatformClient, MainScheduler, PlatformUi, PrefsIo, RemoteConfigStore,
  TestKitchenClient, WikiService
} from './sdk/Sdk';

export class WikipediaAppLeaves {
  mainScheduler: MainScheduler;
  service: WikiService;
  prefsIo: PrefsIo;
  remoteConfigStore: RemoteConfigStore;
  testKitchenClient: TestKitchenClient;
  eventPlatformClient: EventPlatformClient;
  account: AccountSession;
  activities: ActivityHost;
  dialogs: DialogHost;
  ui: PlatformUi;

  constructor(mainScheduler: MainScheduler, service: WikiService, prefsIo: PrefsIo, remoteConfigStore: RemoteConfigStore,
    testKitchenClient: TestKitchenClient, eventPlatformClient: EventPlatformClient, account: AccountSession,
    activities: ActivityHost, dialogs: DialogHost, ui: PlatformUi) {
    this.mainScheduler = mainScheduler;
    this.service = service;
    this.prefsIo = prefsIo;
    this.remoteConfigStore = remoteConfigStore;
    this.testKitchenClient = testKitchenClient;
    this.eventPlatformClient = eventPlatformClient;
    this.account = account;
    this.activities = activities;
    this.dialogs = dialogs;
    this.ui = ui;
  }
}

export class WikipediaApp {
  private static current: WikipediaApp | null = null;
  appInstallID: string;
  languageCode: string;
  mainScheduler: MainScheduler;
  service: WikiService;
  prefsIo: PrefsIo;
  remoteConfigStore: RemoteConfigStore;
  testKitchenClient: TestKitchenClient;
  eventPlatformClient: EventPlatformClient;
  account: AccountSession;
  activities: ActivityHost;
  dialogs: DialogHost;
  ui: PlatformUi;

  constructor(appInstallID: string, languageCode: string, leaves: WikipediaAppLeaves) {
    this.appInstallID = appInstallID;
    this.languageCode = languageCode;
    this.mainScheduler = leaves.mainScheduler;
    this.service = leaves.service;
    this.prefsIo = leaves.prefsIo;
    this.remoteConfigStore = leaves.remoteConfigStore;
    this.testKitchenClient = leaves.testKitchenClient;
    this.eventPlatformClient = leaves.eventPlatformClient;
    this.account = leaves.account;
    this.activities = leaves.activities;
    this.dialogs = leaves.dialogs;
    this.ui = leaves.ui;
  }

  wikiSite(): WikiSite {
    return WikiSite.forLanguageCode(this.languageCode);
  }

  /** `R.string.device_type`. */
  deviceType(): string {
    return 'phone';
  }

  static instance(): WikipediaApp {
    if (WikipediaApp.current === null) {
      throw new Error('WikipediaApp is not initialised');
    }
    return WikipediaApp.current;
  }

  static setInstance(app: WikipediaApp): void {
    WikipediaApp.current = app;
  }
}
