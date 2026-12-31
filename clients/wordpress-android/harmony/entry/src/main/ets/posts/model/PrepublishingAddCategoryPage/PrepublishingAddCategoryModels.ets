// org.wordpress.android.models.CategoryNode, flattened: level is the depth used for the drop-down indent.
export interface PrepublishingCategoryNode {
  categoryId: number;
  parentId: number;
  name: string;
  level: number;
}

// PrepublishingViewModel.kt:211 PrepublishingAddCategoryRequest
export interface PrepublishingAddCategoryRequest {
  categoryText: string;
  categoryParentId: number;
}

// Fragment arguments: WordPress.SITE and PrepublishingCategoriesFragment.SELECTED_CATEGORY_IDS
export interface PrepublishingAddCategoryParams {
  site?: number;
  selectedCategoryIds?: number[];
}

// The arguments are handed back on every exit; addCategoryRequest is set only after a submit
// (PrepublishingAddCategoryFragment.kt:155-162, 180-182).
export interface PrepublishingAddCategoryResult {
  site?: number;
  selectedCategoryIds?: number[];
  addCategoryRequest?: PrepublishingAddCategoryRequest;
}
