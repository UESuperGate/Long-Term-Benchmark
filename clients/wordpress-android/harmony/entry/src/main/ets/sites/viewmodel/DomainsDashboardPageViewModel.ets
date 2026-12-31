import { buildDomainDetailsUrl } from '../repository/DomainRepository';
import { domainRepository } from '../repository/DomainRepository';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { SelectedSiteRepository } from '../SelectedSiteRepository';

export interface DashboardDomain {
  domain: string;
  primary: boolean;
  status: string;
  statusType: string;
  expiry: string;
  detailsUrl: string;
}

export interface DomainsDashboardArgs {
  siteName?: string;
  freeDomain?: string;
  freePrimary?: boolean;
  domains?: DashboardDomain[];
  hasDomainCredit?: boolean;
  hasPaidPlan?: boolean;
  state?: string;
}

@ObservedV2
export class DomainsDashboardPageViewModel {
  @Trace state: string = 'loading';
  @Trace siteName: string = '';
  @Trace freeDomain: string = '';
  @Trace freePrimary: boolean = false;
  @Trace domains: DashboardDomain[] = [];
  @Trace hasDomainCredit: boolean = false;
  @Trace hasPaidPlan: boolean = false;

  initialize(args: DomainsDashboardArgs): void {
    this.siteName = args.siteName ?? '';
    this.freeDomain = args.freeDomain ?? '';
    this.freePrimary = args.freePrimary ?? false;
    this.domains = args.domains ?? [];
    this.hasDomainCredit = args.hasDomainCredit ?? false;
    this.hasPaidPlan = args.hasPaidPlan ?? false;
    if (args.state) {
      this.state = args.state;
      return;
    }
    if (this.domains.length > 0 || this.freeDomain.length > 0) {
      this.state = 'content';
      return;
    }
    this.retry();
  }

  retry(): void {
    this.load().then(() => {});
  }

  private async load(): Promise<void> {
    if (!isNetworkAvailable()) {
      this.state = 'error';
      return;
    }
    this.state = 'loading';
    const site = SelectedSiteRepository.getSelectedSite();
    if (site !== undefined && this.siteName.length === 0) {
      this.siteName = site.name;
      if (this.freeDomain.length === 0) {
        try {
          const host = new URL(site.url.includes('://') ? site.url : `https://${site.url}`).host;
          this.freeDomain = host;
        } catch (_e) {
          this.freeDomain = site.url;
        }
      }
    }
    const all = await domainRepository.fetchAllAccountDomains();
    if (all === null) {
      this.state = 'error';
      return;
    }
    this.domains = all.map((item) => ({
      domain: item.domain,
      primary: false,
      status: item.status,
      statusType: item.statusType,
      expiry: item.expiry,
      detailsUrl: item.detailUrl.length > 0 ? item.detailUrl :
        buildDomainDetailsUrl(item.domain, '', '')
    }));
    this.state = 'content';
  }
}