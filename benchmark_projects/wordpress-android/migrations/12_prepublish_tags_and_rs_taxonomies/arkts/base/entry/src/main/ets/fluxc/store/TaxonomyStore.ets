import {
  Dispatcher, FetchTermsResponsePayload, OnTaxonomyChanged, OnTermUploaded, PostModel, RemoteTermPayload, SiteModel,
  TaxonomyAction, TaxonomyActionHandler, TaxonomyError, TaxonomySqlUtils, TermModel
} from '../../sdk/Sdk';
import { TaxonomyRsApiRestClient } from '../network/rest/wpapi/taxonomy/TaxonomyRsApiRestClient';

export class TaxonomyStore implements TaxonomyActionHandler {
  static readonly DEFAULT_TAXONOMY_CATEGORY: string = 'category';
  static readonly DEFAULT_TAXONOMY_TAG: string = 'post_tag';

  private dispatcher: Dispatcher;
  private taxonomyRsApiRestClient: TaxonomyRsApiRestClient;
  private sqlUtils: TaxonomySqlUtils;

  lastFetchError: TaxonomyError | null = null;
  lastDeleteError: TaxonomyError | null = null;

  constructor(
    dispatcher: Dispatcher,
    taxonomyRsApiRestClient: TaxonomyRsApiRestClient,
    sqlUtils: TaxonomySqlUtils,
  ) {
    this.dispatcher = dispatcher;
    this.taxonomyRsApiRestClient = taxonomyRsApiRestClient;
    this.sqlUtils = sqlUtils;
    this.dispatcher.registerHandler(this);
  }

  getCategoriesForSite(site: SiteModel): TermModel[] {
    return this.sqlUtils.getTermsForSite(site, TaxonomyStore.DEFAULT_TAXONOMY_CATEGORY);
  }

  getTagsForSite(site: SiteModel): TermModel[] {
    return this.sqlUtils.getTermsForSite(site, TaxonomyStore.DEFAULT_TAXONOMY_TAG);
  }

  getCategoriesForPost(post: PostModel, site: SiteModel): TermModel[] {
    const cats = this.getCategoriesForSite(site);
    const out: TermModel[] = [];
    for (let i = 0; i < cats.length; i++) {
      if (post.categoryIdList.indexOf(cats[i].remoteTermId) >= 0) {
        out.push(cats[i]);
      }
    }
    return out;
  }

  getAllTerms(): TermModel[] {
    return this.sqlUtils.getAllTerms();
  }

  fetchCategories(site: SiteModel): void {
    this.dispatcher.dispatchFetchCategories(site);
  }

  fetchTags(site: SiteModel): void {
    this.dispatcher.dispatchFetchTags(site);
  }

  pushTerm(site: SiteModel, term: TermModel): void {
    this.dispatcher.dispatchPushTerm(site, term);
  }

  deleteTerm(site: SiteModel, term: TermModel): void {
    this.dispatcher.dispatchDeleteTerm(site, term);
  }

  onFetchTerms(site: SiteModel, taxonomyName: string): void {
    this.taxonomyRsApiRestClient.fetchTerms(site, taxonomyName);
  }

  onFetchedTerms(payload: FetchTermsResponsePayload): void {
    const cause = payload.taxonomy === TaxonomyStore.DEFAULT_TAXONOMY_CATEGORY
      ? TaxonomyAction.FETCH_CATEGORIES
      : TaxonomyAction.FETCH_TAGS;
    if (payload.isError) {
      this.lastFetchError = payload.error;
      this.dispatcher.emitTaxonomyChanged(new OnTaxonomyChanged(0, cause, payload.taxonomy, payload.error));
      return;
    }
    this.lastFetchError = null;
    if (payload.site !== null && payload.complete) {
      this.sqlUtils.clearTaxonomyForSite(payload.site, payload.taxonomy);
    }
    let rowsAffected = 0;
    if (payload.terms !== null) {
      for (let i = 0; i < payload.terms.terms.length; i++) {
        rowsAffected += this.sqlUtils.insertOrUpdateTerm(payload.terms.terms[i]);
      }
    }
    this.dispatcher.emitTaxonomyChanged(new OnTaxonomyChanged(rowsAffected, cause, payload.taxonomy, null));
  }

  onPushTerm(site: SiteModel, term: TermModel): void {
    this.taxonomyRsApiRestClient.createTerm(site, term);
  }

  onPushedTerm(payload: RemoteTermPayload): void {
    if (payload.isError) {
      this.lastFetchError = payload.error;
      this.dispatcher.emitTermUploaded(new OnTermUploaded(payload.term, payload.error));
      return;
    }
    this.lastFetchError = null;
    const rows = this.sqlUtils.insertOrUpdateTerm(payload.term);
    this.dispatcher.emitTaxonomyChanged(new OnTaxonomyChanged(rows, TaxonomyAction.UPDATE_TERM, payload.term.taxonomy, null));
    this.dispatcher.emitTermUploaded(new OnTermUploaded(payload.term, null));
  }

  onDeleteTerm(site: SiteModel, term: TermModel): void {
    this.taxonomyRsApiRestClient.deleteTerm(site, term);
  }

  onDeletedTerm(payload: RemoteTermPayload): void {
    if (payload.isError) {
      this.lastDeleteError = payload.error;
      // 27.1 bug: emits DELETE_TERM instead of REMOVE_TERM
      this.dispatcher.emitTaxonomyChanged(
        new OnTaxonomyChanged(0, TaxonomyAction.DELETE_TERM, payload.term.taxonomy, payload.error),
      );
      return;
    }
    this.lastDeleteError = null;
    const rows = this.sqlUtils.removeTerm(payload.term);
    this.dispatcher.emitTaxonomyChanged(new OnTaxonomyChanged(rows, TaxonomyAction.REMOVE_TERM, payload.term.taxonomy, null));
  }
}
