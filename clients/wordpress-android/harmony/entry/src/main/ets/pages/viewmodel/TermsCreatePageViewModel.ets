import { ParentOption } from '../model/TermsCreatePage/ParentOption';
import { TermsCreateParams } from '../model/TermsCreatePage/TermsCreateModels';
import { TermsRestService } from '../../connectivity/TermsRestService';
import { SelectedSiteRepository } from '../../persistence/SelectedSiteRepository';
import { TermsSharedState } from './TermsSharedState';

@ObservedV2
export class TermsCreatePageViewModel {
  @Trace name: string = '';
  @Trace slug: string = '';
  @Trace description: string = '';
  @Trace parentId: number = 0;
  @Trace availableParents: ParentOption[] = [];
  @Trace isSaving: boolean = false;
  @Trace saveError: boolean = false;
  taxonomySlug: string = '';
  isHierarchical: boolean = false;
  onPopAfterSuccess: () => void = () => {};

  start(params: TermsCreateParams | undefined | null): boolean {
    if (params === undefined || params === null || params.taxonomy_slug === undefined || params.taxonomy_slug === null ||
      params.taxonomy_slug.length === 0) {
      return false;
    }
    this.taxonomySlug = params.taxonomy_slug;
    this.isHierarchical = params.is_hierarchical ?? false;
    this.name = '';
    this.slug = '';
    this.description = '';
    this.parentId = 0;
    this.saveError = false;
    if (params.available_parents !== undefined && params.available_parents !== null) {
      this.availableParents = params.available_parents;
    } else if (this.isHierarchical) {
      this.availableParents = TermsSharedState.parentOptions(TermsSharedState.getCurrentTerms());
    } else {
      this.availableParents = [];
    }
    return true;
  }

  resetForm(): void {
    this.name = '';
    this.slug = '';
    this.description = '';
    this.parentId = 0;
    this.saveError = false;
  }

  showParentField(): boolean {
    return this.isHierarchical && this.availableParents.length > 0;
  }

  updateName(value: string): void {
    this.name = value;
  }

  updateSlug(value: string): void {
    this.slug = value;
  }

  updateDescription(value: string): void {
    this.description = value;
  }

  updateParent(parentId: number): void {
    this.parentId = parentId;
  }

  async saveTerm(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    this.saveError = false;
    this.isSaving = true;
  const site = await SelectedSiteRepository.getSelectedSite();
    if (site === undefined) {
      this.isSaving = false;
      this.saveError = true;
      return;
    }
    const created = await TermsRestService.create(
      site,
      this.taxonomySlug,
      {
        name: this.name,
        slug: this.slug,
        description: this.description,
        parent: this.isHierarchical ? this.parentId : null
      },
      this.isHierarchical
    );
    this.isSaving = false;
    if (created === undefined) {
      this.saveError = true;
      return;
    }
    this.resetForm();
    this.onPopAfterSuccess();
  }
}