import { ParentOption } from '../model/TermsCreatePage/ParentOption';
import { TermsDetailParams } from '../model/TermsDetailPage/TermsDetailModels';
import { TermsRestService } from '../../connectivity/TermsRestService';
import { SelectedSiteRepository } from '../../persistence/SelectedSiteRepository';
import { TermsSharedState } from './TermsSharedState';

@ObservedV2
export class TermsDetailPageViewModel {
  @Trace termId: number = 0;
  @Trace name: string = '';
  @Trace slug: string = '';
  @Trace description: string = '';
  @Trace parentId: number = 0;
  @Trace availableParents: ParentOption[] = [];
  @Trace isSaving: boolean = false;
  @Trace isDeleting: boolean = false;
  @Trace saveError: boolean = false;
  @Trace deleteError: boolean = false;
  taxonomySlug: string = '';
  isHierarchical: boolean = false;
  onPopAfterSuccess: () => void = () => {};

  start(params: TermsDetailParams | undefined | null): boolean {
    if (params === undefined || params === null || params.term_id === undefined || params.term_id === null) {
      return false;
    }
    if (params.term_id === 0) {
      return false;
    }
    this.termId = params.term_id;
    this.name = params.name ?? '';
    this.slug = params.slug ?? '';
    this.description = params.description ?? '';
    this.parentId = params.parent_id ?? 0;
    this.taxonomySlug = params.taxonomy_slug ?? '';
    this.isHierarchical = params.is_hierarchical ?? false;
    this.saveError = false;
    this.deleteError = false;
    if (params.available_parents !== undefined && params.available_parents !== null) {
      this.availableParents = params.available_parents;
    } else {
      const options = TermsSharedState.parentOptions(TermsSharedState.getCurrentTerms(), this.termId);
      this.availableParents = options;
      if (this.parentId !== 0 && !options.some((p) => p.id === this.parentId)) {
        this.parentId = 0;
      }
    }
    return true;
  }

  clearDetail(): void {
    this.termId = 0;
    this.name = '';
    this.slug = '';
    this.description = '';
    this.parentId = 0;
    this.saveError = false;
    this.deleteError = false;
  }

  showParentField(): boolean {
    return this.isHierarchical && this.availableParents.length > 0 && this.parentId !== 0;
  }

  async saveTerm(): Promise<void> {
    if (this.isSaving || this.isDeleting) {
      return;
    }
    this.saveError = false;
    this.isSaving = true;
    const site = await SelectedSiteRepository.getSelectedSite();
    if (site === undefined || this.taxonomySlug.length === 0) {
      this.isSaving = false;
      this.saveError = true;
      return;
    }
    const updated = await TermsRestService.update(site, this.taxonomySlug, this.termId, {
      name: this.name,
      slug: this.slug,
      description: this.description,
      parent: this.isHierarchical ? this.parentId : null
    });
    this.isSaving = false;
    if (updated === undefined) {
      this.saveError = true;
      return;
    }
    this.clearDetail();
    this.onPopAfterSuccess();
  }

  async deleteTerm(): Promise<void> {
    if (this.isSaving || this.isDeleting) {
      return;
    }
    this.deleteError = false;
    this.isDeleting = true;
    const site = await SelectedSiteRepository.getSelectedSite();
    if (site === undefined || this.taxonomySlug.length === 0) {
      this.isDeleting = false;
      this.deleteError = true;
      return;
    }
    const ok = await TermsRestService.delete(site, this.taxonomySlug, this.termId);
    this.isDeleting = false;
    if (!ok) {
      this.deleteError = true;
      return;
    }
    this.clearDetail();
    this.onPopAfterSuccess();
  }
}