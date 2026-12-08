import { TaxonomyStore } from '../../fluxc/store/TaxonomyStore';
import { PostModel, PostSyncObserver, SiteModel, TermModel } from '../../sdk/Sdk';

export class EditPostRepository {
  private post: PostModel;
  private postSyncObserver: PostSyncObserver;

  constructor(post: PostModel, postSyncObserver: PostSyncObserver) {
    this.post = post;
    this.postSyncObserver = postSyncObserver;
  }

  hasPost(): boolean {
    return true;
  }

  getPost(): PostModel {
    return this.post;
  }

  notifyTagsPersisted(tagsCsv: string): void {
    this.postSyncObserver.onPostTagsUpdated(tagsCsv);
  }
}

export class GetPostTagsUseCase {
  getTags(editPostRepository: EditPostRepository): string | null {
    const tags = editPostRepository.getPost().tagNameList;
    return tags.length > 0 ? tags.join(',') : null;
  }
}

export class UpdatePostTagsUseCase {
  updateTags(selectedTags: string | null, editPostRepository: EditPostRepository): void {
    const list: string[] = (selectedTags !== null && selectedTags.length > 0)
      ? selectedTags.split('\n').join(' ').split(',')
      : [];
    editPostRepository.getPost().tagNameList = list;
    editPostRepository.notifyTagsPersisted(list.join(','));
  }
}

export class GetCategoriesUseCase {
  private taxonomyStore: TaxonomyStore;

  constructor(taxonomyStore: TaxonomyStore) {
    this.taxonomyStore = taxonomyStore;
  }

  getSiteCategories(site: SiteModel): TermModel[] {
    return this.taxonomyStore.getCategoriesForSite(site);
  }

  fetchSiteCategories(site: SiteModel): void {
    this.taxonomyStore.fetchCategories(site);
  }

  getPostCategoriesString(editPostRepository: EditPostRepository, site: SiteModel): string {
    const cats = this.taxonomyStore.getCategoriesForPost(editPostRepository.getPost(), site);
    const names: string[] = [];
    for (let i = 0; i < cats.length; i++) {
      names.push(cats[i].name);
    }
    return names.join(', ');
  }
}

export class DeleteCategoryUseCase {
  private taxonomyStore: TaxonomyStore;

  constructor(taxonomyStore: TaxonomyStore) {
    this.taxonomyStore = taxonomyStore;
  }

  deleteCategory(category: TermModel, site: SiteModel): void {
    this.taxonomyStore.deleteTerm(site, category);
  }
}
