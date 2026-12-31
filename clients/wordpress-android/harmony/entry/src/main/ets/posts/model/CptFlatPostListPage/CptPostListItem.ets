import { CptSiteReference } from '../CptPostTypesPage/CptPostTypeModels';

// CptFlatPostListViewModel.kt:17-24 and CptFlatPostListActivity.kt:38-52.
export interface CptPostListItem {
  id: number;
  title: string;
  excerpt: string;
  status: string;
}

export interface CptFlatPostListParams {
  SITE?: CptSiteReference;
  postTypeSlug?: string;
  postTypeLabel?: string;
}
