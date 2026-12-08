/*
 * Port of page/PageActivity.kt (r/50600), reduced to view intents, tabs, and the edit-section request and result.
 * Results come back through the ActivityHost leaf.
 */
import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { Service } from '../dataclient/Service';
import { WikiSite } from '../dataclient/WikiSite';
import { EditHandler } from '../edit/EditHandler';
import { EditSectionActivity } from '../edit/EditSectionActivity';
import { Extras, HostedActivity } from '../sdk/Sdk';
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
      const title = this.pageFragment.model.title;
      const entry = this.pageFragment.model.curEntry;
      if (title !== null && entry !== null) {
        this.pageFragment.loadPage(title, entry, true);
      }
    }
  }

  onNewIntent(intent: Intent): void {
    this.handleIntent(intent);
  }

  private handleIntent(intent: Intent): void {
    if (Intent.ACTION_VIEW === intent.action && intent.data !== null) {
      TestKitchenAdapter.client().getInstrument('apps-open').submitInteraction('app_open', 'external_link');
      let uri: Uri = intent.data;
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
    const extras = EditSectionActivity.newIntent(sectionId, sectionAnchor, title, InvokeSource.PAGE_ACTIVITY, highlightText);
    const activity = new EditSectionActivity(extras, title.wikiSite);
    WikipediaApp.instance().activities.startActivityForResult(activity, extras, (resultCode: number, data: Extras) => {
      this.onEditSectionResult(resultCode);
    });
    activity.onCreate(null);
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
