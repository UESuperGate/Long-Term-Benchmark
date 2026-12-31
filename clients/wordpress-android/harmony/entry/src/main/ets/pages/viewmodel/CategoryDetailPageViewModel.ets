import { SiteRecord } from '../../persistence/model/SiteRecord';
import { taxonomyRepository } from '../../posts/repository/TaxonomyRepository';

export interface CategoryParentOption {
  categoryId: number;
  name: string;
  level: number;
}

export interface CategoryDetailParams {
  categoryDetailId?: number | null;
  site?: SiteRecord;
  siteId?: number;
  categoryName?: string;
  parentId?: number;
  categories?: CategoryParentOption[];
}

@ObservedV2
export class CategoryDetailPageViewModel {
  @Trace name: string = '';
  @Trace originalName: string = '';
  @Trace selectedParent: number = 0;
  @Trace parentChanged: boolean = false;
  @Trace parents: CategoryParentOption[] = [];
  @Trace edit: boolean = false;
  @Trace showDelete: boolean = false;
  @Trace submitting: boolean = false;
  @Trace error: Resource | null = null;
  categoryId: number = 0;
  site: SiteRecord | undefined = undefined;
  onSuccess: (() => void) | undefined = undefined;

  async start(params: CategoryDetailParams | undefined): Promise<void> {
    this.categoryId = params?.categoryDetailId ?? 0;
    this.site = params?.site;
    this.edit = this.categoryId !== 0;
    this.name = params?.categoryName ?? '';
    this.originalName = this.name;
    this.selectedParent = params?.parentId ?? 0;
    if (params?.categories && params.categories.length > 0) {
      this.parents = params.categories;
      return;
    }
    if (this.site) {
      const categories = await taxonomyRepository.fetchCategories(this.site);
      this.parents = taxonomyRepository.buildIndentedList(categories);
    }
  }

  canSubmit(): boolean {
    return this.name.length > 0 && (!this.edit || this.name.trim() !== this.originalName.trim() || this.parentChanged);
  }

  chooseParent(id: number): void {
    this.selectedParent = id;
    this.parentChanged = this.edit;
  }

  submit(): void {
    if (!this.canSubmit() || !this.site) {
      return;
    }
    this.submitting = true;
    this.error = null;
    const action = this.edit
      ? taxonomyRepository.updateCategory(this.site, this.categoryId, this.name.trim(), this.selectedParent)
      : taxonomyRepository.createCategory(this.site, this.name.trim(), this.selectedParent).then(() => {});
    action.then(() => {
      this.submitting = false;
      this.onSuccess?.();
    }).catch(() => {
      this.submitting = false;
      this.error = this.edit ? $r('app.string.updating_cat_failed') : $r('app.string.adding_cat_failed');
    });
  }

  deleteCategory(): void {
    if (!this.site || this.categoryId === 0) {
      return;
    }
    this.showDelete = false;
    this.submitting = true;
    taxonomyRepository.deleteCategory(this.site, this.categoryId).then(() => {
      this.submitting = false;
      this.onSuccess?.();
    }).catch(() => {
      this.submitting = false;
      this.error = $r('app.string.deleting_cat_failed');
    });
  }
}