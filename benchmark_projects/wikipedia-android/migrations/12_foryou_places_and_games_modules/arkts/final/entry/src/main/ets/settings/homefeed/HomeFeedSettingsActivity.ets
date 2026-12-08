import { HostedActivity } from '../../sdk/Sdk';
import { WikipediaApp } from '../../WikipediaApp';
import { FeedConfigurationScreen } from './FeedConfigurationScreen';
import { ForYouModuleType, ForYouModuleTypeEntry } from './ForYouModulesScreen';
import { ModulesViewModel } from './ModulesViewModel';

export class HomeFeedSettingsActivity implements HostedActivity {
  private resumed: boolean = false;
  private finishing: boolean = false;

  readonly viewModel: ModulesViewModel = new ModulesViewModel();
  currentScreen: string = 'forYouModules';
  showAllOffDialog: boolean = false;
  lastToggledOffKey: string = '';

  private readonly instrument = WikipediaApp.getInstance().testKitchenClient.getInstrument('apps-feed');
  readonly feedConfigurationScreen: FeedConfigurationScreen = new FeedConfigurationScreen(
    this.viewModel,
    () => {},
    () => {
      WikipediaApp.getInstance().activities.startActivity('PlacesActivity');
    }
  );

  activityName(): string {
    return 'HomeFeedSettingsActivity';
  }

  isResumed(): boolean {
    return this.resumed;
  }

  isFinishing(): boolean {
    return this.finishing;
  }

  openForYouModules(): void {
    this.currentScreen = 'forYouModules';
  }

  openFeedConfiguration(): void {
    this.currentScreen = 'feedConfiguration';
  }

  toggleModule(key: string, isVisible: boolean): void {
    const entries = ForYouModuleType.entries();
    const exists = entries.some((entry: ForYouModuleTypeEntry) => entry.key === key);
    if (!exists) {
      return;
    }
    this.instrument.submitInteraction(
      isVisible ? 'enable' : 'disable',
      null,
      'feed_for_you',
      key
    );
    this.viewModel.toggleModuleVisibility(key, isVisible);
    if (!isVisible) {
      const hidden = this.viewModel.hiddenModules();
      if (entries.every((entry: ForYouModuleTypeEntry) => hidden.indexOf(entry.key) >= 0)) {
        this.lastToggledOffKey = key;
        this.showAllOffDialog = true;
      }
    }
  }

  confirmAllOff(): void {
    if (!this.showAllOffDialog) {
      return;
    }
    this.showAllOffDialog = false;
    this.instrument.submitInteraction('click', null, 'feed_for_you', 'modules_off_confirm');
  }

  cancelAllOff(): void {
    if (!this.showAllOffDialog) {
      return;
    }
    this.showAllOffDialog = false;
    this.instrument.submitInteraction('click', null, 'feed_for_you', 'modules_off_cancel');
    this.viewModel.toggleModuleVisibility(this.lastToggledOffKey, true);
  }

  onResume(): void {
    this.resumed = true;
  }

  onPause(): void {
    this.resumed = false;
  }

  onBackPressed(): void {
    this.finishing = true;
    WikipediaApp.getInstance().activities.finish(this);
  }

  onDestroy(): void {}
}
