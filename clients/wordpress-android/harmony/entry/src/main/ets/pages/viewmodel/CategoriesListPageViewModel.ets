import { SiteRecord } from '../../persistence/model/SiteRecord';
import { taxonomyRepository } from '../../posts/repository/TaxonomyRepository';

export interface CategoriesListItem {
  categoryId: number;
  name: string;
  level: number;
}

export interface CategoriesListParams {
  site?: SiteRecord;
  siteId?: number;
  categories?: CategoriesListItem[];
  initialState?: string;
}

@ObservedV2
export class CategoriesListPageViewModel {
  @Trace items: CategoriesListItem[] = [];
  @Trace state: string = 'loading';
  site: SiteRecord | undefined = undefined;

  async start(params: CategoriesListParams | undefined): Promise<void> {
    this.site = params?.site;
    if (params?.categories && params.categories.length > 0) {
      this.items = params.categories;
      this.state = params.initialState ?? 'content';
      return;
    }
    if (!this.site) {
      this.state = 'error';
      return;
    }
    await this.fetchRemote();
  }

  private async fetchRemote(): Promise<void> {
    if (!this.site) {
      return;
    }
    this.state = 'loading';
    try {
      const categories = await taxonomyRepository.fetchCategories(this.site);
      this.items = taxonomyRepository.buildIndentedList(categories);
      this.state = this.items.length === 0 ? 'empty' : 'content';
    } catch (_e) {
      this.state = 'error';
    }
  }

  retry(): void {
    this.fetchRemote().then(() => {});
  }
}