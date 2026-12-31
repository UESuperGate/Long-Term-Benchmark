import {
  PrepublishingAddCategoryRequest,
  PrepublishingCategoryNode
} from '../PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';

// Fragment arguments: WordPress.SITE, SELECTED_CATEGORY_IDS, optional ADD_CATEGORY_REQUEST
export interface PrepublishingCategoriesParams {
  site?: number;
  selectedCategoryIds?: number[];
  addCategoryRequest?: PrepublishingAddCategoryRequest;
}

export interface PrepublishingCategoriesListItem {
  categoryNode: PrepublishingCategoryNode;
  checked: boolean;
}