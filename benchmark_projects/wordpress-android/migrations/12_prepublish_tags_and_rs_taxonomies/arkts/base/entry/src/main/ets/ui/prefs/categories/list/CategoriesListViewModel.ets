import {
  Dispatcher, NetworkUtilsWrapper, OnTaxonomyChanged, OnTermUploaded, SiteModel, TaxonomyAction,
  TaxonomySubscriber, TermModel
} from '../../../../sdk/Sdk';
import { GetCategoriesUseCase } from '../../../posts/PostTaxonomyUseCases';

export enum CategoriesListStatus {
  IDLE = 'IDLE',
  LOADING = 'LOADING',
  CONTENT = 'CONTENT',
  NO_CONNECTION = 'NO_CONNECTION',
  ERROR = 'ERROR',
}

export class CategoriesListViewModel implements TaxonomySubscriber {
  private getCategoriesUseCase: GetCategoriesUseCase;
  private networkUtilsWrapper: NetworkUtilsWrapper;
  private dispatcher: Dispatcher;

  private isStarted: boolean = false;
  private siteModel: SiteModel | null = null;
  status: CategoriesListStatus = CategoriesListStatus.IDLE;
  categories: TermModel[] = [];

  constructor(
    getCategoriesUseCase: GetCategoriesUseCase,
    networkUtilsWrapper: NetworkUtilsWrapper,
    dispatcher: Dispatcher,
  ) {
    this.getCategoriesUseCase = getCategoriesUseCase;
    this.networkUtilsWrapper = networkUtilsWrapper;
    this.dispatcher = dispatcher;
    this.dispatcher.register(this);
  }

  onCleared(): void {
    this.dispatcher.unregister(this);
  }

  start(siteModel: SiteModel): void {
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
    this.siteModel = siteModel;
    this.getCategoriesFromDb();
    this.fetchCategoriesFromNetwork(true);
  }

  private getCategoriesFromDb(): void {
    if (this.siteModel === null) {
      return;
    }
    this.status = CategoriesListStatus.LOADING;
    const siteCategories = this.getCategoriesUseCase.getSiteCategories(this.siteModel);
    if (siteCategories.length > 0) {
      this.categories = siteCategories;
      this.status = CategoriesListStatus.CONTENT;
    }
  }

  private fetchCategoriesFromNetwork(isInvokedFromInit: boolean = false): void {
    if (this.siteModel === null) {
      return;
    }
    if (!isInvokedFromInit) {
      this.status = CategoriesListStatus.LOADING;
    }
    if (this.networkUtilsWrapper.isNetworkAvailable()) {
      this.getCategoriesUseCase.fetchSiteCategories(this.siteModel);
    } else if (this.status === CategoriesListStatus.LOADING) {
      this.status = CategoriesListStatus.NO_CONNECTION;
    }
  }

  onTaxonomyChanged(event: OnTaxonomyChanged): void {
    if (event.causeOfChange === TaxonomyAction.FETCH_CATEGORIES) {
      this.processFetchCategoriesCallback(event);
    }
    if (event.causeOfChange === TaxonomyAction.UPDATE_TERM) {
      this.fetchCategoriesFromNetwork();
    }
    // 27.1 bug: lacks !event.isError check
    if (event.causeOfChange === TaxonomyAction.REMOVE_TERM) {
      this.fetchCategoriesFromNetwork();
    }
  }

  onTermUploaded(event: OnTermUploaded): void {
    if (!event.isError) {
      this.getCategoriesFromDb();
    }
  }

  private processFetchCategoriesCallback(event: OnTaxonomyChanged): void {
    if (this.siteModel === null) {
      return;
    }
    if (event.isError) {
      if (this.status === CategoriesListStatus.LOADING) {
        this.status = CategoriesListStatus.ERROR;
      }
      return;
    }
    this.categories = this.getCategoriesUseCase.getSiteCategories(this.siteModel);
    this.status = CategoriesListStatus.CONTENT;
  }
}
