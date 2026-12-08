import {
  Dispatcher, NetworkUtilsWrapper, OnTaxonomyChanged, OnTermUploaded, SiteModel, TaxonomyAction,
  TaxonomySubscriber, TermModel
} from '../../../../sdk/Sdk';
import { DeleteCategoryUseCase, GetCategoriesUseCase } from '../../../posts/PostTaxonomyUseCases';

export enum DeleteStatus {
  IDLE = 'IDLE',
  IN_PROGRESS = 'IN_PROGRESS',
  SUCCESS = 'SUCCESS',
  FAILURE = 'FAILURE',
}

export class CategoryDetailViewModel implements TaxonomySubscriber {
  private networkUtilsWrapper: NetworkUtilsWrapper;
  private getCategoriesUseCase: GetCategoriesUseCase;
  private deleteCategoryUseCase: DeleteCategoryUseCase;
  private dispatcher: Dispatcher;
  private siteModel: SiteModel;

  existingCategory: TermModel | null = null;
  deleteStatus: DeleteStatus = DeleteStatus.IDLE;
  deleteMessage: string | null = null;

  constructor(
    networkUtilsWrapper: NetworkUtilsWrapper,
    getCategoriesUseCase: GetCategoriesUseCase,
    deleteCategoryUseCase: DeleteCategoryUseCase,
    dispatcher: Dispatcher,
    siteModel: SiteModel,
  ) {
    this.networkUtilsWrapper = networkUtilsWrapper;
    this.getCategoriesUseCase = getCategoriesUseCase;
    this.deleteCategoryUseCase = deleteCategoryUseCase;
    this.dispatcher = dispatcher;
    this.siteModel = siteModel;
    this.dispatcher.register(this);
  }

  onCleared(): void {
    this.dispatcher.unregister(this);
  }

  start(categoryRemoteId: number): void {
    const cats = this.getCategoriesUseCase.getSiteCategories(this.siteModel);
    this.existingCategory = null;
    for (let i = 0; i < cats.length; i++) {
      if (cats[i].remoteTermId === categoryRemoteId) {
        this.existingCategory = cats[i];
        break;
      }
    }
  }

  onTaxonomyChanged(event: OnTaxonomyChanged): void {
    if (event.causeOfChange === TaxonomyAction.REMOVE_TERM) {
      if (event.isError) {
        this.deleteStatus = DeleteStatus.FAILURE;
        this.deleteMessage = 'deleting_cat_failed';
      } else {
        this.deleteStatus = DeleteStatus.SUCCESS;
        this.deleteMessage = 'deleting_cat_success';
      }
    }
  }

  onTermUploaded(event: OnTermUploaded): void {}

  deleteCategory(): void {
    if (this.existingCategory === null) {
      return;
    }
    if (!this.networkUtilsWrapper.isNetworkAvailable()) {
      this.deleteStatus = DeleteStatus.FAILURE;
      this.deleteMessage = 'no_network_message';
      return;
    }
    this.deleteStatus = DeleteStatus.IN_PROGRESS;
    this.deleteMessage = null;
    this.deleteCategoryUseCase.deleteCategory(this.existingCategory, this.siteModel);
  }
}
