import {
  AnyTerm, Dispatcher, FetchTermsResponsePayload, SiteModel, TermContext, TermEndpointType, TermListParams,
  TermModel, TermsListResponse, TermsModel, WpApiClientProvider, WpRequestResult
} from '../../sdk/Sdk';

export class TermsViewModel {
  private wpApiClientProvider: WpApiClientProvider;
  private dispatcher: Dispatcher;

  constructor(wpApiClientProvider: WpApiClientProvider, dispatcher: Dispatcher) {
    this.wpApiClientProvider = wpApiClientProvider;
    this.dispatcher = dispatcher;
  }

  loadTerms(site: SiteModel, taxonomySlug: string): void {
    const endpoint = taxonomySlug === 'category' ? TermEndpointType.CATEGORIES : TermEndpointType.TAGS;
    const client = this.wpApiClientProvider.getWpApiClient(site);
    client.listWithEditContext(
      site,
      endpoint,
      new TermListParams(100, 1, null, TermContext.EDIT),
      (result: WpRequestResult<TermsListResponse>): void => {
        if (result.kind === 'Success' && result.response !== null) {
          this.syncToFluxC(site, taxonomySlug, result.response.data);
        }
      },
    );
  }

  private syncToFluxC(site: SiteModel, taxonomySlug: string, terms: AnyTerm[]): void {
    // Local row id: 0 lets FluxC match by remote id instead of overwriting another row
    const mapped: TermModel[] = [];
    for (let i = 0; i < terms.length; i++) {
      const term = terms[i];
      mapped.push(
        new TermModel(
          0,
          site.id,
          term.id,
          taxonomySlug,
          term.name,
          term.slug,
          term.description,
          term.parent !== null ? term.parent : 0,
          term.parent !== null,
          term.count,
        ),
      );
    }
    this.dispatcher.dispatchFetchedTerms(
      new FetchTermsResponsePayload(new TermsModel(mapped), site, taxonomySlug, true, null),
    );
  }
}
