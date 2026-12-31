import { CptPostListItem, CptFlatPostListParams } from '../model/CptFlatPostListPage/CptPostListItem';
import { CptSiteReference } from '../model/CptPostTypesPage/CptPostTypeModels';
import { generateCptFlatPostListItems } from '../logic/CptPostListSamples';

@ObservedV2
export class CptFlatPostListPageViewModel {
  @Trace postTypeLabel: string = '';
  @Trace posts: CptPostListItem[] = [];
  @Trace isLoading: boolean = false;
  private site?: CptSiteReference;
  private postTypeSlug: string = '';

  configure(params: CptFlatPostListParams): void {
    this.site = params.SITE;
    this.postTypeSlug = params.postTypeSlug ?? '';
    this.postTypeLabel = params.postTypeLabel ?? '';
    this.posts = generateCptFlatPostListItems();
  }

  onPostClick(_post: CptPostListItem): void {
    // CptFlatPostListViewModel.kt:63-66 — no-op by design.
  }
}
