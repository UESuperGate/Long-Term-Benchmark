import { domainRepository } from '../repository/DomainRepository';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';

export interface DomainSuggestion {
  domainName: string;
  cost: string;
  saleCost: string;
  isFree: boolean;
  freeWithCredits: boolean;
  productId: number;
  supportsPrivacy: boolean;
}

@ObservedV2
export class DomainSuggestionsPageViewModel {
  @Trace query: string = '';
  @Trace selectedName: string = '';
  @Trace suggestions: DomainSuggestion[] = [];
  @Trace loading: boolean = false;
  @Trace error: boolean = false;
  private timer: number = -1;

  toggle(name: string): void { this.selectedName = this.selectedName === name ? '' : name; }

  scheduleSearch(query: string): void {
    if (this.timer >= 0) {
      clearTimeout(this.timer);
    }
    this.timer = setTimeout(() => {
      this.timer = -1;
      this.runSearch(query).then(() => {});
    }, 250);
  }

  async runSearch(query: string): Promise<void> {
    this.query = query;
    const trimmed = query.trim();
    if (trimmed.length === 0) {
      this.suggestions = [];
      return;
    }
    if (!isNetworkAvailable()) {
      this.error = true;
      return;
    }
    this.loading = true;
    this.error = false;
    const outcome = await domainRepository.fetchDomainSuggestions(trimmed, true);
    this.loading = false;
    if (outcome.kind !== 'success') {
      this.error = outcome.kind === 'error';
      this.suggestions = [];
      return;
    }
    this.suggestions = outcome.domains.map((d) => ({
      domainName: d.domain,
      cost: d.cost,
      saleCost: d.cost,
      isFree: d.isFree,
      freeWithCredits: false,
      productId: d.productId,
      supportsPrivacy: d.supportsPrivacy
    }));
  }

  dispose(): void {
    if (this.timer >= 0) {
      clearTimeout(this.timer);
    }
  }
}