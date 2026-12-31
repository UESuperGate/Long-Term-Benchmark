import { LayoutCategoryUi, LayoutListItem } from '../../sites/model/HomePagePickerPage/LayoutPickerTypes';
import {
  MlpButtonsUi,
  MlpCategoryChipUi,
  MlpPhase,
  PreviewThumbnailMode
} from '../model/ModalLayoutPickerDialog/MlpTypes';

/** picker_header_scroll_snap_threshold from Android dimens (dp). */
const HEADER_SCROLL_THRESHOLD_VP: number = -54;

/**
 * ModalLayoutPickerViewModel + LayoutPickerViewModel behavior with mock block layouts.
 */
@ObservedV2
export class ModalLayoutPickerDialogViewModel {
  @Trace phase: MlpPhase = 'loading';
  @Trace isHeaderVisible: boolean = false;
  @Trace isDescriptionVisible: boolean = true;
  @Trace buttons: MlpButtonsUi = new MlpButtonsUi();
  @Trace categoryChips: MlpCategoryChipUi[] = [];
  @Trace layoutCategories: LayoutCategoryUi[] = [];
  @Trace previewMode: PreviewThumbnailMode = 'MOBILE';
  @Trace showBlockLayoutPreview: boolean = false;
  @Trace selectedLayoutSlug: string | null = null;
  @Trace errorTitleRes: Resource = $r('app.string.mlp_error_title');
  @Trace errorSubtitleRes: Resource = $r('app.string.mlp_error_subtitle');
  private loadedThumbnailSlugs: Set<string> = new Set<string>();
  private selectedCategorySlugs: Set<string> = new Set<string>();
  private started: boolean = false;

  start(phoneLandscape: boolean): void {
    if (!this.started) {
      this.started = true;
      // TODO(data-layer): initializePreviewMode(tablet) + fetchLayouts from SiteStore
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
    this.isDescriptionVisible = true;
    this.fetchLayouts();
  }

  onCategoryTapped(slug: string): void {
    if (this.phase !== 'content') {
      return;
    }
    if (this.selectedCategorySlugs.has(slug)) {
      this.selectedCategorySlugs.delete(slug);
    } else {
      this.selectedCategorySlugs.add(slug);
    }
    this.rebuildCategoryChips();
    this.applyCategoryFilter();
  }

  onLayoutTapped(layoutSlug: string): void {
    if (this.phase !== 'content' || !this.loadedThumbnailSlugs.has(layoutSlug)) {
      return;
    }
    if (this.selectedLayoutSlug === layoutSlug) {
      this.selectedLayoutSlug = null;
    } else {
      this.selectedLayoutSlug = layoutSlug;
    }
    this.refreshLayoutSelection();
    this.updateButtonsUiState();
  }

  onThumbnailReady(layoutSlug: string): void {
    this.loadedThumbnailSlugs.add(layoutSlug);
  }

  onThumbnailModePressed(): void {
    // Popup handled in View via bindMenu; analytics TODO(data-layer)
  }

  onPreviewModeChanged(mode: PreviewThumbnailMode): void {
    if (this.previewMode !== mode) {
      this.previewMode = mode;
      if (this.phase === 'content') {
        this.applyCategoryFilter();
      }
    }
  }

  onPreviewTapped(): void {
    if (this.selectedLayoutSlug === null) {
      // TODO(data-layer): toast @string/hpp_choose_error (LayoutPickerViewModel.onPreviewTapped)
      return;
    }
    // TODO(data-layer): ModalLayoutPickerTracker.trackPreviewViewed
    this.showBlockLayoutPreview = true;
  }

  dismissBlockLayoutPreview(): void {
    this.showBlockLayoutPreview = false;
  }

  onCreatePageClicked(): void {
    // Host receives template + title; dismiss resets picker state like ModalLayoutPickerViewModel.dismiss
  }

  resetAfterDismiss(): void {
    this.phase = 'content';
    this.selectedLayoutSlug = null;
    this.layoutCategories = [];
    this.categoryChips = [];
    this.buttons = new MlpButtonsUi();
    this.isHeaderVisible = false;
    this.isDescriptionVisible = true;
    this.showBlockLayoutPreview = false;
    this.selectedCategorySlugs.clear();
    this.loadedThumbnailSlugs.clear();
    this.started = false;
  }

  selectedLayoutTitle(): string {
    if (this.selectedLayoutSlug === null) {
      return '';
    }
    for (const category of this.layoutCategories) {
      for (const layout of category.layouts) {
        if (layout.slug === this.selectedLayoutSlug) {
          return layout.title;
        }
      }
    }
    return this.selectedLayoutSlug;
  }

  createPageTemplate(): string | null {
    return this.selectedLayoutSlug;
  }

  private fetchLayouts(): void {
    // TODO(data-layer): FetchBlockLayoutsPayload + Fluxc
    this.phase = 'loading';
    this.buttons = new MlpButtonsUi();
    setTimeout(() => {
      const mock = ModalLayoutPickerDialogViewModel.buildMockData();
      this.categoryChips = mock.chips;
      this.layoutCategories = mock.categories;
      mock.categories.forEach((category: LayoutCategoryUi) => {
        category.layouts.forEach((layout: LayoutListItem) => this.onThumbnailReady(layout.slug));
      });
      this.phase = 'content';
      this.isHeaderVisible = false;
      this.isDescriptionVisible = true;
      this.updateButtonsUiState();
    }, 0);
  }

  private applyCategoryFilter(): void {
    const mock = ModalLayoutPickerDialogViewModel.buildMockData();
    if (this.selectedCategorySlugs.size === 0) {
      this.layoutCategories = mock.categories;
    } else {
      this.layoutCategories = mock.categories.filter((c: LayoutCategoryUi) =>
        this.selectedCategorySlugs.has(c.slug));
    }
    this.refreshLayoutSelection();
  }

  private rebuildCategoryChips(): void {
    this.categoryChips = this.categoryChips.map((chip: MlpCategoryChipUi) => {
      const copy: MlpCategoryChipUi = new MlpCategoryChipUi();
      copy.slug = chip.slug;
      copy.title = chip.title;
      copy.emoji = chip.emoji;
      copy.selected = this.selectedCategorySlugs.has(chip.slug);
      return copy;
    });
  }

  private refreshLayoutSelection(): void {
    const selected = this.selectedLayoutSlug;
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
        layout.selected = item.slug === selected;
        return layout;
      });
      return copy;
    });
  }

  private updateButtonsUiState(): void {
    const selection = this.selectedLayoutSlug !== null;
    const next: MlpButtonsUi = new MlpButtonsUi();
    next.createBlankPageVisible = !selection;
    next.createPageVisible = selection;
    next.previewVisible = selection;
    next.retryVisible = false;
    this.buttons = next;
  }

  static simulateNetworkError(vm: ModalLayoutPickerDialogViewModel, online: boolean): void {
    vm.phase = 'error';
    vm.isHeaderVisible = true;
    vm.isDescriptionVisible = false;
    if (online) {
      vm.errorTitleRes = $r('app.string.mlp_error_title');
      vm.errorSubtitleRes = $r('app.string.mlp_error_subtitle');
    } else {
      vm.errorTitleRes = $r('app.string.mlp_network_error_title');
      vm.errorSubtitleRes = $r('app.string.mlp_network_error_subtitle');
    }
    const retryOnly: MlpButtonsUi = new MlpButtonsUi();
    retryOnly.retryVisible = true;
    vm.buttons = retryOnly;
  }

  private static buildMockData(): MlpMockBundle {
    const aboutChip: MlpCategoryChipUi = new MlpCategoryChipUi();
    aboutChip.slug = 'about';
    aboutChip.title = 'About';
    aboutChip.emoji = '👋';

    const blogChip: MlpCategoryChipUi = new MlpCategoryChipUi();
    blogChip.slug = 'blog';
    blogChip.title = 'Blog';
    blogChip.emoji = '✍️';

    const recommended: LayoutCategoryUi = new LayoutCategoryUi();
    recommended.slug = 'about';
    recommended.title = 'About';
    recommended.description = 'Introduce yourself';
    recommended.isRecommended = true;
    const aboutLayout: LayoutListItem = new LayoutListItem();
    aboutLayout.slug = 'about';
    aboutLayout.title = 'About';
    recommended.layouts = [aboutLayout];

    const blog: LayoutCategoryUi = new LayoutCategoryUi();
    blog.slug = 'blog';
    blog.title = 'Blog';
    blog.description = 'Share your stories';
    blog.isRecommended = false;
    const blogLayout: LayoutListItem = new LayoutListItem();
    blogLayout.slug = 'blank';
    blogLayout.title = 'Blank';
    blog.layouts = [blogLayout];

    const bundle: MlpMockBundle = {
      chips: [aboutChip, blogChip],
      categories: [recommended, blog]
    };
    return bundle;
  }
}

interface MlpMockBundle {
  chips: MlpCategoryChipUi[];
  categories: LayoutCategoryUi[];
}