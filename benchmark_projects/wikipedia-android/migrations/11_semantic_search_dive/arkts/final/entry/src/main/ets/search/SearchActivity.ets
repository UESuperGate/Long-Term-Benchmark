import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { ExclusiveBottomSheetPresenter } from '../page/ExclusiveBottomSheetPresenter';
import { HostedActivity, Instrument } from '../sdk/Sdk';
import { SearchFragment } from './SearchFragment';
import { SemanticSearchAbTest } from './semantic/SemanticSearchAbTest';
import { SemanticSearchResultsDialog } from './semantic/SemanticSearchResultsDialog';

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
    const inst = TestKitchenAdapter.client().getInstrument('apps-search')
      .setDefaultActionSource('search')
      .startFunnel('search');
    new SemanticSearchAbTest().setExperimentIfEligible(inst);
    this.instrument = inst;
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

  onDestroy(): void {
    const sheet = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this);
    if (sheet instanceof SemanticSearchResultsDialog) {
      (sheet as SemanticSearchResultsDialog).onDestroy();
    }
    this.searchFragment.searchResultsFragment.viewModel.cleanup();
  }
}
