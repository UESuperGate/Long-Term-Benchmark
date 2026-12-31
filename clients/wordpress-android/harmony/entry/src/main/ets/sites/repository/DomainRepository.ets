import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { wpComV11RestClient } from '../../connectivity/WpComV11RestClient';
import { ManagedDomain } from '../viewmodel/DomainManagementPageViewModel';

const SUBTYPE_DEFAULT_ADDRESS: string = 'DefaultAddress';

export interface DomainSuggestionDto {
  domain: string;
  cost: string;
  productId: number;
  supportsPrivacy: boolean;
  isFree: boolean;
}

export interface FetchDomainsSuccessOutcome {
  kind: 'success';
  domains: DomainSuggestionDto[];
}

export interface FetchDomainsInvalidQueryOutcome {
  kind: 'invalid_query';
}

export interface FetchDomainsEmptyOutcome {
  kind: 'empty';
}

export interface FetchDomainsErrorOutcome {
  kind: 'error';
  message?: string;
}

export type FetchDomainsOutcome =
  | FetchDomainsSuccessOutcome
  | FetchDomainsInvalidQueryOutcome
  | FetchDomainsEmptyOutcome
  | FetchDomainsErrorOutcome;

function parseDomainRow(row: Record<string, Object>): ManagedDomain {
  const domain = String(row['domain'] ?? '');
  const blogName = String(row['blog_name'] ?? row['blogName'] ?? '');
  const siteSlug = String(row['site_slug'] ?? row['siteSlug'] ?? '');
  const status = row['domain_status'] as Record<string, Object> | undefined;
  const label = String(status?.['label'] ?? status?.['status'] ?? '');
  const statusType = String(status?.['status_type'] ?? status?.['statusType'] ?? '');
  const subtype = row['subtype'] as Record<string, Object> | undefined;
  const subtypeId = String(subtype?.['id'] ?? subtype?.['type'] ?? '');
  const expiryRaw = row['expiry'];
  let expiry = '';
  if (expiryRaw !== null && expiryRaw !== undefined) {
    expiry = String(expiryRaw);
  }
  const detailUrl = buildDomainDetailsUrl(domain, siteSlug, subtypeId);
  return {
    domain,
    siteName: blogName,
    detailUrl,
    status: label.length > 0 ? label : '—',
    statusType,
    expiry
  };
}

export function buildDomainDetailsUrl(domain: string, siteSlug: string, subtypeId: string): string {
  if (domain.length === 0 || siteSlug.length === 0) {
    return '';
  }
  if (subtypeId === 'DomainTransfer') {
    return `https://wordpress.com/domains/manage/all/${domain}/transfer/in/${siteSlug}`;
  }
  if (subtypeId === 'SiteRedirect') {
    return `https://wordpress.com/domains/manage/all/${domain}/redirect/${siteSlug}`;
  }
  return `https://wordpress.com/domains/manage/all/${domain}/edit/${siteSlug}`;
}

export class DomainRepository {
  async fetchAllAccountDomains(): Promise<ManagedDomain[] | null> {
    const response = await wpComRestClient.getV12('all-domains');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const rows = body['domains'] as Array<Record<string, Object>> | undefined;
    if (!rows) {
      return [];
    }
    const out: ManagedDomain[] = [];
    for (const row of rows) {
      const subtype = row['subtype'] as Record<string, Object> | undefined;
      const subtypeId = String(subtype?.['id'] ?? '');
      if (subtypeId === SUBTYPE_DEFAULT_ADDRESS) {
        continue;
      }
      out.push(parseDomainRow(row));
    }
    return out;
  }

  async fetchDomainSuggestions(query: string, plansInSiteCreationEnabled: boolean): Promise<FetchDomainsOutcome> {
    const vendor = plansInSiteCreationEnabled ? 'mobile' : 'dot';
    const onlyWp = plansInSiteCreationEnabled ? 'false' : 'true';
    const suggestionQuery: Record<string, string> = {} as Record<string, string>;
    suggestionQuery.query = query;
    suggestionQuery.quantity = '20';
    suggestionQuery.include_wordpressdotcom = 'true';
    suggestionQuery.include_dotblogsubdomain = 'false';
    suggestionQuery.vendor = vendor;
    suggestionQuery.only_wordpressdotcom = onlyWp;
    const response = await wpComV11RestClient.getV11('domains/suggestions', suggestionQuery);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      try {
        const errBody = JSON.parse(response.body) as Record<string, Object>;
        const code = String(errBody['error'] ?? errBody['code'] ?? '');
        if (code === 'invalid_query') {
          const invalid: FetchDomainsInvalidQueryOutcome = { kind: 'invalid_query' };
          return invalid;
        }
        if (code === 'empty_results') {
          const empty: FetchDomainsEmptyOutcome = { kind: 'empty' };
          return empty;
        }
      } catch (_e) {
        // fall through
      }
      const err: FetchDomainsErrorOutcome = { kind: 'error' };
      return err;
    }
    const rows = JSON.parse(response.body) as Array<Record<string, Object>>;
    const domains: DomainSuggestionDto[] = [];
    for (const row of rows) {
      const domainName = String(row['domain_name'] ?? row['domain'] ?? '');
      const productId = Number(row['product_id'] ?? row['productId'] ?? 0);
      const cost = String(row['cost'] ?? row['price'] ?? '');
      const supportsPrivacy = row['supports_privacy'] === true || row['supportsPrivacy'] === true;
      const isFree = productId === 0 || domainName.endsWith('.wordpress.com');
      const dto: DomainSuggestionDto = { domain: domainName, cost, productId, supportsPrivacy, isFree };
      domains.push(dto);
    }
    const success: FetchDomainsSuccessOutcome = { kind: 'success', domains };
    return success;
  }
}

export const domainRepository: DomainRepository = new DomainRepository();