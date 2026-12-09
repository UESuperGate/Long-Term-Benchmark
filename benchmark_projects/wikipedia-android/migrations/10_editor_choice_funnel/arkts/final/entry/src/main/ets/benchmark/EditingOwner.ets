/*
 * Owner of the article-editing entry points: the production entry point that sets up WikipediaApp over the platform
 * leaves, delivers the user's and the system's events to the page, edit and settings screens, and is the public
 * observation surface described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { AppManifest } from '../AppManifest';
import { WikipediaApp, WikipediaAppLeaves } from '../WikipediaApp';
import { EDITOR_CHOICE_SOURCE, EDITOR_CHOICE_VE, EditorChoiceContent } from '../edit/EditorChoiceDialog';
import { EditHandler } from '../edit/EditHandler';
import { EditSectionActivity } from '../edit/EditSectionActivity';
import { MainActivity } from '../main/MainActivity';
import { HistoryEntry, TabPosition } from '../page/Page';
import { PageActivity } from '../page/PageActivity';
import { PageFragment } from '../page/PageFragment';
import { PageTitle } from '../page/PageTitle';
import { ShownDialog } from '../sdk/Sdk';
import { Preference } from '../settings/Preference';
import { SettingsFragment } from '../settings/SettingsFragment';
import { Intent, Uri } from '../util/Uri';
import { AlertDialog, PopupMenu } from '../views/Dialogs';
import {
  EffectLog, FixtureAccount, FixtureActivities, FixtureClock, FixtureDialogs, FixtureEventPlatform, FixturePrefs,
  FixtureRemoteConfig, FixtureServer, FixtureTestKitchen, FixtureUi, Row
} from './sdk/Fixtures';

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

function integer(event: Record<string, Object>, key: string): number {
  const value = event[key];
  if (typeof value !== 'number') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

export class EditingOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private clock: FixtureClock = new FixtureClock();
  private prefs: FixturePrefs | null = null;
  private server: FixtureServer | null = null;
  private dialogs: FixtureDialogs = new FixtureDialogs();
  private activities: FixtureActivities = new FixtureActivities(this.log);
  private mainActivity: MainActivity | null = null;
  private pageActivity: PageActivity = new PageActivity();
  private settings: SettingsFragment | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('EditingOwner.mount');
    const account = new FixtureAccount(given);
    this.prefs = new FixturePrefs(given);
    this.server = new FixtureServer(given, this.log, this.clock, account);
    const install = given['appInstallId'];
    const language = given['language'];
    WikipediaApp.setInstance(new WikipediaApp(
      typeof install === 'string' ? install : '00000000-0000-0000-0000-000000000000',
      typeof language === 'string' ? language : 'en',
      new WikipediaAppLeaves(this.clock, this.server, this.prefs, new FixtureRemoteConfig(given),
        new FixtureTestKitchen(this.log), new FixtureEventPlatform(this.log), account, this.activities, this.dialogs,
        new FixtureUi(this.log))));
    this.mainActivity = new MainActivity();
    this.pageActivity = new PageActivity();
    this.activities.launch(this.mainActivity);
    this.activities.launch(this.pageActivity);
    const openPage = given['openPage'];
    if (typeof openPage === 'string') {
      const title = new PageTitle(openPage, WikipediaApp.instance().wikiSite());
      this.pageActivity.loadPage(title, new HistoryEntry(title, HistoryEntry.SOURCE_INTERNAL_LINK), TabPosition.CURRENT_TAB);
      this.clock.runUntilIdle();
    }
    this.log.clear();
  }

  private shown(): ShownDialog | null {
    return this.dialogs.shown();
  }

  private popup(): PopupMenu {
    const shown = this.shown();
    if (shown instanceof PopupMenu) {
      return shown as PopupMenu;
    }
    throw new Error('no popup menu is shown');
  }

  private alert(): AlertDialog {
    const shown = this.shown();
    if (shown instanceof AlertDialog) {
      return shown as AlertDialog;
    }
    throw new Error('no alert dialog is shown');
  }

  private editorChoice(): EditorChoiceContent {
    const shown = this.shown();
    if (shown instanceof EditorChoiceContent) {
      return shown as EditorChoiceContent;
    }
    throw new Error('no editor choice dialog is shown');
  }

  private editor(): EditSectionActivity {
    const top = this.activities.top();
    if (top instanceof EditSectionActivity) {
      return top as EditSectionActivity;
    }
    throw new Error('the source editor is not open');
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`EditingOwner.${name}`);
    switch (name) {
      case 'openPage': {
        const title = new PageTitle(text(event, 'title'), WikipediaApp.instance().wikiSite());
        this.pageActivity.loadPage(title, new HistoryEntry(title, HistoryEntry.SOURCE_INTERNAL_LINK), TabPosition.CURRENT_TAB);
        break;
      }
      case 'tapEditPencil': {
        const payload: Record<string, Object> = { 'sectionId': integer(event, 'sectionId') };
        this.pageActivity.pageFragment.onBridgeMessage(EditHandler.TYPE_EDIT_SECTION, payload);
        break;
      }
      case 'tapEditArticle':
        this.pageActivity.pageFragment.editArticle();
        break;
      case 'chooseEditMenuItem': {
        const item = text(event, 'item');
        if (item === 'editDescription') {
          this.popup().clickItem(EditHandler.MENU_EDIT_DESCRIPTION);
        } else if (item === 'editLeadSection') {
          this.popup().clickItem(EditHandler.MENU_EDIT_LEAD_SECTION);
        } else {
          throw new Error('unknown menu item');
        }
        break;
      }
      case 'dismissEditMenu':
        this.popup().dismiss();
        break;
      case 'selectEditor':
        this.editorChoice().selectEditor(text(event, 'editor') === 'visual' ? EDITOR_CHOICE_VE : EDITOR_CHOICE_SOURCE);
        break;
      case 'toggleDontShowAgain':
        this.editorChoice().toggleDontShowAgain();
        break;
      case 'confirmEditorChoice':
        this.editorChoice().clickConfirm();
        break;
      case 'cancelEditorChoice':
        this.editorChoice().clickCancel();
        break;
      case 'openLink': {
        const uri = Uri.parse(text(event, 'uri'));
        const intent = new Intent(Intent.ACTION_VIEW, uri);
        if (AppManifest.activityForViewIntent(uri) === AppManifest.MAIN_ACTIVITY) {
          (this.mainActivity as MainActivity).onNewIntent(intent);
        } else {
          this.pageActivity.onNewIntent(intent);
        }
        break;
      }
      case 'openSettings': {
        const settings = new SettingsFragment();
        settings.onCreate();
        settings.onResume();
        this.settings = settings;
        break;
      }
      case 'tapPreference': {
        const pref = this.settings !== null ? this.settings.findPreference(text(event, 'key')) : null;
        if (pref !== null && pref.isVisible) {
          pref.performClick();
        }
        break;
      }
      case 'typeWikitext':
        this.editor().onTextChanged(text(event, 'text'));
        break;
      case 'editorNext':
        this.editor().clickNextButton();
        break;
      case 'pressBack': {
        const top = this.activities.top();
        if (top !== null) {
          top.onBackPressed();
        }
        break;
      }
      case 'dialogPositive':
        this.alert().clickPositive();
        break;
      case 'dialogNegative':
        this.alert().clickNegative();
        break;
      case 'serverRespond':
        (this.server as FixtureServer).respond(text(event, 'api'));
        break;
      case 'clockAdvance':
        this.clock.advance(integer(event, 'ms'));
        break;
      default:
        throw new Error(`Unsupported editing event: ${name}`);
    }
    this.clock.runUntilIdle();
  }

  private prefValue(key: string): Object | null {
    const prefs = this.prefs as FixturePrefs;
    return prefs.has(key) ? prefs.values[key] : null;
  }

  snapshot(): Record<string, Object | null> {
    const shown = this.shown();
    let dialog: Row | null = null;
    if (shown instanceof AlertDialog) {
      const alert = shown as AlertDialog;
      dialog = { 'type': 'alert', 'title': alert.title, 'message': alert.message, 'positive': alert.positiveButton, 'negative': alert.negativeButton };
    } else if (shown instanceof EditorChoiceContent) {
      const content = shown as EditorChoiceContent;
      dialog = {
        'type': 'editorChoice', 'title': content.dialogConfigData.dialogTitle,
        'confirmButton': content.dialogConfigData.confirmButtonText,
        'selected': content.selectedEditor === EDITOR_CHOICE_VE ? 'visual' : 'source',
        'dontShowAgain': content.dontShowAgain, 'showsDontShowAgain': content.showsDontShowAgain()
      };
    }
    let popup: Row | null = null;
    if (shown instanceof PopupMenu) {
      popup = { 'items': (shown as PopupMenu).items };
    }
    let page: Row | null = null;
    if (this.pageActivity.tabs.length > 0) {
      const fragment: PageFragment = this.pageActivity.pageFragment;
      const title = fragment.title();
      page = { 'title': title !== null ? title.prefixedText() : null, 'tabCount': this.pageActivity.tabs.length, 'isLoading': fragment.isLoading };
    }
    let editor: Row | null = null;
    const top = this.activities.top();
    if (top instanceof EditSectionActivity) {
      const screen = top as EditSectionActivity;
      editor = { 'title': screen.viewModel.pageTitle.prefixedText(), 'sectionId': screen.viewModel.sectionID, 'step': screen.step };
    }
    let settings: Row | null = null;
    if (this.settings !== null) {
      const pref: Preference | null = this.settings.findPreference('editorModeChoice');
      const editorPref: Row | null = pref !== null ? { 'visible': pref.isVisible, 'summary': pref.summary } : null;
      settings = { 'editorModeChoice': editorPref };
    }
    const prefs: Row = {
      'editorModeChoice': this.prefValue('editorModeChoice'),
      'editorModeChoiceShowDialog': this.prefValue('editorModeChoiceShowDialog')
    };
    const result: Record<string, Object | null> = {
      'activity': top !== null ? top.activityName() : null,
      'page': page,
      'popup': popup,
      'dialog': dialog,
      'editor': editor,
      'prefs': prefs,
      'settings': settings
    };
    return result;
  }

  uiState(): Record<string, Object | null> {
    const sectionsArr: Row[] = [];
    if (this.pageActivity.tabs.length > 0) {
      const currentPage = this.pageActivity.pageFragment.page();
      if (currentPage !== null) {
        for (let i = 0; i < currentPage.sections.length; i++) {
          const sec = currentPage.sections[i];
          sectionsArr.push({ 'id': sec.id, 'anchor': sec.anchor });
        }
      }
    }
    const top = this.activities.top();
    const editorText: string = top instanceof EditSectionActivity ? (top as EditSectionActivity).text : '';
    const prefsArr: Row[] = [];
    if (this.settings !== null) {
      for (let i = 0; i < this.settings.preferences.length; i++) {
        const p = this.settings.preferences[i];
        prefsArr.push({ 'key': p.key, 'title': p.title, 'visible': p.isVisible, 'summary': p.summary });
      }
    }
    const result: Record<string, Object | null> = {
      'sections': sectionsArr,
      'editorText': editorText,
      'preferences': prefsArr
    };
    return result;
  }

  effects(): Row[] {
    return this.log.rows;
  }

  invokedMethods(): string[] {
    return this.trace;
  }
}
