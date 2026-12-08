import {
  AnyTerm, Cancellable, SiteModel, TermContext, TermEndpointType, TermListParams, TermsListResponse,
  WpApiClientProvider, WpRequestResult
} from '../../../sdk/Sdk';

export class TermsPageResult {
  terms: AnyTerm[];
  nextPageParams: TermListParams | null;

  constructor(terms: AnyTerm[], nextPageParams: TermListParams | null) {
    this.terms = terms;
    this.nextPageParams = nextPageParams;
  }
}

export class RsSiteRestClient {
  private wpApiClientProvider: WpApiClientProvider;

  constructor(wpApiClientProvider: WpApiClientProvider) {
    this.wpApiClientProvider = wpApiClientProvider;
  }

  fetchTermsPage(
    site: SiteModel,
    endpointType: TermEndpointType,
    search: string | null,
    nextPageParams: TermListParams | null,
    onSuccess: (result: TermsPageResult) => void,
    onError: (msg: string) => void,
  ): Cancellable {
    const client = this.wpApiClientProvider.getWpApiClient(site);
    const params = nextPageParams !== null
      ? nextPageParams
      : new TermListParams(100, 1, search, TermContext.VIEW);
    return client.listWithViewContext(site, endpointType, params, (response: WpRequestResult<TermsListResponse>): void => {
      if (response.kind === 'Success' && response.response !== null) {
        onSuccess(new TermsPageResult(response.response.data, response.response.nextPageParams));
      } else {
        onError(response.errorMessage.length > 0 ? response.errorMessage : 'Failed to fetch terms');
      }
    });
  }

  createTerm(
    site: SiteModel,
    endpointType: TermEndpointType,
    name: string,
    parentId: number | null,
    onResult: (newId: number | null) => void,
  ): Cancellable {
    const client = this.wpApiClientProvider.getWpApiClient(site);
    return client.create(site, endpointType, name, parentId, (response: WpRequestResult<AnyTerm>): void => {
      if (response.kind === 'Success' && response.response !== null) {
        onResult(response.response.id);
      } else {
        onResult(null);
      }
    });
  }
}
