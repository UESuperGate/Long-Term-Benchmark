import resourceManager from '@ohos.resourceManager';
import { IntentListItem } from '../model/SiteCreationIntentsPage/IntentListItem';

const SCROLL_SNAP_THRESHOLD_VP: number = 96; // R.dimen.siq_header_scroll_snap_threshold = -96dp

/**
 * Port of SiteCreationIntentsViewModel (activity-scoped on Android).
 * The shell should pass one instance so search text survives wizard back navigation.
 */
@ObservedV2
export class SiteCreationIntentsPageViewModel {
  @Trace isAppBarTitleVisible: boolean = false;
  @Trace isHeaderVisible: boolean = true;
  @Trace searchInput: string = '';
  @Trace items: IntentListItem[] = [];

  private initialized: boolean = false;
  private fullItems: IntentListItem[] = [];
  private defaultItems: IntentListItem[] = [];
  private searchQuery: string = '';
  private siteNameFeatureEnabled: boolean = true;

  start(featureSiteNameEnabled: boolean = true): void {
    this.siteNameFeatureEnabled = featureSiteNameEnabled;
    if (this.initialized) {
      return;
    }
    // TODO(data-layer): SiteCreationTracker.trackSiteIntentQuestionViewed()
  }

  initializeFromResources(resourceManager: resourceManager.ResourceManager): void {
    if (this.initialized) {
      return;
    }
    const slugs: string[] =
      resourceManager.getStringArrayValueSync($r('app.strarray.site_creation_intents_slugs').id);
    const verticals: string[] =
      resourceManager.getStringArrayValueSync($r('app.strarray.site_creation_intents_strings').id);
    const emojis: string[] =
      resourceManager.getStringArrayValueSync($r('app.strarray.site_creation_intents_emojis').id);
    const defaults: string[] =
      resourceManager.getStringArrayValueSync($r('app.strarray.site_creation_intents_defaults').id);
    if (slugs.length !== verticals.length || slugs.length !== emojis.length) {
      throw new Error('Intents arrays size mismatch');
    }
    const built: IntentListItem[] = [];
    for (let index: number = 0; index < slugs.length; index++) {
      built.push(new IntentListItem(slugs[index], verticals[index], emojis[index]));
    }
    this.fullItems = built;
    const defaultSet: Set<string> = new Set(defaults);
    this.defaultItems = built.filter((item: IntentListItem) => defaultSet.has(item.verticalSlug));
    this.items = this.defaultItems.slice();
    this.initialized = true;
  }

  onSkipPressed(): void {
    // TODO(data-layer): SiteCreationTracker.trackSiteIntentQuestionSkipped()
  }

  onBackPressed(): void {
    // TODO(data-layer): SiteCreationTracker.trackSiteIntentQuestionCanceled()
  }

  selectedIntentForItem(item: IntentListItem): string | undefined {
    if (item.isCustomVertical()) {
      const query: string = this.searchQuery.trim();
      if (query.length === 0) {
        return undefined;
      }
      // TODO(data-layer): trackSiteIntentQuestionCustomVerticalSelected(query)
      return query;
    }
    // TODO(data-layer): trackSiteIntentQuestionVerticalSelected(item.verticalSlug)
    return item.verticalText;
  }

  onAppBarScrollOffset(scrollYOffset: number): void {
    const equivalentVerticalOffset: number = -scrollYOffset;
    const shouldAppBarTitleBeVisible: boolean =
      equivalentVerticalOffset < -SCROLL_SNAP_THRESHOLD_VP;
    if (!this.isHeaderVisible) {
      return;
    }
    if (this.isAppBarTitleVisible === shouldAppBarTitleBeVisible) {
      return;
    }
    this.isAppBarTitleVisible = shouldAppBarTitleBeVisible;
  }

  onSearchInputFocused(): void {
    if (!this.isHeaderVisible) {
      return;
    }
    // TODO(data-layer): SiteCreationTracker.trackSiteIntentQuestionSearchFocused()
    this.isAppBarTitleVisible = true;
    this.isHeaderVisible = false;
    this.items = this.fullItems.slice();
    this.resetListScroll = true;
  }

  /** Page sets this to false after scrolling the list to the top. */
  @Trace resetListScroll: boolean = false;

  onSearchTextChanged(userInput: string): void {
    this.searchInput = userInput;
    const query: string = userInput.trim();
    this.searchQuery = query;
    let results: IntentListItem[] = query.length === 0
      ? this.fullItems
      : this.fullItems.filter((item: IntentListItem) =>
        item.verticalText.toLowerCase().includes(query.toLowerCase()));
    if (query.length > 0) {
      const exactMatch: boolean =
        results.length === 1 && results[0].verticalText.toLowerCase() === query.toLowerCase();
      if (!exactMatch) {
        results = [IntentListItem.customVertical(query), ...results];
      }
    }
    this.items = results;
    this.resetListScroll = true;
  }

  acknowledgeListScrollReset(): void {
    this.resetListScroll = false;
  }

  currentSearchQuery(): string {
    return this.searchQuery;
  }

  shouldFocusSearchInput(): boolean {
    return !this.isHeaderVisible;
  }

  pickRouteAfterSelection(): string {
    return this.siteNameFeatureEnabled ? 'SiteCreationSiteNamePage' : 'SiteCreationDomainsPage';
  }
}