import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { LayoutCategoryUi, LayoutListItem } from '../model/HomePagePickerPage/LayoutPickerTypes';

export const DEFAULT_HOME_TEMPLATE_SLUG: string = 'default';

/** Negative dp value from values/dimens.xml picker_header_scroll_snap_threshold. */
const HEADER_SCROLL_THRESHOLD_VP: number = -54;

type PickerPhase = 'loading' | 'content' | 'error';

/**
 * HomePagePickerViewModel + LayoutPickerViewModel behavior with mock starter designs.
 */
@ObservedV2
export class HomePagePickerPageViewModel {
  @Trace phase: PickerPhase = 'loading';
  @Trace isHeaderVisible: boolean = false;
  @Trace layoutCategories: LayoutCategoryUi[] = [];
  @Trace showDesignPreview: boolean = false;
  @Trace selectedLayoutSlug: string | null = null;
  private vertical: string = '';
  private loadedThumbnailSlugs: Set<string> = new Set<string>();
  private started: boolean = false;

  start(siteIntent: string | null, phoneLandscape: boolean): void {
    const verticalChanged: boolean = this.vertical !== (siteIntent ?? '');
    this.vertical = siteIntent ?? '';
    if (this.started && this.phase === 'content' && !verticalChanged) {
      return;
    }
    this.started = true;
  // TODO(data-layer): SiteCreationTracker.trackSiteDesignViewed
    if (this.phase === 'loading') {
      this.fetchLayouts();
    } else if (verticalChanged) {
      this.fetchLayouts();
    }
    if (phoneLandscape) {
      this.isHeaderVisible = true;
    }
  }

  onAppBarOffsetChanged(scrollOffsetPx: number, phoneLandscape: boolean): void {
    if (phoneLandscape || this.phase !== 'content') {
      return;
    }
    const headerShouldBeVisible: boolean = scrollOffsetPx < HEADER_SCROLL_THRESHOLD_VP;
    if (this.isHeaderVisible !== headerShouldBeVisible) {
      this.isHeaderVisible = headerShouldBeVisible;
    }
  }

  onRetryClicked(): void {
    this.fetchLayouts();
  }

  onLayoutTapped(layoutSlug: string): void {
    if (this.phase !== 'content' || !this.loadedThumbnailSlugs.has(layoutSlug)) {
      return;
    }
    this.selectedLayoutSlug = layoutSlug;
    this.layoutCategories = this.layoutCategories.map((category: LayoutCategoryUi) => {
      const copy: LayoutCategoryUi = new LayoutCategoryUi();
      copy.slug = category.slug;
      copy.title = category.title;
      copy.description = category.description;
      copy.isRecommended = category.isRecommended;
      copy.layouts = category.layouts.map((item: LayoutListItem) => {
        const layout: LayoutListItem = new LayoutListItem();
        layout.slug = item.slug;
        layout.title = item.title;
        layout.selected = item.slug === layoutSlug;
        return layout;
      });
      return copy;
    });
  // TODO(data-layer): thumbnail tap opens preview in HomePagePickerViewModel.onLayoutTapped
    this.showDesignPreview = true;
  }

  onThumbnailReady(layoutSlug: string): void {
    this.loadedThumbnailSlugs.add(layoutSlug);
  }

  dismissPreview(): void {
    this.showDesignPreview = false;
    this.selectedLayoutSlug = null;
  // TODO(data-layer): reload layouts after preview dismiss
  }

  onPreviewChooseTapped(): string | null {
    if (this.selectedLayoutSlug === null) {
      this.phase = 'error';
      return null;
    }
    const template: string = this.selectedLayoutSlug;
    this.showDesignPreview = false;
  // TODO(data-layer): analytics trackSiteDesignSelected
    return template;
  }

  onSkippedTapped(): string {
  // TODO(data-layer): analytics trackSiteDesignSkipped
    return DEFAULT_HOME_TEMPLATE_SLUG;
  }

  private fetchLayouts(): void {
    this.phase = 'loading';
    this.loadLayoutsFromNetwork().then(() => {});
  }

  private async loadLayoutsFromNetwork(): Promise<void> {
    if (!isNetworkAvailable()) {
      this.phase = 'error';
      return;
    }
    try {
      const response = await wpComRestClient.getV2('common-starter-site-designs/');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        this.phase = 'error';
        return;
      }
      const body = JSON.parse(response.body) as Record<string, Object>;
      const designs = body['designs'] as Array<Record<string, Object>> | undefined;
      if (!designs || designs.length === 0) {
        this.layoutCategories = HomePagePickerPageViewModel.buildMockCategories(this.vertical);
      } else {
        this.layoutCategories = HomePagePickerPageViewModel.mapDesigns(designs, this.vertical);
      }
      this.layoutCategories.forEach((category: LayoutCategoryUi) => {
        category.layouts.forEach((layout: LayoutListItem) => this.onThumbnailReady(layout.slug));
      });
      this.phase = 'content';
      this.isHeaderVisible = false;
    } catch (_e) {
      this.phase = 'error';
    }
  }

  private static mapDesigns(rows: Array<Record<string, Object>>, vertical: string): LayoutCategoryUi[] {
    const category = new LayoutCategoryUi();
    category.slug = 'all';
    category.title = vertical.length > 0 ? `Best for ${vertical}` : 'Themes';
    category.description = '';
    category.isRecommended = true;
    category.layouts = rows.map((row: Record<string, Object>) => {
      const item = new LayoutListItem();
      item.slug = String(row['slug'] ?? '');
      item.title = String(row['title'] ?? item.slug);
      item.selected = false;
      return item;
    });
    return [category];
  }

  private static buildMockCategories(siteIntent: string): LayoutCategoryUi[] {
    const recommended: LayoutCategoryUi = new LayoutCategoryUi();
    recommended.slug = 'recommended';
    recommended.title = 'Recommended';
    recommended.description = 'Recommended for you';
    recommended.isRecommended = true;
    const recLayout: LayoutListItem = new LayoutListItem();
    recLayout.slug = 'default';
    recLayout.title = siteIntent.length > 0 ? siteIntent : 'Starter';
    recLayout.selected = false;
    recommended.layouts = [recLayout];

    const blog: LayoutCategoryUi = new LayoutCategoryUi();
    blog.slug = 'blog';
    blog.title = 'Blog';
    blog.description = 'Perfect for bloggers';
    blog.isRecommended = false;
    const blogLayout: LayoutListItem = new LayoutListItem();
    blogLayout.slug = 'seedlet';
    blogLayout.title = 'Seedlet';
    blogLayout.selected = false;
    blog.layouts = [blogLayout];

    return [recommended, blog];
  }
}