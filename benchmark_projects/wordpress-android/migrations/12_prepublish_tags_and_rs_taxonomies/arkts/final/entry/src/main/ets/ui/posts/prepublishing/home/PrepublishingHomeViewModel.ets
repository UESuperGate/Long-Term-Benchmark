import { AnalyticsTrackerWrapper, SiteModel } from '../../../../sdk/Sdk';
import { EditPostRepository, GetCategoriesUseCase, GetPostTagsUseCase } from '../../PostTaxonomyUseCases';

export class PrepublishingHomeViewModel {
  private getPostTagsUseCase: GetPostTagsUseCase;
  private getCategoriesUseCase: GetCategoriesUseCase;
  private analyticsTracker: AnalyticsTrackerWrapper;
  private editPostRepository: EditPostRepository | null = null;
  private site: SiteModel | null = null;

  tagsSummary: string | null = null;
  categoriesSummary: string | null = null;

  constructor(
    getPostTagsUseCase: GetPostTagsUseCase,
    getCategoriesUseCase: GetCategoriesUseCase,
    analyticsTracker: AnalyticsTrackerWrapper,
  ) {
    this.getPostTagsUseCase = getPostTagsUseCase;
    this.getCategoriesUseCase = getCategoriesUseCase;
    this.analyticsTracker = analyticsTracker;
  }

  start(editPostRepository: EditPostRepository, site: SiteModel): void {
    this.editPostRepository = editPostRepository;
    this.site = site;
    this.refreshSummary();
  }

  refreshSummary(): void {
    if (this.editPostRepository === null || this.site === null) {
      return;
    }
    this.tagsSummary = this.getPostTagsUseCase.getTags(this.editPostRepository);
    const cats = this.getCategoriesUseCase.getPostCategoriesString(this.editPostRepository, this.site);
    this.categoriesSummary = cats.length > 0 ? cats : null;
  }

  onPublishClicked(onPublish: () => void): void {
    this.analyticsTracker.track('EDITOR_POST_PUBLISH_NOW_TAPPED');
    onPublish();
  }
}
