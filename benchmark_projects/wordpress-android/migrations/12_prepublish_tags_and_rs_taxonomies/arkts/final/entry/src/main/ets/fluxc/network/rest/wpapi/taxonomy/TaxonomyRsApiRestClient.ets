import {
  AnyTerm, Dispatcher, FetchTermsResponsePayload, RemoteTermPayload, SiteModel, TaxonomyError, TaxonomyErrorType,
  TermContext, TermDeleteResponse, TermEndpointType, TermListParams, TermModel, TermsListResponse, TermsModel,
  WpApiClientProvider, WpRequestResult
} from '../../../../../sdk/Sdk';

export class TaxonomyRsApiRestClient {
  private static readonly NEW_LOCAL_TERM_ID: number = 0;
  static readonly DEFAULT_TAXONOMY_CATEGORY: string = 'category';
  static readonly DEFAULT_TAXONOMY_TAG: string = 'post_tag';
  private static readonly TERMS_PER_PAGE: number = 100;
  private static readonly HTTP_UNAUTHORIZED: number = 401;
  private static readonly HTTP_FORBIDDEN: number = 403;

  private dispatcher: Dispatcher;
  private wpApiClientProvider: WpApiClientProvider;

  constructor(dispatcher: Dispatcher, wpApiClientProvider: WpApiClientProvider) {
    this.dispatcher = dispatcher;
    this.wpApiClientProvider = wpApiClientProvider;
  }

  deleteTerm(site: SiteModel, term: TermModel): void {
    const endpointType = this.endpointForTaxonomy(term.taxonomy);
    if (endpointType === null) {
      return;
    }
    const client = this.wpApiClientProvider.getWpApiClient(site);
    const taxonomyName = this.toTaxonomyName(endpointType);
    client.delete(site, endpointType, term.remoteTermId, (termResponse: WpRequestResult<TermDeleteResponse>): void => {
      if (termResponse.kind === 'Success' && termResponse.response !== null) {
        if (termResponse.response.deleted) {
          const termModel = new TermModel(
            term.id,
            site.id,
            term.remoteTermId,
            taxonomyName,
            term.name,
            term.slug,
            term.description,
            term.parentRemoteId,
            term.isHierarchical,
            term.postCount,
          );
          this.dispatcher.dispatchDeletedTerm(new RemoteTermPayload(termModel, site));
        } else {
          this.notifyFailedDeleting(site, term, new TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, ''));
        }
      } else {
        this.notifyFailedDeleting(site, term, this.toTaxonomyError(termResponse));
      }
    });
  }

  private notifyFailedDeleting(site: SiteModel, term: TermModel, error: TaxonomyError): void {
    this.dispatcher.dispatchDeletedTerm(new RemoteTermPayload(term, site, error));
  }

  createTerm(site: SiteModel, term: TermModel): void {
    const endpointType = this.endpointForTaxonomy(term.taxonomy);
    if (endpointType === null) {
      return;
    }
    const client = this.wpApiClientProvider.getWpApiClient(site);
    const taxonomyName = this.toTaxonomyName(endpointType);
    client.create(
      site,
      endpointType,
      term.name,
      term.parentRemoteId > 0 ? term.parentRemoteId : null,
      (result: WpRequestResult<AnyTerm>): void => {
        if (result.kind === 'Success' && result.response !== null) {
          this.dispatcher.dispatchPushedTerm(
            new RemoteTermPayload(this.toTermModel(result.response, site, taxonomyName), site),
          );
        } else {
          this.dispatcher.dispatchPushedTerm(new RemoteTermPayload(term, site, this.toTaxonomyError(result)));
        }
      },
    );
  }

  fetchTerms(site: SiteModel, taxonomyName: string): void {
    const endpointType = this.endpointForTaxonomy(taxonomyName);
    if (endpointType === null) {
      return;
    }
    const client = this.wpApiClientProvider.getWpApiClient(site);
    const allTerms: AnyTerm[] = [];
    let failure: WpRequestResult<TermsListResponse> | null = null;

    const fetchPage = (params: TermListParams): void => {
      client.listWithViewContext(site, endpointType, params, (termsResponse: WpRequestResult<TermsListResponse>): void => {
        if (termsResponse.kind === 'Success' && termsResponse.response !== null) {
          for (let i = 0; i < termsResponse.response.data.length; i++) {
            allTerms.push(termsResponse.response.data[i]);
          }
          const next = termsResponse.response.nextPageParams;
          if (next !== null) {
            fetchPage(next);
          } else {
            this.finishFetch(site, taxonomyName, allTerms, failure);
          }
        } else {
          failure = termsResponse;
          this.finishFetch(site, taxonomyName, allTerms, failure);
        }
      });
    };

    fetchPage(new TermListParams(TaxonomyRsApiRestClient.TERMS_PER_PAGE, 1, null, TermContext.VIEW));
  }

  private finishFetch(
    site: SiteModel,
    taxonomyName: string,
    allTerms: AnyTerm[],
    failure: WpRequestResult<TermsListResponse> | null,
  ): void {
    if (failure !== null && allTerms.length === 0) {
      this.dispatcher.dispatchFetchedTerms(
        new FetchTermsResponsePayload(null, site, taxonomyName, false, this.toTaxonomyError(failure)),
      );
      return;
    }
    const mapped: TermModel[] = [];
    for (let i = 0; i < allTerms.length; i++) {
      mapped.push(this.toTermModel(allTerms[i], site, taxonomyName));
    }
    this.dispatcher.dispatchFetchedTerms(
      new FetchTermsResponsePayload(new TermsModel(mapped), site, taxonomyName, failure === null, null),
    );
  }

  private toTermModel(term: AnyTerm, site: SiteModel, taxonomyName: string): TermModel {
    return new TermModel(
      TaxonomyRsApiRestClient.NEW_LOCAL_TERM_ID,
      site.id,
      term.id,
      taxonomyName,
      term.name,
      term.slug,
      term.description,
      term.parent !== null ? term.parent : 0,
      term.parent !== null,
      term.count,
    );
  }

  private toTaxonomyError<T>(result: WpRequestResult<T>): TaxonomyError {
    const code = result.statusCode;
    const type = code === TaxonomyRsApiRestClient.HTTP_UNAUTHORIZED || code === TaxonomyRsApiRestClient.HTTP_FORBIDDEN
      ? TaxonomyErrorType.UNAUTHORIZED
      : TaxonomyErrorType.GENERIC_ERROR;
    return new TaxonomyError(type, result.errorMessage);
  }

  private endpointForTaxonomy(taxonomyName: string): TermEndpointType | null {
    if (taxonomyName === TaxonomyRsApiRestClient.DEFAULT_TAXONOMY_CATEGORY) {
      return TermEndpointType.CATEGORIES;
    }
    if (taxonomyName === TaxonomyRsApiRestClient.DEFAULT_TAXONOMY_TAG) {
      return TermEndpointType.TAGS;
    }
    return null;
  }

  private toTaxonomyName(endpointType: TermEndpointType): string {
    return endpointType === TermEndpointType.CATEGORIES
      ? TaxonomyRsApiRestClient.DEFAULT_TAXONOMY_CATEGORY
      : TaxonomyRsApiRestClient.DEFAULT_TAXONOMY_TAG;
  }
}
