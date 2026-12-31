import { CptPostTypeItem, CptSiteReference } from '../model/CptPostTypesPage/CptPostTypeModels';

@ObservedV2
export class CptPostTypesPageViewModel {
  // CptPostTypesViewModel.kt:41-48. This fixed list is the Android initial state.
  @Trace postTypes: CptPostTypeItem[] = [
    { slug: 'post', label: $r('app.string.posts'), hierarchical: false },
    { slug: 'page', label: $r('app.string.pages'), hierarchical: true }
  ];
  private site: CptSiteReference | undefined = undefined;

  setSite(site: CptSiteReference | undefined): void {
    this.site = site;
  }

  navigationSite(): CptSiteReference | undefined {
    return this.site;
  }
}
