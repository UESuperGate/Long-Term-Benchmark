import {
  AnyTerm, Dispatcher, FetchTermsResponsePayload, RemoteTermPayload, SiteModel, TaxonomyError, TaxonomyErrorType,
  TermContext, TermDeleteResponse, TermEndpointType, TermListParams, TermModel, TermsListResponse, TermsModel,
  WpApiClientProvider, WpRequestResult
} from '../../../../../sdk/Sdk';

export class TaxonomyRsApiRestClient {
  static readonly DEFAULT_TAXONOMY_CATEGORY: string = 'category';
  static readonly DEFAULT_TAXONOMY_TAG: string = 'post_tag';
  private static readonly TERMS_PER_PAGE: number = 100;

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
    // 27.1 bug: uses local row id instead of remoteTermId
    client.delete(site, endpointType, term.id, (termResponse: WpRequestResult<TermDeleteResponse>): void => {
      if (termResponse.kind === 'Success' && termResponse.response !== null && termResponse.response.deleted) {
        const termModel = new TermModel(
          term.id,
          site.id,
          term.id,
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
        this.dispatcher.dispatchDeletedTerm(
          new RemoteTermPayload(term, site, new TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, '')),
        );
      }
    });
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
          this.dispatcher.dispatchPushedTerm(
            new RemoteTermPayload(term, site, new TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, '')),
          );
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
    let hadError = false;

    const fetchPage = (params: TermListParams): void => {
      // 27.1 bug: requests edit context instead of view context
      client.listWithEditContext(site, endpointType, params, (termsResponse: WpRequestResult<TermsListResponse>): void => {
        if (termsResponse.kind === 'Success' && termsResponse.response !== null) {
          for (let i = 0; i < termsResponse.response.data.length; i++) {
            allTerms.push(termsResponse.response.data[i]);
          }
          const next = termsResponse.response.nextPageParams;
          if (next !== null) {
            fetchPage(next);
          } else {
            this.finishFetch(site, taxonomyName, allTerms, hadError);
          }
        } else {
          hadError = true;
          this.finishFetch(site, taxonomyName, allTerms, hadError);
        }
      });
    };

    fetchPage(new TermListParams(TaxonomyRsApiRestClient.TERMS_PER_PAGE, 1, null, TermContext.EDIT));
  }

  private finishFetch(site: SiteModel, taxonomyName: string, allTerms: AnyTerm[], hadError: boolean): void {
    if (hadError && allTerms.length === 0) {
      this.dispatcher.dispatchFetchedTerms(
        new FetchTermsResponsePayload(
          null,
          site,
          taxonomyName,
          false,
          new TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, ''),
        ),
      );
      return;
    }
    const mapped: TermModel[] = [];
    for (let i = 0; i < allTerms.length; i++) {
      mapped.push(this.toTermModel(allTerms[i], site, taxonomyName));
    }
    this.dispatcher.dispatchFetchedTerms(
      new FetchTermsResponsePayload(new TermsModel(mapped), site, taxonomyName, !hadError, null),
    );
  }

  // 27.1 bug: uses remote term id as local row id
  private toTermModel(term: AnyTerm, site: SiteModel, taxonomyName: string): TermModel {
    return new TermModel(
      term.id,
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
