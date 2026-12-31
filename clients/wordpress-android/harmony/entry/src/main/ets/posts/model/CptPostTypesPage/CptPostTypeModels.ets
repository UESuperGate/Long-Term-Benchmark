// CptPostTypesViewModel.kt:22-32 and SiteReference.kt:24-29.
export interface CptPostTypeItem {
  slug: string;
  label: Resource;
  hierarchical: boolean;
}

export interface CptSiteReference {
  id: number;
  name: string;
  url: string;
}

export interface CptPostTypesParams {
  SITE?: CptSiteReference;
}

export interface CptPostListParams {
  SITE: CptSiteReference;
  postTypeSlug: string;
  postTypeLabel: string;
}
