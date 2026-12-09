import { common } from '@kit.AbilityKit';
import { TopicInterestEntity } from '../database/AppDatabase';
import { HomeActivity } from '../feed/HomeActivity';
import { ForYouModule, HomeTab } from '../feed/HomeViewModel';
import { DailyGameHistory } from '../games/db/DailyGameHistory';
import { PlayTypes, WikiGames } from '../games/WikiGames';
import { Prefs, SavedLocationAndZoom } from '../settings/Prefs';
import { SettingsRepository } from '../settings/SettingsRepository';
import { FeedConfigurationItem, FeedConfigurationType } from '../settings/homefeed/FeedConfigurationScreen';
import { ForYouModuleType, ForYouModuleTypeEntry } from '../settings/homefeed/ForYouModulesScreen';
import { HomeFeedSettingsActivity } from '../settings/homefeed/HomeFeedSettingsActivity';
import { WikipediaApp, WikipediaAppLeaves } from '../WikipediaApp';
import {
  EffectLog, FixtureActivities, FixtureClock, FixtureDailyGameHistoryStore, FixtureDateProvider,
  FixtureDialogs, FixturePermissions, FixturePrefs, FixtureServer, FixtureTestKitchen, FixtureUi, Row
} from './sdk/Fixtures';

function optObj(value: Object | undefined | null): Record<string, Object> | null {
  return value !== undefined && value !== null && typeof value === 'object' && !Array.isArray(value)
    ? value as Record<string, Object> : null;
}

function str(json: Record<string, Object>, key: string, fallback: string): string {
  const v = json[key];
  return typeof v === 'string' ? v : fallback;
}

function optStr(json: Record<string, Object>, key: string): string | null {
  const v = json[key];
  return typeof v === 'string' ? v : null;
}

function num(json: Record<string, Object>, key: string, fallback: number): number {
  const v = json[key];
  return typeof v === 'number' ? v : fallback;
}

function flag(json: Record<string, Object>, key: string, fallback: boolean): boolean {
  const v = json[key];
  return typeof v === 'boolean' ? v : fallback;
}

export class PlacesGamesFeedOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private clock: FixtureClock = new FixtureClock();
  private prefs: FixturePrefs | null = null;
  private server: FixtureServer | null = null;
  private permissions: FixturePermissions | null = null;
  private gameHistoryStore: FixtureDailyGameHistoryStore | null = null;
  private dateProvider: FixtureDateProvider | null = null;
  private dialogs: FixtureDialogs = new FixtureDialogs();
  private activities: FixtureActivities = new FixtureActivities(this.log);
  private ui: FixtureUi = new FixtureUi(this.log);
  private homeActivity: HomeActivity | null = null;
  private settingsActivity: HomeFeedSettingsActivity | null = null;
  private mounted: boolean = false;
  private consumedSnackbarCount: number = 0;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('PlacesGamesFeedOwner.mount');
    this.log.clear();
    this.prefs = new FixturePrefs(given);
    this.server = new FixtureServer(given, this.log, this.clock);
    this.permissions = new FixturePermissions(given);
    this.gameHistoryStore = new FixtureDailyGameHistoryStore(given);
    this.dateProvider = new FixtureDateProvider(given);
    this.dialogs = new FixtureDialogs();
    this.activities = new FixtureActivities(this.log);
    this.ui = new FixtureUi(this.log);
    this.homeActivity = null;
    this.settingsActivity = null;

    const lang = str(given, 'language', 'en');
    const langs: string[] = [];
    const rawLangs = given['languages'];
    if (Array.isArray(rawLangs)) {
      const items = rawLangs as Object[];
      for (let i = 0; i < items.length; i++) {
        if (typeof items[i] === 'string') {
          langs.push(items[i] as string);
        }
      }
    } else {
      langs.push(lang);
    }
    const country = str(given, 'localeCountry', 'FR');

    const dbObj = optObj(given['db']) ?? {};
    const topics: TopicInterestEntity[] = [];
    const rawTopics = dbObj['topicInterests'];
    if (Array.isArray(rawTopics)) {
      const items = rawTopics as Object[];
      for (let i = 0; i < items.length; i++) {
        const t = optObj(items[i]);
        if (t !== null) {
          const tid = str(t, 'topicId', '');
          topics.push(new TopicInterestEntity(tid, str(t, 'title', tid)));
        }
      }
    }

    const prefsObj = optObj(given['prefs']) ?? {};
    const locObj = optObj(prefsObj['placesLastLocation']);
    if (locObj !== null) {
      const encoded: Record<string, Object> = {
        'latitude': num(locObj, 'latitude', 0),
        'longitude': num(locObj, 'longitude', 0),
        'zoom': num(locObj, 'zoom', 13.0)
      };
      this.prefs.setString('placesLastLocation', JSON.stringify(encoded));
    }
    if (Array.isArray(prefsObj['hiddenModules'])) {
      const hm = prefsObj['hiddenModules'] as Object[];
      const setList: string[] = [];
      for (let i = 0; i < hm.length; i++) {
        if (typeof hm[i] === 'string') {
          setList.push(hm[i] as string);
        }
      }
      this.prefs.setStringSet('hiddenModules', setList);
    }
    if (typeof prefsObj['otdGameQuestionsPerDay'] === 'number') {
      this.prefs.setInt('otdGameQuestionsPerDay', prefsObj['otdGameQuestionsPerDay'] as number);
    }

    WikipediaApp.setInstance(new WikipediaApp(
      lang,
      langs,
      country,
      new WikipediaAppLeaves(
        this.clock,
        this.server,
        this.prefs,
        this.permissions,
        this.gameHistoryStore,
        this.dateProvider,
        new FixtureTestKitchen(this.log),
        this.activities,
        this.dialogs,
        this.ui
      ),
      topics
    ));

    if (flag(given, 'openFeed', true)) {
      this.openHomeActivity();
      this.clock.runUntilIdle();
    }
    this.log.clear();
    this.consumedSnackbarCount = 0;
    this.mounted = true;
  }

  private openHomeActivity(): void {
    const activity = new HomeActivity();
    this.homeActivity = activity;
    this.activities.launch(activity);
    activity.onCreate();
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = str(event, 'name', '');
    this.trace.push(`PlacesGamesFeedOwner.${name}`);
    switch (name) {
      case 'feedSequence': {
        const steps = event['steps'] as Object[];
        for (let i = 0; i < steps.length; i++) {
          await this.dispatch(steps[i] as Record<string, Object>);
        }
        return;
      }
      case 'openFeed':
        if (this.homeActivity === null) {
          this.openHomeActivity();
        } else {
          this.activities.popToRoot();
        }
        break;
      case 'selectTab':
        if (this.homeActivity !== null) {
          const tab = str(event, 'tab', 'FOR_YOU') === 'COMMUNITY' ? HomeTab.COMMUNITY : HomeTab.FOR_YOU;
          this.homeActivity.homeFragment.viewModel.selectTab(tab);
        }
        break;
      case 'selectFeedLanguage':
        if (this.homeActivity !== null) {
          this.homeActivity.homeFragment.selectLanguage(str(event, 'language', 'en'));
        }
        break;
      case 'refreshForYou':
        if (this.homeActivity !== null) {
          this.homeActivity.homeFragment.viewModel.refreshForYouContent();
        }
        break;
      case 'grantLocationPermission':
        if (this.permissions !== null) {
          this.permissions.setLocationPermission(flag(event, 'granted', false));
        }
        break;
      case 'updateLocation':
        Prefs.setPlacesLastLocationAndZoomLevel(new SavedLocationAndZoom(
          num(event, 'latitude', 0),
          num(event, 'longitude', 0),
          num(event, 'zoom', 13.0)
        ));
        break;
      case 'clearLocation':
        Prefs.setPlacesLastLocationAndZoomLevel(null);
        break;
      case 'tapPlacesPromptCta':
      case 'tapPlacesCard':
      case 'hidePlacesCard':
      case 'tapGameEventCard':
      case 'tapGameActionButton':
      case 'tapGamesHubPrompt':
      case 'hideGameCard':
        break;
      case 'recordGameProgress': {
        const today = this.dateProvider!.today();
        const fallbackLang = this.homeActivity !== null ? this.homeActivity.homeFragment.viewModel.wikiSite.languageCode : 'en';
        const lang = str(event, 'language', fallbackLang);
        WikipediaApp.getInstance().database.dailyGameHistoryDao().upsert(new DailyGameHistory(
          0,
          WikiGames.WHICH_CAME_FIRST.ordinal,
          lang,
          today.year,
          today.month,
          today.day,
          num(event, 'score', 0),
          num(event, 'playType', PlayTypes.PLAYED_ON_SAME_DAY),
          optStr(event, 'gameData'),
          num(event, 'status', DailyGameHistory.GAME_IN_PROGRESS),
          num(event, 'currentQuestionIndex', 0)
        ));
        break;
      }
      case 'hideModule':
        if (this.homeActivity !== null) {
          this.homeActivity.homeFragment.onHideModule(str(event, 'moduleKey', ''));
        }
        break;
      case 'tapSnackbarAction':
        this.consumedSnackbarCount = this.countSnackbars();
        this.ui.tapSnackbarAction();
        break;
      case 'openForYouModulesSettings': {
        const settings = new HomeFeedSettingsActivity();
        settings.openForYouModules();
        this.settingsActivity = settings;
        this.activities.startHostedActivity(settings);
        break;
      }
      case 'openFeedConfiguration':
        if (this.settingsActivity !== null) {
          this.settingsActivity.openFeedConfiguration();
        }
        break;
      case 'toggleForYouModule':
        if (this.settingsActivity !== null) {
          this.settingsActivity.toggleModule(str(event, 'moduleKey', ''), flag(event, 'visible', true));
        }
        break;
      case 'confirmAllModulesOff':
        if (this.settingsActivity !== null) {
          this.settingsActivity.confirmAllOff();
        }
        break;
      case 'cancelAllModulesOff':
        if (this.settingsActivity !== null) {
          this.settingsActivity.cancelAllOff();
        }
        break;
      case 'tapFeedConfigLocation':
        if (this.settingsActivity !== null) {
          const items = this.settingsActivity.feedConfigurationScreen.items();
          for (let i = 0; i < items.length; i++) {
            const item: FeedConfigurationItem = items[i];
            if (item.type.toString() === 'LOCATION') {
              this.settingsActivity.feedConfigurationScreen.clickItem(item.type as FeedConfigurationType);
            }
          }
        }
        break;
      case 'returnToFeed':
        this.settingsActivity = null;
        this.activities.popToRoot();
        break;
      case 'recreateFeed':
        this.settingsActivity = null;
        this.activities.popToRoot();
        if (this.homeActivity !== null) {
          this.homeActivity.onDestroy();
          this.homeActivity = null;
        }
        this.openHomeActivity();
        break;
      case 'serverRespond':
        this.server!.respond(str(event, 'api', ''));
        break;
      case 'clockAdvance':
        this.clock.advance(num(event, 'ms', 0));
        break;
      default:
        throw new Error(`Unsupported feed event: ${name}`);
    }
    this.clock.runUntilIdle();
  }

  snapshot(): Record<string, Object | null> {
    const vm = this.homeActivity !== null ? this.homeActivity.homeFragment.viewModel : null;
    const state = vm !== null ? vm.forYouState : null;
    const moduleKeys: string[] = [];
    if (state !== null) {
      for (let i = 0; i < state.modules.length; i++) {
        const m: ForYouModule = state.modules[i];
        moduleKeys.push(m.moduleKey());
      }
    }

    const forYouJson: Record<string, Object | null> = {
      'isInitialLoading': state !== null ? state.isInitialLoading : false,
      'error': state !== null ? state.error : null,
      'emptyState': state !== null && state.emptyState !== null ? state.emptyState.toString() : null,
      'moduleKeys': moduleKeys,
      'placesModule': null,
      'gamesModule': null
    };

    let settingsJson: Record<string, Object | null> | null = null;
    if (this.settingsActivity !== null) {
      const s = this.settingsActivity;
      const avail: string[] = [];
      const visible: string[] = [];
      const hiddenArr: string[] = [];
      const hidden = s.viewModel.hiddenModules();
      const entries = ForYouModuleType.entries();
      for (let i = 0; i < entries.length; i++) {
        const entry: ForYouModuleTypeEntry = entries[i];
        avail.push(entry.key);
        if (hidden.indexOf(entry.key) >= 0) {
          hiddenArr.push(entry.key);
        } else {
          visible.push(entry.key);
        }
      }
      const cfgArr: string[] = [];
      const cfgItems = s.feedConfigurationScreen.items();
      for (let i = 0; i < cfgItems.length; i++) {
        cfgArr.push(cfgItems[i].type.toString());
      }
      settingsJson = {
        'screen': s.currentScreen,
        'availableModuleKeys': avail,
        'visibleModuleKeys': visible,
        'hiddenModuleKeys': hiddenArr,
        'allOffDialogVisible': s.showAllOffDialog,
        'feedConfigTypes': cfgArr
      };
    }

    const locObj = Prefs.getPlacesLastLocationAndZoomLevel();
    const locJson: Record<string, Object> | null = locObj !== null ? {
      'latitude': locObj.latitude,
      'longitude': locObj.longitude,
      'zoom': locObj.zoom
    } : null;

    const hiddenModules = SettingsRepository.currentHiddenModules().slice();

    const prefsJson: Record<string, Object | null> = {
      'homeLanguageCode': Prefs.getHomeLanguageCode(),
      'placesLastLocation': locJson,
      'hiddenModules': hiddenModules,
      'hiddenCards': []
    };

    return {
      'activity': this.activities.currentActivityName(),
      'lastLaunchedExtras': this.activities.lastLaunchedExtras(),
      'selectedTab': vm !== null ? vm.selectedTab.toString() : 'FOR_YOU',
      'wikiSiteLanguage': vm !== null ? vm.wikiSite.languageCode : Prefs.getHomeLanguageCode(),
      'forYou': forYouJson,
      'settings': settingsJson,
      'prefs': prefsJson
    };
  }

  effects(): Row[] {
    return this.log.rows;
  }

  invokedMethods(): string[] {
    return this.trace;
  }

  private countSnackbars(): number {
    let count = 0;
    for (let i = 0; i < this.log.rows.length; i++) {
      if (this.log.rows[i]['name'] === 'snackbar') {
        count++;
      }
    }
    return count;
  }

  uiFeedLanguages(): string[] {
    if (!this.mounted) {
      return [];
    }
    return WikipediaApp.getInstance().languageState.appLanguageCodes.slice();
  }

  uiActiveSnackbar(): Record<string, Object | null> | null {
    if (!this.mounted) {
      return null;
    }
    let count = 0;
    let latest: Row | null = null;
    for (let i = 0; i < this.log.rows.length; i++) {
      const row = this.log.rows[i];
      if (row['name'] === 'snackbar') {
        count++;
        latest = row;
      }
    }
    if (count <= this.consumedSnackbarCount || latest === null) {
      return null;
    }
    const msg = typeof latest['message'] === 'string' ? (latest['message'] as string) : '';
    const act = typeof latest['actionLabel'] === 'string' ? (latest['actionLabel'] as string) : '';
    return {
      'message': msg,
      'actionLabel': act
    };
  }
}
