import { CptSiteReference } from '../../model/CptPostTypesPage/CptPostTypeModels';

// CptHierarchicalPostListViewModel.kt:14-27 and CptHierarchicalPostListActivity.kt:38-52.
export interface CptHierarchicalPostItem {
  id: number;
  title: string;
  status: string;
  indent: number;
}

export interface CptHierarchicalPostListParams {
  SITE?: CptSiteReference;
  postTypeSlug?: string;
  postTypeLabel?: string;
}
