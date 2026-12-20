import { HttpReply } from './WordPress';

interface CatalogProduct {
  product_id?: number;
  combined_sale_cost_display?: string;
}

interface Suggestion {
  product_id: number;
  domain_name: string;
  cost: string;
  is_free: boolean;
  relevance: number;
  supports_privacy: boolean;
}

export interface DomainProposal {
  productId: number;
  domain: string;
  price: string;
  salePrice: string;
  supportsPrivacy: boolean;
}

export interface DomainSearchResult {
  state: string;
  proposals: DomainProposal[];
}

// Optional clock boundary permits the real search state machine to run under a
// controlled native test scheduler. Product callers use the system clock.
export interface DomainSearchClock {
  setTimeout(callback: () => void, delayMs: number): number;
  clearTimeout(handle: number): void;
}

class SystemDomainSearchClock implements DomainSearchClock {
  setTimeout(callback: () => void, delayMs: number): number { return setTimeout(callback, delayMs); }
  clearTimeout(handle: number): void { clearTimeout(handle); }
}

export class DomainSearch {
  private query = '';
  private generation = 0;
  private timer = -1;
  private catalog: CatalogProduct[] | null = null;
  private pendingCatalog: Promise<CatalogProduct[]> | null = null;

  constructor(private fetch: (route: string) => Promise<HttpReply>, private update: (result: DomainSearchResult) => void,
    private clock: DomainSearchClock = new SystemDomainSearchClock()) {}

  setQuery(value: string): void {
    const query = value.trim();
    if (query === this.query) return;
    this.query = query;
    this.cancel();
    this.update({ state: 'idle', proposals: [] });
    if (!query) return;
    const generation = this.generation;
    this.timer = this.clock.setTimeout((): void => {
      this.timer = -1;
      this.search(query, generation);
    }, 250);
  }

  retry(): void {
    this.cancel();
    if (this.query) this.search(this.query, this.generation);
  }

  cancel(): void {
    this.generation += 1;
    if (this.timer >= 0) this.clock.clearTimeout(this.timer);
    this.timer = -1;
  }

  private fetchCatalog(): Promise<CatalogProduct[]> {
    if (this.catalog !== null) return Promise.resolve(this.catalog);
    if (this.pendingCatalog !== null) return this.pendingCatalog;
    this.pendingCatalog = this.fetch('/products?type=domains').then((response: HttpReply): CatalogProduct[] => {
      if (response.status < 200 || response.status >= 300) return [];
      const body = JSON.parse(response.body) as Record<string, CatalogProduct> | null;
      if (body === null || typeof body !== 'object' || Array.isArray(body)) return [];
      const catalog = Object.values(body).filter((product: CatalogProduct): boolean => !!product);
      this.catalog = catalog;
      return catalog;
    }).catch((): CatalogProduct[] => []).finally((): void => { this.pendingCatalog = null; });
    return this.pendingCatalog;
  }

  private async search(query: string, generation: number): Promise<void> {
    this.update({ state: 'loading', proposals: [] });
    try {
      const catalog = await this.fetchCatalog();
      if (generation !== this.generation) return;
      const route = '/domains/suggestions?query=' + encodeURIComponent(query) +
        '&quantity=20&only_wordpressdotcom=false&include_wordpressdotcom=false&include_dotblogsubdomain=false';
      const response = await this.fetch(route);
      if (generation !== this.generation) return;
      if (response.status < 200 || response.status >= 300) {
        this.update({ state: 'error', proposals: [] });
        return;
      }
      const suggestions = JSON.parse(response.body) as Suggestion[];
      if (!Array.isArray(suggestions)) {
        this.update({ state: 'error', proposals: [] });
        return;
      }
      const proposals = suggestions.filter((item: Suggestion): boolean => !!item && !item.is_free &&
        typeof item.domain_name === 'string' && Number.isFinite(item.relevance))
        .sort((left: Suggestion, right: Suggestion): number => right.relevance - left.relevance)
        .map((item: Suggestion): DomainProposal => ({
          productId: item.product_id,
          domain: item.domain_name,
          price: typeof item.cost === 'string' ? item.cost : '',
          salePrice: catalog.find((product: CatalogProduct): boolean => product.product_id === item.product_id)
            ?.combined_sale_cost_display ?? '',
          supportsPrivacy: item.supports_privacy === true,
        }));
      this.update({ state: 'loaded', proposals });
    } catch (_) {
      if (generation === this.generation) this.update({ state: 'error', proposals: [] });
    }
  }
}
