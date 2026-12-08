import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { HostedActivity, Instrument } from '../sdk/Sdk';
import { SearchFragment } from './SearchFragment';

export class SearchActivity implements HostedActivity {
  private resumed: boolean = false;
  private finishing: boolean = false;
  private changingConfigs: boolean = false;
  instrument: Instrument | null = null;
  readonly searchFragment: SearchFragment;

  constructor(invokeSource: InvokeSource = InvokeSource.SEARCH, initialQuery: string | null = null) {
    this.searchFragment = new SearchFragment(this, invokeSource, initialQuery);
  }

  activityName(): string {
    return 'SearchActivity';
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

  onCreate(): void {
    this.instrument = TestKitchenAdapter.client().getInstrument('apps-search')
      .setDefaultActionSource('search')
      .startFunnel('search');
    this.searchFragment.onCreateView();
  }

  onResume(): void {
    this.resumed = true;
  }

  onPause(): void {
    this.resumed = false;
  }

  onBackPressed(): void {
    this.finishing = true;
    if (this.instrument !== null) {
      this.instrument.submitInteraction('click', null, null, 'search_back');
    }
    WikipediaApp.instance().activities.finish(this);
  }

  onDestroy(): void {}
}
