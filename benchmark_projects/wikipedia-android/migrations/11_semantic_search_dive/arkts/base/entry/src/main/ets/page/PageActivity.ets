import { WikipediaApp } from '../WikipediaApp';
import { Extras, HostedActivity } from '../sdk/Sdk';
import { HistoryEntry } from './Page';
import { PageFragment, PageFragmentCallback } from './PageFragment';
import { PageTitle } from './PageTitle';

export class PageActivity implements HostedActivity, PageFragmentCallback {
  static readonly ARG_TITLE: string = 'title';
  static readonly EXTRA_HISTORYENTRY: string = 'org.wikipedia.history.historyentry';

  private resumed: boolean = false;
  private finishing: boolean = false;
  private changingConfigs: boolean = false;
  isCabOpen: boolean = false;
  readonly pageFragment: PageFragment;

  constructor() {
    this.pageFragment = new PageFragment(this);
  }

  activityName(): string {
    return 'PageActivity';
  }

  isResumed(): boolean {
    return this.resumed;
  }

  isFinishing(): boolean {
    return this.finishing;
  }

  isChangingConfigurations(): boolean {
    return this.changingConfigs;
  }

  startWithIntent(extras: Extras): void {
    const rawTitle = extras[PageActivity.ARG_TITLE];
    if (!(rawTitle instanceof PageTitle)) {
      return;
    }
    const title = rawTitle as PageTitle;
    const rawEntry = extras[PageActivity.EXTRA_HISTORYENTRY];
    const entry = rawEntry instanceof HistoryEntry
      ? rawEntry as HistoryEntry
      : new HistoryEntry(title, HistoryEntry.SOURCE_SEARCH);
    this.pageFragment.loadPage(title, entry);
  }

  loadPage(title: PageTitle, entry: HistoryEntry): void {
    this.pageFragment.loadPage(title, entry);
  }

  onPageLoadComplete(): void {}

  onPageLoadError(title: PageTitle): void {}

  onResume(): void {
    this.resumed = true;
  }

  onPause(): void {
    this.resumed = false;
  }

  onBackPressed(): void {
    this.finishing = true;
    WikipediaApp.instance().activities.finish(this);
  }

  onDestroy(): void {}
}
