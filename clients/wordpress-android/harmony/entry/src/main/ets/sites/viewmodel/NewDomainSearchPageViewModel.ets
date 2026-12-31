import { domainRepository } from '../repository/DomainRepository';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';

export interface ProposedSearchDomain {
  productId: number;
  domain: string;
  price: string;
  salePrice: string;
  supportsPrivacy: boolean;
}

@ObservedV2
export class NewDomainSearchPageViewModel {
  @Trace query: string = '';
  @Trace state: string = 'populated';
  @Trace domains: ProposedSearchDomain[] = [];
  private timer: number = -1;

  onSearchQueryChanged(value: string): void {
    this.query = value;
    if (this.timer !== -1) {
      clearTimeout(this.timer);
    }
    const query = value.trim();
    if (query.length === 0) {
      return;
    }
    this.timer = setTimeout(() => {
      this.search().then(() => {});
    }, 250);
  }

  async search(): Promise<void> {
    const trimmed = this.query.trim();
    if (trimmed.length === 0) {
      return;
    }
    if (!isNetworkAvailable()) {
      this.state = 'error';
      return;
    }
    this.state = 'loading';
    const outcome = await domainRepository.fetchDomainSuggestions(trimmed, true);
    if (outcome.kind === 'error') {
      this.state = 'error';
      this.domains = [];
      return;
    }
    const list = outcome.kind === 'success' ? outcome.domains : [];
    const mapped: ProposedSearchDomain[] = [];
    for (let i = 0; i < list.length; i++) {
      const item = list[i];
      const row: ProposedSearchDomain = {
        productId: item.productId,
        domain: item.domain,
        price: item.cost,
        salePrice: item.cost,
        supportsPrivacy: item.supportsPrivacy
      };
      mapped.push(row);
    }
    this.domains = mapped;
    this.state = this.domains.length > 0 ? 'populated' : 'empty';
  }

  dispose(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }
}