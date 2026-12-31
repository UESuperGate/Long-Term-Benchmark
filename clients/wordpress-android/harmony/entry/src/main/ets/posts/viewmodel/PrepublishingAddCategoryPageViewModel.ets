import {
  PrepublishingAddCategoryParams,
  PrepublishingAddCategoryRequest,
  PrepublishingAddCategoryResult,
  PrepublishingCategoryNode
} from '../model/PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';

// PrepublishingAddCategoryViewModel.kt
@ObservedV2
export class PrepublishingAddCategoryPageViewModel {
  @Trace categories: PrepublishingCategoryNode[] = [];
  @Trace selectedParentCategoryPosition: number = 0;
  @Trace categoryName: string = '';
  // SubmitButtonUiState: visible in both states, enabled only for a non-empty name
  @Trace submitButtonVisible: boolean = true;
  @Trace submitButtonEnabled: boolean = false;

  // One-shot events observed by the page (PrepublishingAddCategoryFragment.kt:150-183)
  onDismissKeyboard: () => void = () => {};
  onNavigateBack: (result: PrepublishingAddCategoryResult) => void = () => {};
  onMessage: (message: Resource) => void = () => {};

  // TODO(data-layer): replace with NetworkUtilsWrapper.isNetworkAvailable(); false shows no_network_message.
  networkAvailable: boolean = true;

  private isStarted: boolean = false;
  private params: PrepublishingAddCategoryParams = {};

  start(params: PrepublishingAddCategoryParams | undefined): void {
    this.params = params ?? {};
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
    // The first entry is the "Top level" node (id 0, level 0), labelled from resources by the view.
    const topLevel: PrepublishingCategoryNode = { categoryId: 0, parentId: 0, name: '', level: 0 };
    this.categories = [topLevel].concat(this.loadSiteCategories());
    this.selectedParentCategoryPosition = 0;
    this.categoryName = '';
    this.submitButtonEnabled = false;
  }

  categoryNameUpdated(inputValue: string): void {
    this.categoryName = inputValue;
    this.submitButtonEnabled = inputValue.length > 0;
  }

  parentCategorySelected(position: number): void {
    this.selectedParentCategoryPosition = position;
  }

  onSubmitButtonClick(): void {
    if (!this.submitButtonEnabled) {
      return;
    }
    if (!this.networkAvailable) {
      this.onDismissKeyboard();
      this.onMessage($r('app.string.no_network_message'));
      return;
    }
    const parent: PrepublishingCategoryNode = this.categories[this.selectedParentCategoryPosition];
    const request: PrepublishingAddCategoryRequest = {
      categoryText: this.categoryName,
      categoryParentId: parent.categoryId
    };
    this.cleanupAndFinish(request);
  }

  onBackButtonClick(): void {
    this.cleanupAndFinish(undefined);
  }

  // The system back key returns the arguments without the dismissKeyboard event (Fragment.kt:180-182).
  onDeviceBackPressed(): void {
    this.onNavigateBack(this.buildResult(undefined));
  }

  private cleanupAndFinish(request: PrepublishingAddCategoryRequest | undefined): void {
    this.onDismissKeyboard();
    this.onNavigateBack(this.buildResult(request));
  }

  private buildResult(request: PrepublishingAddCategoryRequest | undefined): PrepublishingAddCategoryResult {
    const result: PrepublishingAddCategoryResult = {
      site: this.params.site,
      selectedCategoryIds: this.params.selectedCategoryIds,
      addCategoryRequest: request
    };
    return result;
  }

  // TODO(data-layer): GetCategoriesUseCase.getSiteCategories(site) — pre-order category tree, root children at level 1.
  private loadSiteCategories(): PrepublishingCategoryNode[] {
    return [{ categoryId: 1, parentId: 0, name: 'Uncategorized', level: 1 }];
  }
}
