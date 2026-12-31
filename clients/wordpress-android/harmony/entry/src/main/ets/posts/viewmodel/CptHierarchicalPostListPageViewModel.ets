import { CptHierarchicalPostItem, CptHierarchicalPostListParams } from '../model/CptHierarchicalPostListPage/CptHierarchicalPostItem';
import { CptSiteReference } from '../model/CptPostTypesPage/CptPostTypeModels';
import { generateCptHierarchicalPostListItems } from '../logic/CptPostListSamples';

@ObservedV2
export class CptHierarchicalPostListPageViewModel {
  @Trace postTypeLabel: string = '';
  @Trace posts: CptHierarchicalPostItem[] = [];
  @Trace isLoading: boolean = false;
  private site?: CptSiteReference;
  private postTypeSlug: string = '';

  configure(params: CptHierarchicalPostListParams): void {
    this.site = params.SITE;
    this.postTypeSlug = params.postTypeSlug ?? '';
    this.postTypeLabel = params.postTypeLabel ?? '';
    this.posts = generateCptHierarchicalPostListItems();
  }

  onPostClick(_post: CptHierarchicalPostItem): void {
    // CptHierarchicalPostListViewModel.kt:69-73 — no-op by design.
  }
}
