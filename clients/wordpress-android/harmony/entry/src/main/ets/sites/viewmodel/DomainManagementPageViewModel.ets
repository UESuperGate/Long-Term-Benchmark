import { domainRepository } from '../repository/DomainRepository';
import { filterManagedDomains } from '../util/DomainLocalSearchEngine';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';

export interface ManagedDomain {
  domain: string;
  siteName: string;
  detailUrl: string;
  status: string;
  statusType: string;
  expiry: string;
}

export interface DomainManagementArgs {
  domains?: ManagedDomain[];
  state?: string;
}

@ObservedV2
export class DomainManagementPageViewModel {
  @Trace state: string = 'initial';
  @Trace query: string = '';
  @Trace domains: ManagedDomain[] = [];
  @Trace fetching: boolean = false;

  initialize(args?: DomainManagementArgs): void {
    if (args?.domains) {
      this.domains = args.domains;
      this.state = args.domains.length ? 'loaded' : 'empty';
    }
    if (args?.state) {
      this.state = args.state;
    }
    if (this.state === 'initial') {
      this.refresh().then(() => {});
    }
  }

  filtered(): ManagedDomain[] {
    return filterManagedDomains(this.domains, this.query);
  }

  async refresh(): Promise<void> {
    if (!isNetworkAvailable()) {
      this.state = 'error';
      return;
    }
    this.state = 'initial';
    this.fetching = true;
    const result = await domainRepository.fetchAllAccountDomains();
    this.fetching = false;
    if (result === null) {
      this.state = 'error';
      this.domains = [];
      return;
    }
    this.domains = result;
    this.state = result.length === 0 ? 'empty' : 'loaded';
  }
}