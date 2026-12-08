/*
 * Port of page/PageActivity.kt (r/50610), reduced to view intents, tabs, and the edit-section request and result.
 * Results come back through the ActivityHost leaf.
 */
import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { Service } from '../dataclient/Service';
import { WikiSite } from '../dataclient/WikiSite';
import { EDITOR_CHOICE_VE, showEditorChoiceDialog } from '../edit/EditorChoiceDialog';
import { EditHandler } from '../edit/EditHandler';
import { EditSectionActivity } from '../edit/EditSectionActivity';
import { EditSectionViewModel } from '../edit/EditSectionViewModel';
import { Extras, HostedActivity } from '../sdk/Sdk';
import { Prefs } from '../settings/Prefs';
import { RemoteConfig } from '../settings/RemoteConfig';
import { FeedbackUtil } from '../util/FeedbackUtil';
import { Intent, Uri } from '../util/Uri';
import { UriUtil } from '../util/UriUtil';
import { HistoryEntry, TabPosition } from './Page';
import { PageFragment, PageFragmentCallback } from './PageFragment';
import { PageTitle } from './PageTitle';

export class PageActivity implements HostedActivity, PageFragmentCallback {
  tabs: PageFragment[] = [];
  private currentTab: number = -1;
  isDestroyed: boolean = false;

  activityName(): string {
    return 'PageActivity';
  }

  get pageFragment(): PageFragment {
    if (this.currentTab < 0) {
      this.tabs.push(new PageFragment(this));
      this.currentTab = 0;
    }
    return this.tabs[this.currentTab];
  }

  private onEditSectionResult(resultCode: number): void {
    if (resultCode === EditHandler.RESULT_REFRESH_PAGE) {
      FeedbackUtil.showMessage('edit_saved_successfully');

      // and reload the page...
      this.pageFragment.refreshPage();
    }
  }

  onNewIntent(intent: Intent): void {
    this.handleIntent(intent);
  }

  private handleIntent(intent: Intent): void {
    if (Intent.ACTION_VIEW === intent.action && intent.data !== null) {
      let uri: Uri = intent.data;

      // Push back if the user is still in the Visual Editor flow.
      const veaction = uri.getQueryParameter('veaction');
      if (veaction !== null && veaction === 'edit') {
        const title = PageTitle.titleForUri(uri, new WikiSite(uri.authority ?? ''));
        const section = Number.parseInt(uri.getQueryParameter('section') ?? '');
        const sectionId = Number.isNaN(section) ? 0 : section;
        // If the link is a VisualEditor edit link, then we should open it in an external browser.
        this.openVisualEditorInExternalBrowser(title, sectionId);
        return;
      }

      TestKitchenAdapter.client().getInstrument('apps-open').submitInteraction('app_open', 'external_link');

      if (uri.scheme === 'wikipedia') {
        uri = uri.withScheme(WikiSite.DEFAULT_SCHEME);
        const saved = uri.getQueryParameter('saved');
        if (saved !== null && saved === 'true') {
          const parsed = Number.parseInt(uri.getQueryParameter('revision') ?? '');
          const revision: number | null = Number.isNaN(parsed) ? null : parsed;
          const currentTitle = this.pageFragment.title();
          if (revision !== null && currentTitle !== null) {
            EditSectionViewModel.retryUntilNewRevision(currentTitle, revision, 10, (value: number | null, error: Error | null) => {
              if (error === null) {
                this.pageFragment.refreshPage();
                FeedbackUtil.showMessage('edit_saved_successfully');
              }
            });
          } else {
            WikipediaApp.instance().mainScheduler.post(() => {
              if (!this.isDestroyed) {
                FeedbackUtil.showMessage('edit_saved_successfully');
              }
            });
          }
        }
      }

      if (uri.scheme !== null && uri.scheme === 'http') {
        // For external links, ensure that they're using https.
        uri = uri.withScheme(WikiSite.DEFAULT_SCHEME);
      }
      if (!Service.isWikimediaAuthority(uri.authority)) {
        UriUtil.visitInExternalBrowser(uri.toString());
        this.finish();
        return;
      }
      const wiki = new WikiSite(uri.authority ?? '');
      const title = PageTitle.titleForUri(uri, wiki);
      const historyEntry = new HistoryEntry(title, HistoryEntry.SOURCE_EXTERNAL_LINK);
      this.loadPage(title, historyEntry, TabPosition.NEW_TAB_FOREGROUND);
    }
  }

  loadPage(title: PageTitle, entry: HistoryEntry, position: TabPosition): void {
    if (position === TabPosition.NEW_TAB_FOREGROUND && this.currentTab >= 0 && this.pageFragment.title() !== null) {
      this.tabs.push(new PageFragment(this));
      this.currentTab = this.tabs.length - 1;
    }
    this.pageFragment.loadPage(title, entry);
  }

  onPageRequestEditSection(sectionId: number, sectionAnchor: string | null, title: PageTitle, highlightText: string | null): void {
    const android = RemoteConfig.config().androidv1;
    const isVisualEditorEnabled = android !== null && android.visualEditorEnabled !== null ? android.visualEditorEnabled : false;
    const launchEditor = (): void => {
      if (Prefs.editorModeChoice === EDITOR_CHOICE_VE && isVisualEditorEnabled) {
        this.openVisualEditorInExternalBrowser(title, sectionId);
      } else {
        const extras = EditSectionActivity.newIntent(sectionId, sectionAnchor, title, InvokeSource.PAGE_ACTIVITY, highlightText);
        const activity = new EditSectionActivity(extras, title.wikiSite);
        WikipediaApp.instance().activities.startActivityForResult(activity, extras, (resultCode: number, data: Extras) => {
          this.onEditSectionResult(resultCode);
        });
        activity.onCreate(null);
      }
    };
    if (Prefs.editorModeChoiceShowDialog && isVisualEditorEnabled) {
      showEditorChoiceDialog(false, (editorChoice: number, dontShowAgain: boolean) => {
        Prefs.editorModeChoice = editorChoice;
        Prefs.editorModeChoiceShowDialog = !dontShowAgain;
        launchEditor();
      });
    } else {
      launchEditor();
    }
  }

  private openVisualEditorInExternalBrowser(title: PageTitle, sectionId: number): void {
    const appInstallId = WikipediaApp.instance().appInstallID;
    UriUtil.visitInExternalBrowser(title.getWebApiUrl(`veaction=edit&section=${sectionId}&returntoapp=1&appinstallid=${appInstallId}`));
  }

  onBackPressed(): void {
    this.finish();
  }

  private finish(): void {
    this.isDestroyed = true;
    const data: Extras = {};
    WikipediaApp.instance().activities.finish(this, 0, data);
  }
}
