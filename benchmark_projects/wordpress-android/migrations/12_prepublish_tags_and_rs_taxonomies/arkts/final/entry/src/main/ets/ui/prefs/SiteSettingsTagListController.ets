import { TaxonomyStore } from '../../fluxc/store/TaxonomyStore';
import {
  Dispatcher, OnTaxonomyChanged, OnTermUploaded, SiteModel, TaxonomyAction, TaxonomySubscriber, TermModel, ToastRouter
} from '../../sdk/Sdk';

export class SiteSettingsTagListController implements TaxonomySubscriber {
  private taxonomyStore: TaxonomyStore;
  private dispatcher: Dispatcher;
  private toastRouter: ToastRouter;

  private site: SiteModel | null = null;
  isDeleting: boolean = false;
  tags: TermModel[] = [];
  lastError: string | null = null;

  constructor(taxonomyStore: TaxonomyStore, dispatcher: Dispatcher, toastRouter: ToastRouter) {
    this.taxonomyStore = taxonomyStore;
    this.dispatcher = dispatcher;
    this.toastRouter = toastRouter;
    this.dispatcher.register(this);
  }

  onCleared(): void {
    this.dispatcher.unregister(this);
  }

  start(site: SiteModel): void {
    this.site = site;
    this.loadTags();
    this.taxonomyStore.fetchTags(site);
  }

  deleteTag(remoteTermId: number): void {
    if (this.site === null) {
      return;
    }
    let target: TermModel | null = null;
    for (let i = 0; i < this.tags.length; i++) {
      if (this.tags[i].remoteTermId === remoteTermId) {
        target = this.tags[i];
        break;
      }
    }
    if (target === null) {
      return;
    }
    this.isDeleting = true;
    this.lastError = null;
    this.taxonomyStore.deleteTerm(this.site, target);
  }

  onTaxonomyChanged(event: OnTaxonomyChanged): void {
    if (event.causeOfChange === TaxonomyAction.FETCH_TAGS) {
      if (!event.isError) {
        this.loadTags();
      }
    } else if (event.causeOfChange === TaxonomyAction.REMOVE_TERM) {
      this.isDeleting = false;
      if (event.isError) {
        this.lastError = 'deleting_tag_failed';
        this.toastRouter.showToast('deleting_tag_failed');
      } else {
        this.lastError = null;
        this.loadTags();
      }
    } else if (event.causeOfChange === TaxonomyAction.UPDATE_TERM) {
      this.isDeleting = false;
      if (!event.isError) {
        this.loadTags();
      }
    }
  }

  onTermUploaded(event: OnTermUploaded): void {}

  private loadTags(): void {
    if (this.site === null) {
      return;
    }
    const list = this.taxonomyStore.getTagsForSite(this.site);
    list.sort((a: TermModel, b: TermModel): number => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
    this.tags = list;
  }
}
