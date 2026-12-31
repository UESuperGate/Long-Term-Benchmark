import {
  PrepublishingAddCategoryRequest,
  PrepublishingAddCategoryResult,
  PrepublishingCategoryNode
} from '../model/PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';
import {
  PrepublishingCategoriesListItem,
  PrepublishingCategoriesParams
} from '../model/PrepublishingCategoriesPage/PrepublishingCategoriesModels';

// PrepublishingCategoriesViewModel.kt
@ObservedV2
export class PrepublishingCategoriesPageViewModel {
  @Trace items: PrepublishingCategoriesListItem[] = [];
  @Trace addCategoryActionVisible: boolean = true;
  @Trace categoryListVisible: boolean = true;
  @Trace progressVisible: boolean = false;

  onNavigateHome: () => void = () => {};
  onNavigateAddCategory: (selectedCategoryIds: number[]) => void = () => {};
  onMessage: (message: Resource) => void = () => {};

  // TODO(data-layer): NetworkUtilsWrapper.isNetworkAvailable()
  networkAvailable: boolean = true;

  private isStarted: boolean = false;
  private siteId: number = 0;
  private pendingSelectedIds: number[] = [];
  // TODO(data-layer): post category ids from EditPostRepository / GetCategoriesUseCase.getPostCategories
  private postCategoryIds: number[] = [1];
  private nextMockCategoryId: number = 2;

  start(params: PrepublishingCategoriesParams | undefined): void {
    const safeParams: PrepublishingCategoriesParams = params ?? {};
    this.siteId = safeParams.site ?? 0;
  }

  /**
   * Called from onReady / when the page becomes visible the first time.
   */
  initialize(params: PrepublishingCategoriesParams | undefined): void {
    const safeParams: PrepublishingCategoriesParams = params ?? {};
    if (safeParams.selectedCategoryIds !== undefined) {
      this.pendingSelectedIds = safeParams.selectedCategoryIds.slice();
    }
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
    this.siteId = safeParams.site ?? this.siteId;
    if (safeParams.addCategoryRequest !== undefined) {
      this.beginAddCategoryRequest(safeParams.addCategoryRequest);
    } else {
      // TODO(data-layer): getCategoriesUseCase.fetchSiteCategories(siteModel)
      this.refreshListFromMock(undefined);
    }
  }

  onAddCategoryPageResult(result: PrepublishingAddCategoryResult): void {
    if (result.site !== undefined) {
      this.siteId = result.site;
    }
    if (result.selectedCategoryIds !== undefined) {
      this.pendingSelectedIds = result.selectedCategoryIds.slice();
    }
    if (result.addCategoryRequest !== undefined) {
      this.beginAddCategoryRequest(result.addCategoryRequest);
    } else {
      this.refreshListFromMock(this.resolveSelectedIds());
    }
  }

  onBackButtonClick(): void {
    this.saveAndFinish();
  }

  onDeviceBackPressed(): void {
    this.onBackButtonClick();
  }

  onAddCategoryClick(): void {
    this.onNavigateAddCategory(this.getSelectedIds());
  }

  toggleCategory(index: number): void {
    if (index < 0 || index >= this.items.length) {
      return;
    }
    const current: PrepublishingCategoriesListItem = this.items[index];
    const updated: PrepublishingCategoriesListItem = {
      categoryNode: current.categoryNode,
      checked: !current.checked
    };
    const nextItems: PrepublishingCategoriesListItem[] = this.items.slice();
    nextItems[index] = updated;
    this.items = nextItems;
  }

  getSelectedIds(): number[] {
    const selected: number[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const item: PrepublishingCategoriesListItem = this.items[i];
      if (item.checked) {
        selected.push(item.categoryNode.categoryId);
      }
    }
    return selected;
  }

  getSiteId(): number {
    return this.siteId;
  }

  private saveAndFinish(): void {
    if (this.hasChanges()) {
      if (!this.networkAvailable) {
        this.onMessage($r('app.string.no_network_message'));
        return;
      }
      this.progressVisible = true;
      // TODO(data-layer): editPostRepository.updateAsync category list, then analytics
      this.progressVisible = false;
    }
    this.onNavigateHome();
  }

  private hasChanges(): boolean {
    const selected: number[] = this.getSelectedIds();
    const postIds: number[] = this.postCategoryIds;
    if (selected.length !== postIds.length) {
      return true;
    }
    for (let i = 0; i < selected.length; i++) {
      let found: boolean = false;
      for (let j = 0; j < postIds.length; j++) {
        if (selected[i] === postIds[j]) {
          found = true;
          break;
        }
      }
      if (!found) {
        return true;
      }
    }
    return false;
  }

  private resolveSelectedIds(): number[] {
    if (this.pendingSelectedIds.length > 0) {
      return this.pendingSelectedIds.slice();
    }
    return this.postCategoryIds.slice();
  }

  private beginAddCategoryRequest(request: PrepublishingAddCategoryRequest): void {
    this.progressVisible = true;
  // TODO(data-layer): addCategoryUseCase.addCategory(request.categoryText, request.categoryParentId, site)
    setTimeout(() => {
      this.onMessage($r('app.string.adding_cat_success'));
      const newId: number = this.nextMockCategoryId;
      this.nextMockCategoryId = this.nextMockCategoryId + 1;
      const selectedIds: number[] = this.getSelectedIds().slice();
      selectedIds.push(newId);
      const newNode: PrepublishingCategoryNode = {
        categoryId: newId,
        parentId: request.categoryParentId,
        name: request.categoryText,
        level: 1
      };
      this.appendCategoryAndSelect(newNode, selectedIds);
      this.progressVisible = false;
    }, 0);
  }

  private appendCategoryAndSelect(node: PrepublishingCategoryNode, selectedIds: number[]): void {
    const siteCategories: PrepublishingCategoryNode[] = this.loadSiteCategories();
    siteCategories.push(node);
    this.items = this.buildItems(siteCategories, selectedIds);
    this.pendingSelectedIds = selectedIds.slice();
  }

  private refreshListFromMock(selectedIds: number[] | undefined): void {
    const ids: number[] = selectedIds ?? this.resolveSelectedIds();
    const siteCategories: PrepublishingCategoryNode[] = this.loadSiteCategories();
    this.items = this.buildItems(siteCategories, ids);
    this.progressVisible = false;
  }

  private buildItems(
    siteCategories: PrepublishingCategoryNode[],
    selectedCategoryIds: number[]
  ): PrepublishingCategoriesListItem[] {
    const items: PrepublishingCategoriesListItem[] = [];
    for (let i = 0; i < siteCategories.length; i++) {
      const node: PrepublishingCategoryNode = siteCategories[i];
      let checked: boolean = false;
      for (let j = 0; j < selectedCategoryIds.length; j++) {
        if (selectedCategoryIds[j] === node.categoryId) {
          checked = true;
          break;
        }
      }
      const listItem: PrepublishingCategoriesListItem = {
        categoryNode: node,
        checked: checked
      };
      items.push(listItem);
    }
    return items;
  }

  // TODO(data-layer): GetCategoriesUseCase.getSiteCategories — pre-order tree from taxonomy store.
  private loadSiteCategories(): PrepublishingCategoryNode[] {
    return [{ categoryId: 1, parentId: 0, name: 'Uncategorized', level: 1 }];
  }
}