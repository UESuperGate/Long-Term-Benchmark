/*
 * Owner of the search and semantic deep-dive entry points: the production entry point that sets up WikipediaApp
 * over the platform leaves, delivers user and system events to SearchActivity, PageActivity and SettingsFragment,
 * and exposes the observation surface described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { Constants, InvokeSource } from '../Constants';
import { WikipediaApp, WikipediaAppLeaves } from '../WikipediaApp';
import { MainActivity } from '../main/MainActivity';
import { ExclusiveBottomSheetPresenter } from '../page/ExclusiveBottomSheetPresenter';
import { HistoryEntry } from '../page/Page';
import { PageActivity } from '../page/PageActivity';
import { PageTitle } from '../page/PageTitle';
import { Extras } from '../sdk/Sdk';
import { SearchActivity } from '../search/SearchActivity';
import { SemanticSearchFeedbackDialog } from '../search/semantic/SemanticSearchFeedbackDialog';
import { SemanticSearchInfoDialog } from '../search/semantic/SemanticSearchInfoDialog';
import { SemanticSearchResultsDialog } from '../search/semantic/SemanticSearchResultsDialog';
import { SwitchPreference } from '../settings/Preference';
import { PreferenceKeys } from '../settings/Prefs';
import { SettingsFragment } from '../settings/SettingsFragment';
import { UiState } from '../util/UiState';
import {
  EffectLog, FixtureActivities, FixtureClock, FixtureDialogs, FixturePrefs, FixtureRemoteConfig, FixtureServer,
  FixtureTestKitchen, FixtureUi, Row
} from './sdk/Fixtures';

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function optText(event: Record<string, Object>, key: string): string | null {
  const value = event[key];
  return typeof value === 'string' ? value : null;
}

function integer(event: Record<string, Object>, key: string): number {
  const value = event[key];
  if (typeof value !== 'number') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function flag(event: Record<string, Object>, key: string): boolean {
  const value = event[key];
  if (typeof value !== 'boolean') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

export class SearchOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private clock: FixtureClock = new FixtureClock();
  private prefs: FixturePrefs | null = null;
  private server: FixtureServer | null = null;
  private dialogs: FixtureDialogs = new FixtureDialogs();
  private activities: FixtureActivities = new FixtureActivities(this.log);
  private ui: FixtureUi = new FixtureUi(this.log);
  private mainActivity: MainActivity | null = null;
  private searchActivity: SearchActivity | null = null;
  private settings: SettingsFragment | null = null;
  private consumedSnackbarCount: number = 0;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('SearchOwner.mount');
    this.consumedSnackbarCount = 0;
    this.prefs = new FixturePrefs(given);
    this.server = new FixtureServer(given, this.log, this.clock);
    const install = optText(given, 'appInstallId');
    const lang = optText(given, 'language') ?? 'en';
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
    WikipediaApp.setInstance(new WikipediaApp(
      install !== null ? install : '00000000-0000-0000-0000-000000000000',
      lang,
      langs,
      new WikipediaAppLeaves(
        this.clock,
        this.server,
        this.prefs,
        new FixtureRemoteConfig(given),
        new FixtureTestKitchen(this.log),
        this.activities,
        this.dialogs,
        this.ui
      )
    ));
    this.mainActivity = new MainActivity();
    this.activities.launch(this.mainActivity);
    if (given['openSearch'] === true) {
      const source = InvokeSource.fromValue(optText(given, 'invokeSource'));
      const query = optText(given, 'query');
      this.openSearchActivity(source, query, false);
      this.clock.runUntilIdle();
    }
    this.log.clear();
  }

  private openSearchActivity(source: InvokeSource, query: string | null, emitStart: boolean): void {
    const activity = new SearchActivity(source, query);
    this.searchActivity = activity;
    if (emitStart) {
      const extras: Extras = {};
      extras[Constants.INTENT_EXTRA_INVOKE_SOURCE] = source.value;
      this.activities.startHostedActivity(activity, extras);
    } else {
      this.activities.launch(activity);
    }
    activity.onCreate();
  }

  private resultsDialog(): SemanticSearchResultsDialog | null {
    const shown = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this.activities.top());
    return shown instanceof SemanticSearchResultsDialog ? shown as SemanticSearchResultsDialog : null;
  }

  private infoDialog(): SemanticSearchInfoDialog | null {
    const shown = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this.activities.top());
    return shown instanceof SemanticSearchInfoDialog ? shown as SemanticSearchInfoDialog : null;
  }

  private feedbackDialog(): SemanticSearchFeedbackDialog | null {
    const shown = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this.activities.top());
    return shown instanceof SemanticSearchFeedbackDialog ? shown as SemanticSearchFeedbackDialog : null;
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`SearchOwner.${name}`);
    switch (name) {
      case 'searchSequence': {
        const steps = event['steps'] as Object[];
        for (let i = 0; i < steps.length; i++) {
          await this.dispatch(steps[i] as Record<string, Object>);
        }
        return;
      }
      case 'openSearch': {
        const source = InvokeSource.fromValue(optText(event, 'invokeSource'));
        const query = optText(event, 'query');
        this.openSearchActivity(source, query, true);
        break;
      }
      case 'openSettings': {
        const s = new SettingsFragment();
        s.onCreate();
        s.onResume();
        this.settings = s;
        break;
      }
      case 'togglePreference': {
        const pref = this.settings !== null ? this.settings.findPreference(text(event, 'key')) : null;
        if (pref instanceof SwitchPreference && pref.isVisible) {
          (pref as SwitchPreference).setCheckedValue(flag(event, 'value'));
        }
        break;
      }
      case 'typeQuery':
        if (this.searchActivity !== null) {
          this.searchActivity.searchFragment.onQueryTextChange(text(event, 'query'));
        }
        break;
      case 'tapRecentSearch':
        if (this.searchActivity !== null) {
          this.searchActivity.searchFragment.recentSearchesFragment.onItemClick(text(event, 'query'));
        }
        break;
      case 'selectSearchLanguage':
        if (this.searchActivity !== null) {
          this.searchActivity.searchFragment.onLanguageTabSelected(text(event, 'language'));
        }
        break;
      case 'tapLexicalResult':
        if (this.searchActivity !== null) {
          this.searchActivity.searchFragment.searchResultsFragment.clickResult(integer(event, 'index'));
        }
        break;
      case 'tapSemanticSearchEntryCard':
        if (this.searchActivity !== null) {
          this.searchActivity.searchFragment.searchResultsFragment.clickSemanticSearchEntryCard();
        }
        break;
      case 'tapSemanticSearchInfo':
        if (this.searchActivity !== null) {
          this.searchActivity.searchFragment.searchResultsFragment.clickSemanticSearchInfo();
        }
        break;
      case 'tapSemanticSearchClose':
        if (this.searchActivity !== null) {
          this.searchActivity.searchFragment.searchResultsFragment.clickSemanticSearchClose();
        }
        break;
      case 'tapSnackbarAction':
        this.consumedSnackbarCount = this.countSnackbars();
        this.ui.tapSnackbarAction();
        break;
      case 'tapInfoLearnMore': {
        const d = this.infoDialog();
        if (d !== null) {
          d.clickLearnMore();
        }
        break;
      }
      case 'closeInfoDialog': {
        const d = this.infoDialog();
        if (d !== null) {
          d.clickClose();
        }
        break;
      }
      case 'retrySemanticSearch': {
        const d = this.resultsDialog();
        if (d !== null) {
          d.clickRetry();
        }
        break;
      }
      case 'closeSemanticResults': {
        const d = this.resultsDialog();
        if (d !== null) {
          d.clickClose();
        }
        break;
      }
      case 'tapSemanticResult': {
        const d = this.resultsDialog();
        if (d !== null) {
          d.clickResult(integer(event, 'index'));
        }
        break;
      }
      case 'rateSemanticFeedback': {
        const d = this.resultsDialog();
        if (d !== null) {
          d.selectFeedbackRating(flag(event, 'isPositive'));
        }
        break;
      }
      case 'submitSemanticFeedback': {
        const d = this.resultsDialog();
        if (d !== null) {
          d.submitFeedback(text(event, 'text'));
        }
        break;
      }
      case 'rateFeedbackDialog': {
        const d = this.feedbackDialog();
        if (d !== null) {
          d.selectRating(flag(event, 'isPositive'));
        }
        break;
      }
      case 'submitFeedbackDialog': {
        const d = this.feedbackDialog();
        if (d !== null) {
          d.clickSubmit(text(event, 'text'));
        }
        break;
      }
      case 'closeFeedbackDialog': {
        const d = this.feedbackDialog();
        if (d !== null) {
          d.clickClose();
        }
        break;
      }
      case 'openPage': {
        const top = this.activities.top();
        if (top instanceof PageActivity) {
          const title = new PageTitle(text(event, 'title'), WikipediaApp.instance().wikiSite());
          title.fragment = optText(event, 'fragment');
          (top as PageActivity).loadPage(title, new HistoryEntry(title, HistoryEntry.SOURCE_INTERNAL_LINK));
        }
        break;
      }
      case 'openSidePanel': {
        const top = this.activities.top();
        if (top instanceof PageActivity) {
          (top as PageActivity).pageFragment.sidePanelHandler.isVisible = true;
        }
        break;
      }
      case 'closeSidePanel': {
        const top = this.activities.top();
        if (top instanceof PageActivity) {
          (top as PageActivity).pageFragment.sidePanelHandler.isVisible = false;
        }
        break;
      }
      case 'openTextSelection': {
        const top = this.activities.top();
        if (top instanceof PageActivity) {
          (top as PageActivity).isCabOpen = true;
        }
        break;
      }
      case 'closeTextSelection': {
        const top = this.activities.top();
        if (top instanceof PageActivity) {
          (top as PageActivity).isCabOpen = false;
        }
        break;
      }
      case 'backgroundApp':
        this.activities.pauseTop();
        break;
      case 'resumeApp':
        this.activities.resumeTop();
        break;
      case 'pressBack': {
        const top = this.activities.top();
        if (top !== null) {
          top.onBackPressed();
        }
        break;
      }
      case 'serverRespond':
        (this.server as FixtureServer).respond(text(event, 'api'));
        break;
      case 'clockAdvance':
        this.clock.advance(integer(event, 'ms'));
        break;
      default:
        throw new Error(`Unsupported search event: ${name}`);
    }
    this.clock.runUntilIdle();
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

  private activeSnackbarRow(): Row | null {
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
    const sb: Row = {};
    sb['message'] = latest['message'] !== undefined ? latest['message'] : null;
    sb['actionLabel'] = latest['actionLabel'] !== undefined ? latest['actionLabel'] : null;
    return sb;
  }

  private prefValue(key: string): Object | null {
    const prefs = this.prefs as FixturePrefs;
    return prefs.has(key) ? prefs.values[key] : null;
  }

  snapshot(): Record<string, Object | null> {
    let searchJson: Row | null = null;
    if (this.searchActivity !== null) {
      const frag = this.searchActivity.searchFragment.searchResultsFragment;
      const vm = frag.viewModel;
      const lexicalArr: Row[] = [];
      for (let i = 0; i < vm.lexicalResults.length; i++) {
        const r = vm.lexicalResults[i];
        const row: Row = {};
        row['title'] = r.pageTitle.prefixedText();
        row['type'] = r.type;
        lexicalArr.push(row);
      }
      let entryCard: Row | null = null;
      if (frag.shouldShowSemanticSearchEntryPoint()) {
        entryCard = {};
        entryCard['searchTerm'] = vm.searchTerm;
        entryCard['isFirstUse'] = vm.isSemanticSearchFirstUse;
        entryCard['betaLabel'] = 'semantic_search_beta_label';
      }
      searchJson = {};
      searchJson['query'] = vm.searchTerm;
      searchJson['languageCode'] = vm.languageCode;
      searchJson['languageCodes'] = WikipediaApp.instance().languageState.appLanguageCodes.slice();
      searchJson['semanticEnabled'] = frag.isSemanticSearchEffective();
      searchJson['isFirstUse'] = vm.isSemanticSearchFirstUse;
      searchJson['entryCard'] = entryCard;
      searchJson['lexicalResults'] = lexicalArr;
      searchJson['noResultsVisible'] = frag.shouldShowNoResults();
      searchJson['lexicalError'] = vm.isError;
      searchJson['searchIdSemantic'] = vm.lastXSearchIdSemantic;
    }

    let dialogJson: Row | null = null;
    const shown = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this.activities.top());
    if (shown instanceof SemanticSearchResultsDialog) {
      const d = shown as SemanticSearchResultsDialog;
      const vm = d.viewModel;
      const state = vm.semanticSearchResultsState;
      let status: string = 'loading';
      if (state.kind === UiState.KIND_ERROR) {
        status = 'error';
      } else if (state.kind === UiState.KIND_SUCCESS) {
        status = state.data !== null && state.data.length === 0 ? 'empty' : 'success';
      }
      const resultsArr: Row[] = [];
      if (state.kind === UiState.KIND_SUCCESS && state.data !== null) {
        for (let i = 0; i < state.data.length; i++) {
          const r = state.data[i];
          const row: Row = {};
          row['title'] = r.pageTitle.prefixedText();
          row['sectionTitle'] = r.sectionTitle;
          row['snippet'] = r.snippet;
          row['editCounts'] = r.editCounts;
          row['referenceCounts'] = r.referenceCounts;
          row['lastUpdated'] = r.lastUpdated;
          resultsArr.push(row);
        }
      }
      const fbRow: Row = {};
      fbRow['isVisible'] = vm.feedbackState.isVisible;
      fbRow['isPositive'] = vm.feedbackState.isPositive;

      dialogJson = {};
      dialogJson['type'] = 'semanticResults';
      dialogJson['languageCode'] = vm.languageCode;
      dialogJson['layoutDirection'] = d.layoutDirection();
      dialogJson['quotationMark'] = d.quotationMark();
      dialogJson['showLastUpdatedTime'] = d.showLastUpdatedTime();
      dialogJson['status'] = status;
      dialogJson['searchIdSemantic'] = vm.lastXSearchIdSemantic;
      dialogJson['results'] = resultsArr;
      dialogJson['feedback'] = fbRow;
    } else if (shown instanceof SemanticSearchInfoDialog) {
      const d = shown as SemanticSearchInfoDialog;
      dialogJson = {};
      dialogJson['type'] = 'semanticInfo';
      dialogJson['languageCode'] = d.languageCode;
      dialogJson['layoutDirection'] = d.layoutDirection();
      dialogJson['sampleTitle'] = d.sampleTitle();
      dialogJson['quotationMark'] = d.quotationMark();
      dialogJson['showLastUpdatedTime'] = d.showLastUpdatedTime();
    } else if (shown instanceof SemanticSearchFeedbackDialog) {
      const d = shown as SemanticSearchFeedbackDialog;
      dialogJson = {};
      dialogJson['type'] = 'semanticFeedback';
      dialogJson['languageCode'] = d.viewModel.languageCode;
      dialogJson['searchIdSemantic'] = d.viewModel.searchIdSemantic;
      dialogJson['selectedRating'] = d.viewModel.selectedRating;
    }

    let pageJson: Row | null = null;
    const top = this.activities.top();
    if (top instanceof PageActivity) {
      const pf = (top as PageActivity).pageFragment;
      const cmds = pf.executedJsCommands.slice();
      pageJson = {};
      pageJson['title'] = pf.title !== null ? pf.title.prefixedText() : null;
      pageJson['fragment'] = pf.title !== null ? pf.title.fragment : null;
      pageJson['isLoading'] = pf.isLoading;
      pageJson['sidePanelVisible'] = pf.sidePanelHandler.isVisible;
      pageJson['isCabOpen'] = (top as PageActivity).isCabOpen;
      pageJson['lastJsCommand'] = cmds.length > 0 ? cmds[cmds.length - 1] : null;
      pageJson['executedJsCommands'] = cmds;
    }

    let settingsJson: Row | null = null;
    if (this.settings !== null) {
      const cat = this.settings.findPreference(PreferenceKeys.SEMANTIC_SEARCH_SETTINGS_CATEGORY);
      const enabled = this.settings.findPreference(PreferenceKeys.SEMANTIC_SEARCH_ENABLED);
      let semRow: Row | null = null;
      if (cat !== null && cat.isVisible && enabled !== null) {
        semRow = {};
        semRow['visible'] = true;
        semRow['enabled'] = enabled.isChecked;
      }
      settingsJson = {};
      settingsJson['semanticSearch'] = semRow;
    }

    const prefsRow: Row = {};
    prefsRow['semanticSearchEnabled'] = this.prefValue('semanticSearchEnabled');
    prefsRow['semanticSearchFirstUse'] = this.prefValue('semanticSearchFirstUse');
    prefsRow['ab_test_semantic-search-phase-2'] = this.prefValue('ab_test_semantic-search-phase-2');
    prefsRow['ab_test_exposure_sent_semantic-search-phase-2'] = this.prefValue('ab_test_exposure_sent_semantic-search-phase-2');

    const result: Record<string, Object | null> = {};
    result['activity'] = top !== null ? top.activityName() : null;
    result['search'] = searchJson;
    result['dialog'] = dialogJson;
    result['page'] = pageJson;
    result['settings'] = settingsJson;
    result['activeSnackbar'] = this.activeSnackbarRow();
    result['prefs'] = prefsRow;
    return result;
  }

  effects(): Row[] {
    return this.log.rows;
  }

  invokedMethods(): string[] {
    return this.trace;
  }
}
